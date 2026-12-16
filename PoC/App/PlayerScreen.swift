import SwiftUI
import WebKit

/// 알람에서 열린 재생 화면. 어떤 경로로 열렸는지와 알람 ID를 보여준다.
struct PlayerScreen: View {
    let request: PlaybackRequest
    let onClose: () -> Void

    @State private var status = "불러오는 중"
    @State private var webView: WKWebView?

    var body: some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Label("열린 경로: \(request.source)", systemImage: "arrow.right.circle")
                Label("알람 ID: \(request.alarmID.prefix(8))", systemImage: "number")
                Label("영상 ID: \(request.videoID)", systemImage: "play.rectangle")
                Label("상태: \(status)", systemImage: "info.circle")
            }
            .font(.subheadline)
            .frame(maxWidth: .infinity, alignment: .leading)

            // YouTube 약관: 플레이어 최소 200×200pt, 위에 다른 UI를 겹치지 않는다.
            YouTubePlayerView(
                videoID: request.videoID,
                requestedAt: request.requestedAt,
                status: $status,
                webView: $webView
            )
            .aspectRatio(16 / 9, contentMode: .fit)
            .frame(minWidth: 200, minHeight: 200)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            Button {
                webView?.evaluateJavaScript("playNow()")
                EventLog.shared.add("재생 버튼 누름")
            } label: {
                Label("재생", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            Button("닫기", action: onClose)
                .buttonStyle(.bordered)

            Spacer()
        }
        .padding()
    }
}
