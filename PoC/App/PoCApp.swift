import AVFoundation
import SwiftUI

@main
struct TubeAlarmPoCApp: App {
    @StateObject private var center = AlarmCenter.shared
    @StateObject private var log = EventLog.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // 무음 모드에서도 영상 소리가 나도록 재생용 오디오 세션을 쓴다.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    var body: some Scene {
        WindowGroup {
            PoCHomeView()
                .environmentObject(center)
                .environmentObject(log)
                .fullScreenCover(item: $center.playback) { request in
                    PlayerScreen(request: request) { center.closePlayback() }
                }
                .onAppear {
                    log.add("앱 실행")
                    center.startObserving()
                    center.consumePendingPlayback()
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        center.refreshAuthorization()
                        center.consumePendingPlayback()
                    }
                }
        }
    }
}
