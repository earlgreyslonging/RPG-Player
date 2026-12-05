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
                    this.addEventListener('loadend', function(){if(this.status >= 400 || this.status === 0) log('HTTP '+this.status+' '+url);});
                    return originalOpen.apply(this,arguments);
                };
                function debugHooks() {
                    function wrap(obj,key,label) {
                        if (!obj || typeof obj[key] !== 'function' || obj[key]._rpgDebug) return;
                        var original = obj[key];
                        var wrapped = function() {
                            log(label + ' ' + Array.prototype.slice.call(arguments).map(function(a){return typeof a === 'string' ? a : '';}).join(' '));
                            try { return original.apply(this,arguments); }
                            catch(e) { log(label+' FAILED: '+e.stack); throw e; }
                        };
                        wrapped._rpgDebug = true; obj[key] = wrapped;
                    }
                    if(window.Window_Selectable) wrap(Window_Selectable.prototype,'processOk','Menu confirm');
                    if(window.Scene_Title) wrap(Scene_Title.prototype,'commandNewGame','New game');
                    if(window.SceneManager) wrap(SceneManager,'goto','Scene change');
                    if(window.AudioManager) {wrap(AudioManager,'playBgm','BGM');wrap(AudioManager,'playSe','Sound');}
                    if(window.Graphics) wrap(Graphics,'playVideo','Video');
                    if(window.WebAudio && WebAudio._context && !WebAudio._context._rpgDebug) {
                        var ctx=WebAudio._context, decode=ctx.decodeAudioData;
                        ctx._rpgDebug=true;
                        ctx.decodeAudioData=function(data,success,failure) {
                            var result=decode.call(this,data,function(buffer){log('Audio decoded');if(success)success(buffer);},function(err){log('Audio decode failed: '+err);if(failure)failure(err);});
                            if(result && result.catch) result.catch(function(err){log('Audio decode rejection: '+err);});
                            return result;
                        };
                        log('Audio context: '+ctx.state);
                    }
                }
                document.addEventListener('DOMContentLoaded',function(){
                    var toggle=document.createElement('button');
                    toggle.textContent='DEBUG';
                    toggle.style.cssText='position:fixed;top:8px;left:8px;z-index:2147483647;background:#222;color:#e8c46c;padding:8px;border:1px solid #e8c46c;';
                    var panel=document.createElement('pre');
                    panel.id='rpg-debug-log';
                    panel.style.cssText='display:none;position:fixed;top:48px;left:8px;right:8px;max-height:55vh;overflow:auto;white-space:pre-wrap;background:#111;color:#9f9;padding:8px;z-index:2147483647;font:11px monospace;';
                    toggle.addEventListener('click',function(){panel.style.display=panel.style.display==='none'?'block':'none';panel.textContent=logs.join(String.fromCharCode(10));});
                    document.body.appendChild(panel);
                    log('Diagnostics build active');
                });
                document.addEventListener('pointerdown',function(e){log('Touch '+Math.round(e.clientX)+','+Math.round(e.clientY)+' '+(e.target.textContent||'').slice(0,12));},true);
