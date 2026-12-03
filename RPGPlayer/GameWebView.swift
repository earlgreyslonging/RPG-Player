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

            (function() {
                var messages = [];
                var panel;

                function report(message) {
                    messages.push(String(message));

                    if (!document.body) return;

                    if (!panel) {
                        panel = document.createElement('pre');
                        panel.style.cssText =
                            'position:fixed;top:45px;left:10px;right:10px;' +
                            'max-height:75vh;overflow:auto;' +
                            'background:rgba(0,0,0,0.92);color:#00ff88;' +
                            'padding:12px;font-size:12px;' +
                            'white-space:pre-wrap;z-index:2147483647;';
                        document.body.appendChild(panel);
                    }

                    panel.textContent = messages.slice(-25).join('\\n');
                }

                window.addEventListener('error', function(e) {
                    if (e.target && e.target !== window) {
                        report('RESOURCE FAILED: ' +
                            (e.target.src || e.target.href || e.target.tagName));
                    } else {
                        report('JS ERROR: ' + e.message +
                            ' at ' + e.filename + ':' + e.lineno);
                    }
                }, true);

                window.addEventListener('unhandledrejection', function(e) {
                    report('PROMISE ERROR: ' + String(e.reason));
                });

                var originalSend = XMLHttpRequest.prototype.send;

                XMLHttpRequest.prototype.send = function() {
                    this.addEventListener('load', function() {
                        if (this.status >= 400) {
                            report('HTTP ' + this.status + ': ' +
                                this.responseURL);
                        }
                    });

                    this.addEventListener('error', function() {
                        report('NETWORK ERROR: ' + this.responseURL);
                    });

                    return originalSend.apply(this, arguments);
                };

                document.addEventListener('DOMContentLoaded', function() {
                    report('HTML loaded');
                    report('URL: ' + location.href);
                });

                window.addEventListener('load', function() {
                    report('Window loaded');
                    report('PluginManager: ' + typeof PluginManager);
                    report('SceneManager: ' + typeof SceneManager);
                    report('PIXI: ' + typeof PIXI);
                });

                setTimeout(function() {
                    report('Startup check after 10 seconds');

                    fetch('/js/libs/pixi.js')
                        .then(function(response) {
                            report('PIXI HTTP status: ' + response.status);
                            report('PIXI MIME: ' +
                                response.headers.get('content-type'));
                            return response.text();
                        })
                        .then(function(body) {
                            report('PIXI length: ' + body.length);
                            report('PIXI content: ' + body.slice(0, 150));
                        })
                        .catch(function(error) {
                            report('PIXI FETCH FAILED: ' + error.message);
                        });


                    if (typeof DataManager !== 'undefined') {
                        try {
                            report('Database ready: ' +
                                DataManager.isDatabaseLoaded());
                        } catch (e) {
                            report('DATABASE ERROR: ' + e.message);
                        }
                    }

                    if (typeof SceneManager !== 'undefined') {
                        report('Current scene: ' +
                            (SceneManager._scene ?
                            SceneManager._scene.constructor.name : 'none'));
                    }
                }, 10000);
            })();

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