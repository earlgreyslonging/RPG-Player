import SwiftUI
import WebKit
import Swifter

struct GameWebView: UIViewRepresentable {
    let gameURL: URL

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()

        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.websiteDataStore = .default()

        config.userContentController.add(
            context.coordinator,
            name: "gameError"
        )

        let script = WKUserScript(
            source: """
            window.isIOSPlayer = true;

            window.addEventListener('error', function(e) {
                window.webkit.messageHandlers.gameError.postMessage(
                    e.message + ' at ' + e.filename + ':' + e.lineno
                );
            });

            window.addEventListener('unhandledrejection', function(e) {
                window.webkit.messageHandlers.gameError.postMessage(
                    String(e.reason)
                );
            });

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

        webView.navigationDelegate = context.coordinator
        context.coordinator.webView = webView

        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.pinchGestureRecognizer?.isEnabled = false
        webView.allowsBackForwardNavigationGestures = false

        if #available(iOS 16.4, *) {
            webView.isInspectable = true
        }

        let server = context.coordinator.server
        let gameFolder = gameURL.deletingLastPathComponent()

        server.listenAddressIPv4 = "127.0.0.1"

server.listenAddressIPv4 = "127.0.0.1"

if let files = FileManager.default.enumerator(
    at: gameFolder,
    includingPropertiesForKeys: [
        .isRegularFileKey,
        .isSymbolicLinkKey
    ]
) {
    for case let fileURL as URL in files {
        guard let values = try? fileURL.resourceValues(
            forKeys: [
                .isRegularFileKey,
                .isSymbolicLinkKey
            ]
        ),
        values.isRegularFile == true,
        values.isSymbolicLink != true else {
            continue
        }

        let relativePath = String(
            fileURL.path.dropFirst(
                gameFolder.path.count + 1
            )
        )

        server["/" + relativePath] = shareFile(
            fileURL.path
        )
    }
}

server["/"] = shareFile(gameURL.path)
        )

        do {
            try server.start(
                8080,
                forceIPv4: true,
                priority: .userInitiated
            )

            let url = URL(
                string: "http://127.0.0.1:8080/index.html"
            )!

            webView.load(URLRequest(url: url))

        } catch {
            context.coordinator.showError(
                "Local server failed: \(error.localizedDescription)"
            )
        }

        return webView
    }

    func updateUIView(
        _ uiView: WKWebView,
        context: Context
    ) {}

    static func dismantleUIView(
        _ uiView: WKWebView,
        coordinator: Coordinator
    ) {
        uiView.stopLoading()

        uiView.configuration.userContentController
            .removeScriptMessageHandler(forName: "gameError")

        coordinator.server.stop()
    }

    final class Coordinator: NSObject,
                             WKNavigationDelegate,
                             WKScriptMessageHandler {

        let server = HttpServer()
        weak var webView: WKWebView?

        private var errorDisplayed = false

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            let error = String(describing: message.body)

            print("RPG Player Error: \(error)")

            showError(error)
        }

        func webView(
            _ webView: WKWebView,
            didFail navigation: WKNavigation!,
            withError error: Error
        ) {
            showError(error.localizedDescription)
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            showError(error.localizedDescription)
        }

        func webViewWebContentProcessDidTerminate(
            _ webView: WKWebView
        ) {
            showError("The game engine stopped unexpectedly.")
        }

        func showError(_ message: String) {
            DispatchQueue.main.async {
                guard !self.errorDisplayed else {
                    return
                }

                self.errorDisplayed = true

                let alert = UIAlertController(
                    title: "Game Engine Error",
                    message: message,
                    preferredStyle: .alert
                )

                alert.addAction(
                    UIAlertAction(
                        title: "OK",
                        style: .default
                    )
                )

                var controller = self.webView?
                    .window?.rootViewController

                while let presented =
                    controller?.presentedViewController {
                    controller = presented
                }

                controller?.present(
                    alert,
                    animated: true
                )
            }
        }
    }
}