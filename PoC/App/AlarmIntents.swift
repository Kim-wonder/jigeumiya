import AlarmKit
import AppIntents
import Foundation

/// 정지 버튼: 알람을 멈추고 로그만 남긴다 (시나리오 B, C).
struct StopAlarmIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "알람 정지"
    static var description = IntentDescription("알람을 멈춘다")

    @Parameter(title: "alarmID")
    var alarmID: String

    init(alarmID: String) { self.alarmID = alarmID }
    init() { self.alarmID = "" }

    @MainActor
    func perform() async throws -> some IntentResult {
        EventLog.shared.add("StopAlarmIntent \(alarmID.prefix(8))")
        if let id = UUID(uuidString: alarmID) {
            try? AlarmManager.shared.stop(id: id)
        }
        return .result()
    }
}

/// 정지 버튼 + 앱 열기: 시나리오 A. 정지하면 앱이 열리고 영상을 재생한다.
struct StopAndWatchIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "정지하고 영상 보기"
    static var description = IntentDescription("알람을 멈추고 앱에서 영상을 재생한다")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "alarmID")
    var alarmID: String

    init(alarmID: String) { self.alarmID = alarmID }
    init() { self.alarmID = "" }

    @MainActor
    func perform() async throws -> some IntentResult {
        EventLog.shared.add("StopAndWatchIntent \(alarmID.prefix(8))")
        if let id = UUID(uuidString: alarmID) {
            try? AlarmManager.shared.stop(id: id)
        }
        AlarmCenter.shared.requestPlayback(alarmID: alarmID, source: "정지 버튼")
        return .result()
    }
}

/// 보조 버튼 "영상 보기": 시나리오 C. 알람을 멈추고 앱을 열어 영상을 재생한다.
struct OpenVideoIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "영상 보기"
    static var description = IntentDescription("알람을 멈추고 앱에서 영상을 재생한다")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "alarmID")
    var alarmID: String

    init(alarmID: String) { self.alarmID = alarmID }
    init() { self.alarmID = "" }

    @MainActor
    func perform() async throws -> some IntentResult {
        EventLog.shared.add("OpenVideoIntent \(alarmID.prefix(8))")
        if let id = UUID(uuidString: alarmID) {
            try? AlarmManager.shared.stop(id: id)
        }
        AlarmCenter.shared.requestPlayback(alarmID: alarmID, source: "보조 버튼")
        return .result()
    }
}

/// 보조 버튼 "스누즈": 시나리오 B. 지금 알람을 멈추고 60초 뒤 알람을 새로 등록한다.
struct CustomSnoozeIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "스누즈"
    static var description = IntentDescription("60초 뒤 알람을 다시 등록한다")

    @Parameter(title: "alarmID")
    var alarmID: String

    @Parameter(title: "snoozeCount")
    var snoozeCount: Int

    init(alarmID: String, snoozeCount: Int) {
        self.alarmID = alarmID
        self.snoozeCount = snoozeCount
    }
    init() {
        self.alarmID = ""
        self.snoozeCount = 0
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let next = snoozeCount + 1
        EventLog.shared.add("CustomSnoozeIntent \(alarmID.prefix(8)) → \(next)/\(AlarmCenter.maxSnooze)")
        if let id = UUID(uuidString: alarmID) {
            try? AlarmManager.shared.stop(id: id)
        }
        let fireDate = Date().addingTimeInterval(AlarmCenter.snoozeSeconds)
        await AlarmCenter.shared.scheduleScenarioB(at: fireDate, daily: false, snoozeCount: next)
        return .result()
    }
}
