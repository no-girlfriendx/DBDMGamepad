import SwiftUI
import WebKit

struct StreamWebView: UIViewRepresentable {
    @ObservedObject var bridge: GamepadBridge

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let script = WKUserScript(
            source: GamepadBridge.injectionJS,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        )
        config.userContentController.addUserScript(script)

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.scrollView.isScrollEnabled = false
        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"
        bridge.webView = webView
        if let url = URL(string: "https://geforcenow.com") {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct ContentView: View {
    @StateObject private var bridge = GamepadBridge()

    var body: some View {
        ZStack {
            StreamWebView(bridge: bridge)
                .ignoresSafeArea()
            OverlayView(bridge: bridge)
        }
    }
}
