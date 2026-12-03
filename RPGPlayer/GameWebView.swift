import SwiftUI
import WebKit

struct GameWebView: UIViewRepresentable {
    let gameURL: URL

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()

        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.websiteDataStore = .default()

        let script = WKUserScript(
            source: """
            window.isIOSPlayer = true;

            document.addEventListener('contextmenu', function(e) {
                e.preventDefault();
            });

            document.addEventListener('gesturestart', function(e) {
                e.preventDefault();
            });

            """,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )

        config.userContentController.addUserScript(script)

        let webView = WKWebView(
            frame: .zero,
            configuration: config
        )

        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.pinchGestureRecognizer?.isEnabled = false

        webView.allowsBackForwardNavigationGestures = false

        webView.loadFileURL(
            gameURL,
            allowingReadAccessTo:
                gameURL.deletingLastPathComponent()
        )

        return webView
    }

    func updateUIView(
        _ uiView: WKWebView,
        context: Context
    ) {
    }
}