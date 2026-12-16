import Foundation
import SwiftUI

/// PoC 동작을 시간순으로 남기는 로그. 앱을 껐다 켜도 남도록 UserDefaults에 저장한다.
@MainActor
final class EventLog: ObservableObject {
    static let shared = EventLog()

    @Published private(set) var entries: [String] = []

    private let key = "poc.eventLog"
    private let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "MM-dd HH:mm:ss"
        return f
    }()

    private init() {
        entries = UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    func add(_ message: String) {
        let line = "[\(formatter.string(from: Date()))] \(message)"
        entries.insert(line, at: 0)
        if entries.count > 500 { entries.removeLast(entries.count - 500) }
        UserDefaults.standard.set(entries, forKey: key)
        print(line)
    }

    func clear() {
        entries = []
        UserDefaults.standard.removeObject(forKey: key)
    }

    /// 대화창에 붙여넣기 좋은 순서(오래된 것부터)로 만든 전체 로그
    var shareText: String {
        entries.reversed().joined(separator: "\n")
    }
}
