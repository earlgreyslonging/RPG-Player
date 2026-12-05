import SwiftUI
import WebKit
import Swifter
import AVFoundation

struct GameWebView: UIViewRepresentable {
    let gameURL: URL

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        let config = WKWebViewConfiguration()

        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.websiteDataStore = .default()

        config.userContentController.add(
            context.coordinator,
            name: "gameError"
        )

        config.userContentController.add(context.coordinator, name: "launchReady")
        config.userContentController.add(context.coordinator, name: "serverRecovery")
        let folder = gameURL.deletingLastPathComponent()
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)
        var extensions = Set<String>()
        while let file = files?.nextObject() as? URL {
            extensions.insert(file.pathExtension.lowercased())
        }
        let preferOgg = extensions.contains("rpgmvo") && !extensions.contains("rpgmvm") || extensions.contains("ogg") && !extensions.contains("m4a")
        let preferWebM = extensions.contains("webm") && !extensions.contains("mp4")
        let script = WKUserScript(
            source: """

            window.isIOSPlayer = true;
            (function() {
                var logs = [];
                window.rpgDiagnosticLogs = logs;
                function log(message) {
                    logs.push(String(message));
                    if (logs.length > 100) logs.shift();
                    var panel = document.getElementById('rpg-debug-log');
                    if (panel) { panel.textContent = logs.join(String.fromCharCode(10)); panel.scrollTop = panel.scrollHeight; }
                }
                window.addEventListener('error', function(e) {
                    log('ERROR: ' + (e.message || (e.target && e.target.src) || 'unknown'));
                }, true);
                window.addEventListener('unhandledrejection', function(e){log('PROMISE: '+String(e.reason));});
                var originalOpen = XMLHttpRequest.prototype.open;
                XMLHttpRequest.prototype.open = function(method,url) {
                    this.addEventListener('loadend', function(){
                        if(this.status >= 400 || this.status === 0) log('HTTP '+this.status+' '+url);
                        if(this.status === 0 && String(method).toUpperCase() === 'GET' && String(url).indexOf('data/') === 0) {
                            recoveryPending = true;
                            if (!document.hidden && recoveryAttempts < 3) {
                                window.webkit.messageHandlers.serverRecovery.postMessage('resource');
                            }
                        }
                        if(this.status >= 200 && this.status < 300 && String(url).indexOf('data/') === 0) {
                            recoveryPending = false; recoveryAttempts = 0;
                        }
                    }, {once:true});
                    return originalOpen.apply(this,arguments);
                };
                var recoveryPending = false;
                var recoveryAttempts = 0;
                var recoveryTimer = null;
                window.rpgRecoverResources = function() {
                    log('Build 41 local server recovery check complete');
                    if (!recoveryPending || recoveryTimer || document.hidden || recoveryAttempts >= 3) return;
                    recoveryTimer = setTimeout(function(){
                        recoveryTimer = null;
                        if (!recoveryPending || document.hidden) return;
                        var button = document.getElementById('retryButton');
                        if (!button && window.Graphics && Graphics._errorPrinter) {
                            button = Graphics._errorPrinter.querySelector('button');
                        }
                        if (button && button.textContent.trim().toLowerCase() === 'retry') {
                            recoveryAttempts++;
                            recoveryPending = false;
                            log('Resource recovery retry '+recoveryAttempts);
                            button.click();
                        }
                    }, 350);
                };
                function debugHooks() {
                    function wrap(obj,key,label) {
                        if (!obj || typeof obj[key] !== 'function' || obj[key]._rpgDebug) return;
                        var original = obj[key];
                        var wrapped = function() {
                            log(label + ' ' + Array.prototype.slice.call(arguments).map(function(a){return typeof a === 'string' ? a : '';}).join(' '));
