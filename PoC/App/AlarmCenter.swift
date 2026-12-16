import ActivityKit
import AlarmKit
import Foundation
import SwiftUI

typealias PoCAlarmConfiguration = AlarmManager.AlarmConfiguration<PoCAlarmMetadata>

/// 알람이 앱을 열었을 때 어떤 영상을 어떤 경로로 재생할지 담는 요청
struct PlaybackRequest: Codable, Identifiable, Equatable {
    var id: String { alarmID + "\(requestedAt.timeIntervalSince1970)" }
    var alarmID: String
    var videoID: String
    /// "정지 버튼", "보조 버튼", "앱에서 바로 재생"
    var source: String
    var requestedAt: Date
}

/// AlarmKit 호출과 상태 관찰을 한곳에 모은 클래스.
@MainActor
final class AlarmCenter: ObservableObject {
    static let shared = AlarmCenter()

    @Published private(set) var authorization: AlarmManager.AuthorizationState = .notDetermined
    @Published private(set) var alarms: [Alarm] = []
    @Published var playback: PlaybackRequest?

    @Published var videoID: String = UserDefaults.standard.string(forKey: "poc.videoID") ?? "aqz-KE-bpKQ" {
        didSet { UserDefaults.standard.set(videoID, forKey: "poc.videoID") }
    }

    private let manager = AlarmManager.shared
    private let log = EventLog.shared
    private var lastStates: [UUID: Alarm.State] = [:]
    /// 시나리오 A(시스템 스누즈)의 알람별 스누즈 횟수
    private var systemSnoozeCounts: [UUID: Int] = [:]
    private var observing = false
    private let pendingKey = "poc.pendingPlayback"

    static let maxSnooze = 3
    static let snoozeSeconds: TimeInterval = 60

    private init() {
        authorization = manager.authorizationState
    }

    // MARK: 권한

    func requestAuthorization() async {
        do {
            authorization = try await manager.requestAuthorization()
            log.add("권한 요청 결과: \(Self.describe(authorization))")
        } catch {
            log.add("권한 요청 실패: \(error.localizedDescription)")
        }
    }

    func refreshAuthorization() {
        authorization = manager.authorizationState
    }

    static func describe(_ state: AlarmManager.AuthorizationState) -> String {
        switch state {
        case .authorized: return "허용됨"
        case .denied: return "거부됨"
        case .notDetermined: return "아직 묻지 않음"
        @unknown default: return "알 수 없음"
        }
    }

    // MARK: 관찰

    func startObserving() {
        guard !observing else { return }
        observing = true
        do {
            alarms = try manager.alarms
            for alarm in alarms { lastStates[alarm.id] = alarm.state }
        } catch {
            log.add("알람 목록 읽기 실패: \(error.localizedDescription)")
        }
        Task { [weak self] in
            for await updated in AlarmManager.shared.alarmUpdates {
                self?.handle(updated)
            }
        }
    }

    private func handle(_ updated: [Alarm]) {
        let updatedIDs = Set(updated.map(\.id))
        for alarm in updated {
            let previous = lastStates[alarm.id]
            guard previous != alarm.state else { continue }
            lastStates[alarm.id] = alarm.state
            log.add("상태 변경 \(short(alarm.id)): \(describe(previous)) → \(describe(alarm.state))")

            if alarm.state == .alerting {
                log.add("🔔 울리는 중 \(short(alarm.id))")
            }
            // 시나리오 A: 울림 → 카운트다운이면 시스템 스누즈를 누른 것
            if previous == .alerting, alarm.state == .countdown {
                let count = (systemSnoozeCounts[alarm.id] ?? 0) + 1
                systemSnoozeCounts[alarm.id] = count
                log.add("시스템 스누즈 \(count)회 \(short(alarm.id))")
                if count > Self.maxSnooze {
                    log.add("3회 초과 → stop() \(short(alarm.id))")
                    stop(alarm.id)
                }
            }
        }
        for id in lastStates.keys where !updatedIDs.contains(id) {
            log.add("알람 사라짐(정지·취소) \(short(id))")
            lastStates[id] = nil
            systemSnoozeCounts[id] = nil
        }
        alarms = updated
    }

    // MARK: 등록

    /// 시나리오 A: 보조 버튼 = 시스템 스누즈(countdown). 정지하면 앱이 열리고 영상 재생.
    func scheduleScenarioA(at date: Date, daily: Bool) async {
        let id = UUID()
        let alert = AlarmPresentation.Alert(
            title: "A · 시스템 스누즈",
            stopButton: AlarmButton(text: "정지", textColor: .white, systemImageName: "stop.circle"),
            secondaryButton: AlarmButton(text: "스누즈", textColor: .white, systemImageName: "repeat"),
            secondaryButtonBehavior: .countdown
        )
        let countdown = AlarmPresentation.Countdown(
            title: "스누즈 중",
            pauseButton: AlarmButton(text: "일시정지", textColor: .orange, systemImageName: "pause.fill")
        )
        let paused = AlarmPresentation.Paused(
            title: "일시정지됨",
            resumeButton: AlarmButton(text: "재개", textColor: .orange, systemImageName: "play.fill")
        )
        let attributes = AlarmAttributes(
            presentation: AlarmPresentation(alert: alert, countdown: countdown, paused: paused),
            metadata: PoCAlarmMetadata(scenario: "A", snoozeCount: 0, videoID: videoID),
            tintColor: .orange
        )
        let configuration = PoCAlarmConfiguration(
            countdownDuration: Alarm.CountdownDuration(preAlert: nil, postAlert: Self.snoozeSeconds),
            schedule: schedule(for: date, daily: daily),
            attributes: attributes,
            stopIntent: StopAndWatchIntent(alarmID: id.uuidString),
            secondaryIntent: nil,
            sound: .default
        )
        await schedule(id: id, configuration: configuration, label: "A", date: date, daily: daily)
    }

    /// 시나리오 B: 보조 버튼 = 앱이 직접 처리하는 스누즈. 횟수를 제목에 표시.
    func scheduleScenarioB(at date: Date, daily: Bool, snoozeCount: Int = 0) async {
        let id = UUID()
        let canSnooze = snoozeCount < Self.maxSnooze
        let title: LocalizedStringResource = canSnooze
            ? "B · 스누즈 \(snoozeCount)/\(Self.maxSnooze)"
            : "B · 스누즈 모두 사용"
        let alert: AlarmPresentation.Alert
        if canSnooze {
            alert = AlarmPresentation.Alert(
                title: title,
                stopButton: AlarmButton(text: "정지", textColor: .white, systemImageName: "stop.circle"),
                secondaryButton: AlarmButton(text: "스누즈", textColor: .white, systemImageName: "repeat"),
                secondaryButtonBehavior: .custom
            )
        } else {
            alert = AlarmPresentation.Alert(
                title: title,
                stopButton: AlarmButton(text: "정지", textColor: .white, systemImageName: "stop.circle"),
                secondaryButton: nil,
                secondaryButtonBehavior: nil
            )
        }
        let attributes = AlarmAttributes(
            presentation: AlarmPresentation(alert: alert),
            metadata: PoCAlarmMetadata(scenario: "B", snoozeCount: snoozeCount, videoID: videoID),
            tintColor: .blue
        )
        let configuration = PoCAlarmConfiguration(
            schedule: schedule(for: date, daily: daily),
            attributes: attributes,
            stopIntent: StopAlarmIntent(alarmID: id.uuidString),
            secondaryIntent: canSnooze ? CustomSnoozeIntent(alarmID: id.uuidString, snoozeCount: snoozeCount) : nil,
            sound: .default
        )
        await schedule(id: id, configuration: configuration, label: "B(\(snoozeCount)/\(Self.maxSnooze))", date: date, daily: daily)
    }

    /// 시나리오 C: 보조 버튼 = "영상 보기". 누르면 앱이 열리고 영상 재생.
    func scheduleScenarioC(at date: Date, daily: Bool) async {
        let id = UUID()
        let alert = AlarmPresentation.Alert(
            title: "C · 영상 보기",
            stopButton: AlarmButton(text: "정지", textColor: .white, systemImageName: "stop.circle"),
            secondaryButton: AlarmButton(text: "영상 보기", textColor: .white, systemImageName: "play.rectangle.fill"),
            secondaryButtonBehavior: .custom
        )
        let attributes = AlarmAttributes(
            presentation: AlarmPresentation(alert: alert),
            metadata: PoCAlarmMetadata(scenario: "C", snoozeCount: 0, videoID: videoID),
            tintColor: .red
        )
        let configuration = PoCAlarmConfiguration(
            schedule: schedule(for: date, daily: daily),
            attributes: attributes,
            stopIntent: StopAlarmIntent(alarmID: id.uuidString),
            secondaryIntent: OpenVideoIntent(alarmID: id.uuidString),
            sound: .default
        )
        await schedule(id: id, configuration: configuration, label: "C", date: date, daily: daily)
    }

    private func schedule(for date: Date, daily: Bool) -> Alarm.Schedule {
        guard daily else { return .fixed(date) }
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        let time = Alarm.Schedule.Relative.Time(hour: parts.hour ?? 7, minute: parts.minute ?? 0)
        let everyDay: [Locale.Weekday] = [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]
        return .relative(Alarm.Schedule.Relative(time: time, repeats: .weekly(everyDay)))
    }

    private func schedule(id: UUID, configuration: PoCAlarmConfiguration, label: String, date: Date, daily: Bool) async {
        if authorization != .authorized {
            await requestAuthorization()
        }
        do {
            _ = try await manager.schedule(id: id, configuration: configuration)
            let f = DateFormatter()
            f.dateFormat = "HH:mm:ss"
            log.add("등록 \(label) \(short(id)) \(f.string(from: date))\(daily ? " 매일" : "")")
        } catch {
            log.add("등록 실패 \(label): \(error)")
        }
    }

    // MARK: 제어

    func stop(_ id: UUID) {
        do {
            try manager.stop(id: id)
        } catch {
            log.add("stop 실패 \(short(id)): \(error.localizedDescription)")
        }
    }

    func cancelAll() {
        for alarm in alarms {
            do {
                try manager.cancel(id: alarm.id)
            } catch {
                log.add("취소 실패 \(short(alarm.id)): \(error.localizedDescription)")
            }
        }
        log.add("모두 취소 (\(alarms.count)개)")
    }

    // MARK: 재생 요청

    /// 인텐트가 호출. 앱이 막 열리는 중일 수 있어 UserDefaults에도 남긴다.
    func requestPlayback(alarmID: String, source: String) {
        let request = PlaybackRequest(alarmID: alarmID, videoID: videoID, source: source, requestedAt: Date())
        if let data = try? JSONEncoder().encode(request) {
            UserDefaults.standard.set(data, forKey: pendingKey)
        }
        playback = request
        log.add("재생 요청: \(source) \(alarmID.prefix(8))")
    }

    /// 앱이 활성화될 때 남아 있는 재생 요청을 꺼낸다.
    func consumePendingPlayback() {
        guard let data = UserDefaults.standard.data(forKey: pendingKey),
              let request = try? JSONDecoder().decode(PlaybackRequest.self, from: data) else { return }
        UserDefaults.standard.removeObject(forKey: pendingKey)
        if playback == nil { playback = request }
    }

    func playInApp() {
        requestPlayback(alarmID: "-", source: "앱에서 바로 재생")
    }

    func closePlayback() {
        UserDefaults.standard.removeObject(forKey: pendingKey)
        playback = nil
    }

    // MARK: 표시용

    func short(_ id: UUID) -> String { String(id.uuidString.prefix(8)) }

    func describe(_ state: Alarm.State?) -> String {
        guard let state else { return "없음" }
        switch state {
        case .scheduled: return "대기"
        case .countdown: return "카운트다운"
        case .paused: return "일시정지"
        case .alerting: return "울림"
        @unknown default: return "알 수 없음"
        }
    }
}
