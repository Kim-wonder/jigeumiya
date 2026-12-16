import SwiftUI
import WebKit

/// 공식 YouTube IFrame Player를 WKWebView에 띄운다.
/// 페이지 주소를 https://<번들ID>로 두어 YouTube가 요구하는 앱 식별 정보(Referer)를 보낸다 (오류 153 방지).
struct YouTubePlayerView: UIViewRepresentable {
    let videoID: String
    /// 재생 요청 시각. 재생이 시작되면 여기서부터 걸린 시간을 로그로 남긴다.
    let requestedAt: Date
    @Binding var status: String
    @Binding var webView: WKWebView?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(context.coordinator, name: "yt")

        let view = WKWebView(frame: .zero, configuration: config)
        view.isOpaque = false
        view.backgroundColor = .black
        view.scrollView.isScrollEnabled = false

        let bundleID = Bundle.main.bundleIdentifier ?? "com.glow2myself.tubealarmpoc"
        let origin = "https://\(bundleID.lowercased())"
        view.loadHTMLString(Self.html(videoID: videoID, origin: origin), baseURL: URL(string: origin))
        DispatchQueue.main.async { webView = view }
        return view
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "yt")
    }

    final class Coordinator: NSObject, WKScriptMessageHandler {
        var parent: YouTubePlayerView
        private var reportedStart = false

        init(_ parent: YouTubePlayerView) { self.parent = parent }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
            Task { @MainActor in
                let log = EventLog.shared
                switch type {
                case "ready":
                    parent.status = "플레이어 준비됨"
                    log.add("플레이어 준비됨")
                case "state":
                    let code = body["data"] as? Int ?? -9
                    parent.status = Self.describe(code)
                    if code == 1, !reportedStart {
                        reportedStart = true
                        let seconds = Date().timeIntervalSince(parent.requestedAt)
                        log.add(String(format: "▶️ 재생 시작까지 %.1f초", seconds))
                    }
                case "error":
                    let code = body["data"] as? Int ?? -1
                    parent.status = "오류 \(code)"
                    log.add("플레이어 오류 \(code)")
                default:
                    break
                }
            }
        }

        static func describe(_ code: Int) -> String {
            switch code {
            case -1: return "시작 전 (자동재생 막힘 가능)"
            case 0: return "끝남"
            case 1: return "재생 중"
            case 2: return "일시정지"
            case 3: return "버퍼링"
            case 5: return "대기 (자동재생 막힘 가능)"
            default: return "상태 \(code)"
            }
        }
    }

    static func html(videoID: String, origin: String) -> String {
        """
        <!DOCTYPE html>
        <html><head>
        <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
        <style>html,body{margin:0;padding:0;background:#000;height:100%;overflow:hidden}#player{width:100%;height:100%}</style>
        </head><body>
        <div id="player"></div>
        <script>
          function post(m){ try { window.webkit.messageHandlers.yt.postMessage(m); } catch(e){} }
          var tag = document.createElement('script');
          tag.src = "https://www.youtube.com/iframe_api";
          document.head.appendChild(tag);
          var player;
          function onYouTubeIframeAPIReady() {
            player = new YT.Player('player', {
              width: '100%', height: '100%',
              videoId: '\(videoID)',
              playerVars: { autoplay: 1, playsinline: 1, rel: 0, origin: '\(origin)' },
              events: {
                onReady: function(e){ post({type:'ready'}); e.target.unMute(); e.target.playVideo(); },
                onStateChange: function(e){ post({type:'state', data:e.data}); },
                onError: function(e){ post({type:'error', data:e.data}); }
              }
            });
          }
          function playNow(){ if (player) { player.unMute(); player.playVideo(); } }
        </script>
        </body></html>
        """
    }
}
