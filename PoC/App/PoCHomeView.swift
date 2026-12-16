import AlarmKit
import SwiftUI

/// 테스트 화면. 디자인 없이 버튼과 로그만 있다.
struct PoCHomeView: View {
    @EnvironmentObject private var center: AlarmCenter
    @EnvironmentObject private var log: EventLog

    @State private var fireDate = Date().addingTimeInterval(60)
    @State private var daily = false
    @State private var videoInput = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("1. 알람 권한") {
                    LabeledContent("상태", value: AlarmCenter.describe(center.authorization))
                    Button("권한 요청") {
                        Task { await center.requestAuthorization() }
                    }
                }

                Section {
                    LabeledContent("영상 ID", value: center.videoID)
                    TextField("유튜브 링크 또는 영상 ID", text: $videoInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit(applyVideoInput)
                    Button("이 영상으로 바꾸기", action: applyVideoInput)
                        .disabled(videoInput.isEmpty)
                    Button("앱에서 바로 재생") { center.playInApp() }
                } header: {
                    Text("2. 테스트 영상")
                }

                Section {
                    DatePicker("울릴 시각", selection: $fireDate, displayedComponents: [.hourAndMinute])
                    Button("지금부터 1분 뒤로 맞추기") {
                        fireDate = Date().addingTimeInterval(60)
                    }
                    Toggle("매일 반복", isOn: $daily)
                    Button("A · 시스템 스누즈") {
                        Task { await center.scheduleScenarioA(at: normalized(fireDate), daily: daily) }
                    }
                    Button("B · 직접 만든 스누즈") {
                        Task { await center.scheduleScenarioB(at: normalized(fireDate), daily: daily) }
                    }
                    Button("C · 영상 보기 버튼") {
                        Task { await center.scheduleScenarioC(at: normalized(fireDate), daily: daily) }
                    }
                } header: {
                    Text("3. 알람 시나리오")
                } footer: {
                    Text("시나리오를 등록한 뒤 iPhone을 잠그고 기다린다.")
                }

                Section("4. 등록된 알람 (\(center.alarms.count))") {
                    ForEach(center.alarms, id: \.id) { alarm in
                        LabeledContent(center.short(alarm.id), value: center.describe(alarm.state))
                    }
                    Button("모두 취소", role: .destructive) { center.cancelAll() }
                        .disabled(center.alarms.isEmpty)
                }

                Section {
                    ShareLink(item: log.shareText) {
                        Label("로그 공유", systemImage: "square.and.arrow.up")
                    }
                    Button("로그 지우기", role: .destructive) { log.clear() }
                    ForEach(log.entries, id: \.self) { line in
                        Text(line)
                            .font(.caption.monospaced())
                    }
                } header: {
                    Text("5. 이벤트 로그")
                }
            }
            .navigationTitle("알람 PoC")
        }
    }

    /// 분 단위로 고른 시각이 이미 지났으면 다음 날로 옮긴다.
    private func normalized(_ date: Date) -> Date {
        let calendar = Calendar.current
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        var target = calendar.date(bySettingHour: parts.hour ?? 0, minute: parts.minute ?? 0, second: 0, of: Date()) ?? date
        if target <= Date() { target = calendar.date(byAdding: .day, value: 1, to: target) ?? target }
        return target
    }

    private func applyVideoInput() {
        let id = Self.extractVideoID(from: videoInput)
        guard !id.isEmpty else { return }
        center.videoID = id
        log.add("테스트 영상 변경: \(id)")
        videoInput = ""
    }

    /// PoC용 간단한 추출. 정식 버전은 FR-10·11에서 별도로 만든다.
    static func extractVideoID(from text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), let host = url.host?.lowercased() else { return trimmed }
        if host.contains("youtu.be") {
            return url.pathComponents.dropFirst().first ?? ""
        }
        if let v = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "v" })?.value {
            return v
        }
        let parts = url.pathComponents
        if let index = parts.firstIndex(where: { $0 == "shorts" || $0 == "embed" || $0 == "live" }), index + 1 < parts.count {
            return parts[index + 1]
        }
        return trimmed
    }
}
