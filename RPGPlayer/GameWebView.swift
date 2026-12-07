import SwiftUI
import WebKit
import Swifter
import AVFoundation

struct GameWebView: UIViewRepresentable {
    let gameURL: URL
    static var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
    }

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
                var buildLabel = "Build \(Self.buildNumber)";
                var logs = [];
                window.rpgDiagnosticLogs = logs;
                function log(message) {
                    logs.push(String(message));
                    if (logs.length > 300) logs.shift();
                    var panel = document.getElementById('rpg-debug-log');
                    if (panel) { panel.textContent = logs.join(String.fromCharCode(10)); panel.scrollTop = panel.scrollHeight; }
                }
                window.addEventListener('error', function(e) {
                    log('ERROR: ' + (e.message || (e.target && e.target.src) || 'unknown'));
                }, true);
                window.addEventListener('unhandledrejection', function(e){
                    log('PROMISE: '+String(e.reason)+' '+mediaContext());
                });
                function mediaContext() {
                    var sm = window.SceneManager, scene = sm && sm._scene;
                    var video = window.Graphics && Graphics._video;
                    return 'scene='+(scene && scene.constructor.name)+' started='+(sm && sm._sceneStarted)+
                        ' hidden='+document.hidden+' videoReady='+(video && video.readyState)+
                        ' videoNetwork='+(video && video.networkState)+
                        ' legacyInline='+(video && video.classList.contains('IIV'));
                }
                document.addEventListener('abort', function(e) {
                    if (e.target && e.target.tagName === 'VIDEO') log('Video abort '+mediaContext());
                }, true);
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
                    log('Local server recovery check complete');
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
                    log(buildLabel + ' diagnostics active');
                });
                document.addEventListener('pointerdown',function(e){log('Touch '+Math.round(e.clientX)+','+Math.round(e.clientY)+' '+(e.target.textContent||'').slice(0,12));},true);
                setInterval(debugHooks,250);
                var launchCheck = setInterval(function(){
                    var sm = window.SceneManager;
                    var scene = sm && sm._scene;
                    if (scene && sm._sceneStarted && !(window.Scene_Boot && scene instanceof Scene_Boot)) {
                        clearInterval(launchCheck);
                        window.webkit.messageHandlers.launchReady.postMessage("ready");
                    }
                }, 100);
                function mediaCompatibility() {
                    if (\(preferOgg ? "true" : "false") && window.AudioManager) {
                        AudioManager.audioFileExt = function(){return '.ogg';};
                    }
                    if (\(preferWebM ? "true" : "false")) {
                        if (window.Graphics) Graphics.videoFileExt = function(){return '.webm';};
                        if (window.Game_Interpreter) Game_Interpreter.prototype.videoFileExt = function(){return '.webm';};
                    }
                }
                window.addEventListener('load', mediaCompatibility, true);
                function viewport() {
                    var meta = document.querySelector('meta[name="viewport"]');
                    if (!meta) {
                        meta = document.createElement('meta');
                        meta.name = 'viewport';
                        document.head.appendChild(meta);
                    }
                    meta.content = 'width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no';
                }
                function fit() {
                    if (!window.Graphics || !Graphics._canvas || !Graphics._width || !Graphics._height) return;
                    var scale = Math.min(window.innerWidth / Graphics._width, window.innerHeight / Graphics._height);
                    if (!isFinite(scale) || scale <= 0) return;
                    Graphics._realScale = scale;
                    Graphics.pageToCanvasX = function(x) {
                        var r = this._canvas.getBoundingClientRect();
                        return Math.round((x - window.scrollX - r.left) * this._width / r.width);
                    };
                    Graphics.pageToCanvasY = function(y) {
                        var r = this._canvas.getBoundingClientRect();
                        return Math.round((y - window.scrollY - r.top) * this._height / r.height);
                    };
                    [Graphics._canvas, Graphics._upperCanvas, Graphics._video, Graphics._errorPrinter].forEach(function(el) {
                        if (!el) return;
                        el.style.setProperty('width', Graphics._width * scale + 'px', 'important');
                        el.style.setProperty('height', Graphics._height * scale + 'px', 'important');
                        el.style.setProperty('position', 'absolute', 'important');
                        el.style.setProperty('inset', '0', 'important');
                        el.style.setProperty('margin', 'auto', 'important');
                    });
                }
                function install() {
                    viewport();
                    mediaCompatibility();
                    if (!window.Graphics || !Graphics._canvas) return;
                    if (!Graphics._iosFitInstalled) {
                        var original = Graphics._updateRealScale;
                        Graphics._updateRealScale = function() {
                            if (original) original.apply(this, arguments);
                            this._realScale = Math.min(window.innerWidth / this._width, window.innerHeight / this._height);
                        };
                        var update = Graphics._updateAllElements;
                        Graphics._updateAllElements = function() {
                            if (update) update.apply(this, arguments);
                            fit();
                        };
                        Graphics._iosFitInstalled = true;
                    }
                    fit();
                }
                function unlockAudio() {
                    if (window.WebAudio && WebAudio._context && WebAudio._context.state !== 'running') {
                        WebAudio._context.resume().then(function(){log('Audio context '+WebAudio._context.state);}).catch(function(e){log('Audio resume '+e);});
                    }
                }
                
                // Independent media-element output; WebAudio is used only to decode.
                var mediaPlayers=new Set();
                function installMediaOutput(){
                    if(!window.WebAudio || !WebAudio.prototype._startPlaying || WebAudio.prototype._iosMediaOutput)return;
                    var p=WebAudio.prototype;
                    p._iosMediaOutput=true;
                    var remove=p._removeNodes, seek=p.seek, fadeIn=p.fadeIn, fadeOut=p.fadeOut, stop=p.stop;
                    function wav(buffer){
                        var n=buffer.length,c=Math.min(buffer.numberOfChannels,2), bytes=n*c*2;
                        var data=new ArrayBuffer(44+bytes),v=new DataView(data);
                        function tag(o,t){for(var i=0;i<t.length;i++)v.setUint8(o+i,t.charCodeAt(i));}
                        tag(0,'RIFF');v.setUint32(4,36+bytes,true);tag(8,'WAVE');tag(12,'fmt ');
                        v.setUint32(16,16,true);v.setUint16(20,1,true);v.setUint16(22,c,true);
                        v.setUint32(24,buffer.sampleRate,true);v.setUint32(28,buffer.sampleRate*c*2,true);
                        v.setUint16(32,c*2,true);v.setUint16(34,16,true);tag(36,'data');v.setUint32(40,bytes,true);
                        var channels=[];for(var j=0;j<c;j++)channels.push(buffer.getChannelData(j));
                        for(var i=0;i<n;i++)for(var j=0;j<c;j++){var x=Math.max(-1,Math.min(1,channels[j][i]));v.setInt16(44+(i*c+j)*2,x<0?x*32768:x*32767,true);}
                        return URL.createObjectURL(new Blob([data],{type:'audio/wav'}));
                    }
                    function volume(b){return Math.max(0,Math.min(1,b._volume*(typeof WebAudio._masterVolume==='number'?WebAudio._masterVolume:1)));}
                    function resume(b){if(b._iosMedia && !document.hidden)b._iosMedia.play().catch(function(e){log('Media playback: '+e+' '+mediaContext());});}
                    p._startPlaying=function(loop,offset){
                        this._removeEndTimer();this._removeNodes();
                        var b=this,a=new Audio(),url=wav(this._buffer);
                        this._iosMedia=a;this._iosMediaURL=url;this._iosLoop=loop;this._iosFadingOut=false;
                        a.preload='auto';a.src=url;a.volume=volume(this);a.playbackRate=this._pitch||1;
                        a.loop=!!loop && !this._loopStart && this._loopLength>=this._totalTime-0.05;
                        a.addEventListener('loadedmetadata',function(){if(b._iosMedia!==a)return;try{a.currentTime=Math.max(0,Math.min(offset||0,a.duration||0));}catch(e){}resume(b);},{once:true});
                        a.addEventListener('ended',function(){if(b._iosMedia!==a)return;if(loop){a.currentTime=b._loopStart||0;resume(b);}else b.stop();});
                        a.addEventListener('timeupdate',function(){if(loop && !a.loop && b._loopLength>0 && a.currentTime>=b._loopStart+b._loopLength){a.currentTime=b._loopStart;}});
                        mediaPlayers.add(this);resume(this);
                    };
                    p._removeNodes=function(){
                        if(this._iosMedia){var a=this._iosMedia;this._iosMedia=null;mediaPlayers.delete(this);a.pause();a.removeAttribute('src');a.load();URL.revokeObjectURL(this._iosMediaURL);this._iosMediaURL=null;}
                        this._iosFadingOut=false;
                        clearInterval(this._iosFade);remove.apply(this,arguments);
                    };
                    p.stop=function(){this._autoPlay=false;return stop.apply(this,arguments);};
                    p.isPlaying=function(){return !!(this._iosMedia||this._sourceNode);};
                    p.seek=function(){return this._iosMedia?this._iosMedia.currentTime:seek.apply(this,arguments);};
                    ['volume','pitch'].forEach(function(k){var d=Object.getOwnPropertyDescriptor(p,k);if(!d)return;Object.defineProperty(p,k,{configurable:true,get:d.get,set:function(v){if(this._iosMedia){this['_'+k]=v;if(k==='volume')this._iosMedia.volume=volume(this);else this._iosMedia.playbackRate=v||1;}else d.set.call(this,v);}});});
                    function fade(b,d,to){clearInterval(b._iosFade);var a=b._iosMedia,from=a.volume,start=Date.now();b._iosFade=setInterval(function(){if(b._iosMedia!==a){clearInterval(b._iosFade);return;}var t=Math.min(1,(Date.now()-start)/Math.max(1,d*1000));a.volume=from+(to-from)*t;if(t===1){clearInterval(b._iosFade);if(b._iosFadingOut && to===0){log('Audio fade completed; stopping track');b.stop();}}},40);}
                    p.fadeIn=function(d){if(!this._iosMedia)return fadeIn.apply(this,arguments);this._iosFadingOut=false;this._iosMedia.volume=0;fade(this,d,volume(this));};
                    p.fadeOut=function(d){this._autoPlay=false;if(!this._iosMedia)return fadeOut.apply(this,arguments);this._iosFadingOut=true;fade(this,d,0);};
                    var master=WebAudio.setMasterVolume;if(master)WebAudio.setMasterVolume=function(){master.apply(this,arguments);mediaPlayers.forEach(function(b){if(!b._iosFadingOut)b._iosMedia.volume=volume(b);});};
                    log('Independent media audio output active');
                }
                window.addEventListener('load',installMediaOutput,true);
                setInterval(installMediaOutput,250);
                document.addEventListener('visibilitychange',function(){mediaPlayers.forEach(function(b){if(document.hidden)b._iosMedia.pause();else if(!b._iosFadingOut) b._iosMedia.play().catch(function(e){log('Media resume: '+e+' '+mediaContext());});});});

                var audioRecoveryBusy = false;
                window.rpgResumeAudio = function(force) {
                    if(document.hidden || audioRecoveryBusy) return;
                    if(mediaPlayers.size){mediaPlayers.forEach(function(b){if(!b._iosFadingOut)b._iosMedia.play().catch(function(e){log('Media recovery: '+e+' '+mediaContext());});});log('Media recovery tracks '+mediaPlayers.size);return;}
                    var wa=window.WebAudio, ctx=wa && wa._context;
                    if(!ctx) return;
                    audioRecoveryBusy=true;
                    var before=ctx.currentTime;
                    var resume;
                    try { resume=ctx.resume(); } catch(e) { resume=Promise.reject(e); }
                    function restoreGain(){
                        try {
                            if(typeof wa._onShow==='function') wa._onShow();
                            if(window.Html5Audio && typeof Html5Audio._onShow==='function') Html5Audio._onShow();
                            if(wa._masterGainNode){
                                var gain=wa._masterGainNode.gain;
                                gain.cancelScheduledValues(ctx.currentTime);
                                gain.setValueAtTime(typeof wa._masterVolume==='number'?wa._masterVolume:1,ctx.currentTime);
                            }
                        } catch(e){log('Audio gain recovery: '+e);}
                    }
                    restoreGain();
                    Promise.resolve(resume).then(restoreGain).catch(function(e){log('Audio resume: '+e);});
                    setTimeout(function(){
                        audioRecoveryBusy=false;
                        if(document.hidden)return;
                        restoreGain();
                        log('Audio recovery: '+ctx.state+' clock '+(ctx.currentTime-before).toFixed(3));
                        var stalled=ctx.state!=='running' || ctx.currentTime-before<0.02;
                        if(stalled && force!==true){log('Audio stalled; manual recovery required');return;}
                        if((force===true || stalled) && window.AudioManager){
                            try {
                                var a=AudioManager;
                                var bgm=a.saveBgm && a.saveBgm(), bgs=a.saveBgs && a.saveBgs();
                                if(stalled){
                                    var C=window.AudioContext || window.webkitAudioContext;
                                    if(!C)throw new Error('AudioContext unavailable');
                                    var fresh=new C();
                                    var master=fresh.createGain();
                                    master.gain.value=typeof wa._masterVolume==='number'?wa._masterVolume:1;
                                    master.connect(fresh.destination);
                                    a.stopBgm();a.stopBgs();
                                    if(a.stopMe)a.stopMe();
                                    if(a.stopSe)a.stopSe();
                                    (a._staticBuffers||[]).forEach(function(b){if(b.stop)b.stop();});
                                    a._staticBuffers=[];
                                    wa._context=fresh;
                                    wa._masterGainNode=master;
                                    wa._unlocked=false;
                                    try{ctx.close().catch(function(){});}catch(e){}
                                    fresh.resume().then(function(){log('New audio context '+fresh.state);}).catch(function(e){log('New audio resume '+e);});
                                    log('Audio device context replaced');
                                }else{
                                    a.stopBgm();a.stopBgs();
                                }
                                if(bgm && bgm.name)a.playBgm(bgm,bgm.pos||0);
                                if(bgs && bgs.name)a.playBgs(bgs,bgs.pos||0);
                                log('Audio tracks restarted');
                            }catch(e){log('Audio track recovery: '+e);}
                        }
                    },400);
                };
                document.addEventListener('visibilitychange',function(){if(!document.hidden)window.rpgResumeAudio();});
                window.addEventListener('pageshow',window.rpgResumeAudio);
                document.addEventListener('touchstart', function(){
                    if (window.WebAudio && WebAudio._context && WebAudio._context.state !== 'running') window.rpgResumeAudio();
                    else unlockAudio();
                }, true);
                document.addEventListener('click', unlockAudio, true);
                var keyCodes = {backspace:[8,'Backspace','Backspace'],ok:[13,'Enter','Enter'],escape:[27,'Escape','Escape'],up:[38,'ArrowUp','ArrowUp'],down:[40,'ArrowDown','ArrowDown'],left:[37,'ArrowLeft','ArrowLeft'],right:[39,'ArrowRight','ArrowRight']};
                var extraKeys = {space:[32,' ','Space'],shift:[16,'Shift','ShiftLeft'],control:[17,'Control','ControlLeft'],alt:[18,'Alt','AltLeft'],tab:[9,'Tab','Tab'],pageup:[33,'PageUp','PageUp'],pagedown:[34,'PageDown','PageDown'],home:[36,'Home','Home'],end:[35,'End','End'],insert:[45,'Insert','Insert'],delete:[46,'Delete','Delete'],capslock:[20,'CapsLock','CapsLock'],numlock:[144,'NumLock','NumLock'],meta:[91,'Meta','MetaLeft'],numadd:[107,'+','NumpadAdd'],numsubtract:[109,'-','NumpadSubtract'],nummultiply:[106,'*','NumpadMultiply'],numdivide:[111,'/','NumpadDivide'],numenter:[13,'Enter','NumpadEnter']};
                Object.assign(keyCodes,extraKeys);
                'abcdefghijklmnopqrstuvwxyz0123456789'.split('').forEach(function(k){keyCodes[k]=[k.toUpperCase().charCodeAt(0),k,/[a-z]/.test(k)?'Key'+k.toUpperCase():'Digit'+k];});
                for(var i=1;i<=12;i++)keyCodes['f'+i]=[111+i,'F'+i,'F'+i];
                for(var i=0;i<=9;i++)keyCodes['num'+i]=[96+i,String(i),'Numpad'+i];
                var symbols = ['`','-','=','[',']',String.fromCharCode(92),';',String.fromCharCode(39),',','.','/'];
                var symbolCodes = [192,189,187,219,221,220,186,222,188,190,191];
                symbols.forEach(function(k,i){keyCodes[k]=[symbolCodes[i],k,''];});
                var keyTimers = {};
                function emitKey(type, spec) {
                    var event = new KeyboardEvent(type,{key:spec[1],code:spec[2],bubbles:true,cancelable:true,keyCode:spec[0],which:spec[0]});
                    ['keyCode','which'].forEach(function(prop){if(event[prop]!==spec[0])Object.defineProperty(event,prop,{get:function(){return spec[0];}});});
                    (document.activeElement || document.body || document).dispatchEvent(event);
                }
                var passcodeSession = null;
                var passcodeHookInstalled = false;
                // Hit Engine keeps the puzzle state private. Replay commands through its HUD.
                // BPuzzle_2 in episode 8.5 displays these digits from top to bottom.
                var passcodeRows = '08321';
                function activePasscodeSession() {
                    var session = passcodeSession;
                    var sm = window.SceneManager;
                    if (session && session.interpreter._waitMode === 'hitengine' &&
                        sm && sm._scene && sm._scene._hitHud === session.hud &&
                        !sm.isSceneChanging()) return session;
                    return null;
                }
                function queuePasscodeKey(key) {
                    var session = activePasscodeSession();
                    if (!session) return false;
                    var digit = /^(?:num)?([0-9])$/.exec(key);
                    if (digit) {
                        if (passcodeRows.indexOf(digit[1]) >= 0) session.keys.push(digit[1]);
                        return true;
                    }
                    if (key === 'escape' || key === 'backspace') key = 'left';
                    if (key === 'numenter') key = 'ok';
                    if (!['left','right','up','down','ok'].includes(key)) return false;
                    session.keys.push(key);
                    return true;
                }
                function applyPasscodeKey(hud, original, key) {
                    // The plugin polls Input synchronously. Restore the real input immediately
                    // so the same press cannot reach a message window or map command.
                    var repeated = Input.isRepeated, triggered = Input.isTriggered;
                    function press(button) {
                        Input.isRepeated = function(k){return k === button;};
                        Input.isTriggered = function(k){return k === button;};
                        original.call(hud);
                    }
                    try {
                        var row = passcodeRows.indexOf(key);
                        if (row < 0) { press(key); return; }
                        var sprite = hud._sprites[hud._selectedSlot];
                        if (!sprite || hud._maxValues !== passcodeRows.length) return;
                        var current = Math.round(sprite._currentVisualY / hud._currentSlotSize);
                        var steps = row - current;
                        for (var i = 0; i < Math.abs(steps); i++) press(steps < 0 ? 'up' : 'down');
                        press('right');
                    } finally {
                        Input.isRepeated = repeated;
                        Input.isTriggered = triggered;
                    }
                }
                function installPasscodeInput() {
                    if (passcodeHookInstalled || !window.Game_Interpreter || !window.Scene_Map ||
                        !Scene_Map.prototype.createHitHud) return;
                    var prototype = Game_Interpreter.prototype, command = prototype.pluginCommand;
                    var wrapped = function(name, args) {
                        var result = command.apply(this, arguments);
                        if (name !== 'Hit') return result;
                        passcodeSession = null;
                        var scene = SceneManager._scene, hud = scene && scene._hitHud;
                        if (!hud || !args || args[0] !== 'Password' || Number(args[1]) !== 2 ||
                            args.slice(2).filter(function(arg){return /^[0-9]+$/.test(arg);}).length !== 6 ||
                            this._waitMode !== 'hitengine') return result;
                        var update = hud.updatePuzzleInput;
                        if (typeof update !== 'function') return result;
                        passcodeSession = {hud:hud, interpreter:this, keys:[]};
                        if (!update._rpgPasscode) {
                            hud.updatePuzzleInput = function() {
                                var session = passcodeSession;
                                if (!session || session.hud !== this || !session.keys.length ||
                                    session.interpreter._waitMode !== 'hitengine' ||
                                    !this._bitmapReady || this._errorTimer > 0) {
                                    return update.apply(this, arguments);
                                }
                                var key = session.keys.shift();
                                applyPasscodeKey(this, update, key);
                                if (key === 'ok') passcodeSession = null;
                            };
                            hud.updatePuzzleInput._rpgPasscode = true;
                        }
                        log('Episode 8.5 passcode input active');
                        return result;
                    };
                    prototype.pluginCommand = wrapped;
                    passcodeHookInstalled = true;
                }
                document.addEventListener('keydown', function(e) {
                    if (e.ctrlKey || e.metaKey || e.altKey || e.isComposing ||
                        (e.target && e.target.closest && e.target.closest('input,textarea,[contenteditable=true]'))) return;
                    var key = {Backspace:'backspace',Escape:'escape',Enter:'ok',ArrowUp:'up',
                        ArrowDown:'down',ArrowLeft:'left',ArrowRight:'right'}[e.key] || e.key || '';
                    if (!/^[0-9]$/.test(key) && key === e.key) return;
                    if (queuePasscodeKey(key)) { e.preventDefault(); e.stopImmediatePropagation(); }
                }, true);
                function handleSpecialPress(key) {
                    if (window.WebAudio && WebAudio._context && WebAudio._context.state !== 'running') window.rpgResumeAudio();
                    var spec = keyCodes[key]; if (!spec || !window.Input) return true;
                    if (queuePasscodeKey(key)) return true;
                    var scene = window.SceneManager && SceneManager._scene;
                    var nameWindow = scene && scene.children && scene.children.find(function(w){
                        return window.Window_NEKeyboard && w instanceof Window_NEKeyboard && w.openness > 0 && !w._closing;
                    });
                    if (nameWindow) {
                        if (key === 'ok' || key === 'backspace' || key === 'escape') {
                            var nameSpec = spec;
                            var ev = new KeyboardEvent('keydown',{key:nameSpec[1],code:nameSpec[2],bubbles:true,cancelable:true});
                            ['which','keyCode'].forEach(function(p){Object.defineProperty(ev,p,{get:function(){return nameSpec[0];}});});
                            document.body.dispatchEvent(ev);
                            log('NE name keyboard '+key);
                        }
                        return true;
                    }
                    if (window.$gameTemp && $gameTemp._uiSequenceActive && $gameTemp._uiSeqBlockInput) { log('Game sequence input lock: '+key); return false; }
                    if(window.Scene_Picture_Gallery && scene instanceof Scene_Picture_Gallery && scene._w_list && scene.show){
                        var list=scene._w_list;
                        if(scene.show[0]){
                            if(key==='escape'||key==='ok'){scene.return_to_data_list();log('Gallery return to list');return true;}
                        }else if(list.active && !SceneManager.isSceneChanging()){
                            if(key==='escape'){list.processCancel();log('Gallery exit');return true;}
                            if(key==='ok'){list.processOk();log('Gallery confirm index='+list.index()+' unlocked='+list.isCurrentItemEnabled(list.index()));return true;}
                            var move={up:'cursorUp',down:'cursorDown',left:'cursorLeft',right:'cursorRight',pageup:'cursorPageup',pagedown:'cursorPagedown'}[key];
                            if(move && typeof list[move]==='function'){var before=list.index();list[move](true);if(before!==list.index())SoundManager.playCursor();log('Gallery selection '+list.index());return true;}
                        }
                    }
                    // Map Escape must reach CallMenu and HideDialogueBox through the engine.
                    var isMap = window.Scene_Map && scene instanceof Scene_Map;
                    var mapEscape = key === 'escape' && isMap;
                    // The original VN Back sprite has its own exit handler, not Escape.
                    if(isMap && key==='escape' && window.AutoButton && AutoButton._btnAuto2 && AutoButton._container && AutoButton._container.parent===scene && AutoButton._btnAuto2.isActive() && AutoButton._container.opacity>0){
                        AutoButton._btnAuto2.callClickHandler();
                        log('Original VN Back button');
                        return true;
                    }
                    if(isMap && sequenceMenu(key))return true;
                    var choice = scene && scene._messageWindow && scene._messageWindow._choiceWindow;
                    if (!choice && scene && scene._windowLayer && window.Window_ChoiceList) {
                        choice = scene._windowLayer.children.find(function(w){return w instanceof Window_ChoiceList && w.active;});
                    }
                    if(mapEscape && choice && choice.active && choice.visible && choice.isOpen() && choice.isCancelEnabled()){
                        choice.processCancel();
                        log('Original choice Back');
                        return true;
                    }
                    if(mapEscape && window.$gameSystem && window.$gameMessage && window.$gameMap){
                        var busy=$gameMessage.isBusy(), enabled=$gameSystem.isMenuEnabled();
                        log('Map Back enabled='+enabled+' busy='+busy+' event='+$gameMap.isEventRunning());
                        if(enabled && (busy || !$gameMap.isEventRunning()) && scene.isActive() && !SceneManager.isSceneChanging()){
                            if(busy && choice && choice.active && $gameTemp.setLastSelectedChoice) $gameTemp.setLastSelectedChoice(choice.index());
                            scene.callMenu();
                            log('Original game menu called');
                            return true;
                        }
                    }
                    if (isMap && !mapEscape && choice && choice.active && choice.isOpen() && choice.visible && choice.maxItems() > 0) {
                        var methods = {ok:'processOk',escape:'processCancel',up:'cursorUp',down:'cursorDown',left:'cursorLeft',right:'cursorRight'};
                        var method = methods[key];
                        if (method && typeof choice[method] === 'function') {
                            if (key === 'escape' && !choice.isCancelEnabled()) return false;
                            log('Active choice '+key+' index='+choice.index()+' count='+choice.maxItems());
                            choice[method](true);
                            return true;
                        }
                    }
                    // Number input windows use vertical directions to modify a digit, not move the cursor.
                    // Give the native RPG Maker window its input before generic selectable windows.
                    if(scene && window.Window_NumberInput && !SceneManager.isSceneChanging()){
                        var numberWindow = scene._messageWindow && scene._messageWindow._numberWindow;
                        if(!(numberWindow instanceof Window_NumberInput && numberWindow.active && numberWindow.visible && numberWindow.isOpen()) && scene._windowLayer){
                            numberWindow=scene._windowLayer.children.find(function(w){
                                return w instanceof Window_NumberInput && w.active && w.visible && w.isOpen();
                            });
                        }
                        if(numberWindow && numberWindow.active && numberWindow.visible && numberWindow.isOpen()){
                            if(key==='up'||key==='down'){
                                var digitDelta=key==='up'?1:-1;
                                if(typeof numberWindow.changeDigit==='function'){
                                    numberWindow.changeDigit(digitDelta > 0);
                                    log('Number digit '+key+' index='+numberWindow.index()+' value='+numberWindow._number);
                                }
                                return true;
                            }
                            if(key==='left'||key==='right'){
                                var digitMove=key==='left'?'cursorLeft':'cursorRight';
                                if(typeof numberWindow[digitMove]==='function'){
                                    numberWindow[digitMove](true);
                                    log('Number cursor '+key+' index='+numberWindow.index());
                                }
                                return true;
                            }
                            if(key==='ok'){
                                if(typeof numberWindow.processOk==='function')numberWindow.processOk();
                                log('Number submitted '+numberWindow._number);
                                return true;
                            }
                        }
                    }
                    // Route controller input through the active selectable window's own handlers.
                    if(scene && window.Window_Selectable && !SceneManager.isSceneChanging()){
                        var windows=[];
                        function collect(node){
                            if(!node || node.visible===false)return;
                            if(node instanceof Window_Selectable && node.active && node.visible && node.isOpen())windows.push(node);
                            if(node.children)node.children.forEach(collect);
                        }
                        collect(scene);
                        var w=windows[windows.length-1];
                        if(w && w!==choice){
                            var direction={up:'cursorUp',down:'cursorDown',left:'cursorLeft',right:'cursorRight'}[key];
                            if(direction && typeof w[direction]==='function' && (w.isCursorMovable() || key==='left' || key==='right')){
                                var previous=w.index();
                                w[direction](true);
                                if(previous!==w.index())SoundManager.playCursor();
                                log('Menu '+key+' '+w.constructor.name+' index='+w.index());
                                return true;
                            }
                            if(key==='ok' && w.isOkEnabled()){w.processOk();log('Menu OK '+w.constructor.name);return true;}
                            if(key==='escape' && w.isCancelEnabled()){w.processCancel();log('Menu Back '+w.constructor.name);return true;}
                            if((key==='pageup'||key==='pagedown') && w.isHandled(key)){w[key==='pageup'?'processPageup':'processPagedown']();return true;}
                        }
                    }
                    if(key==='ok' && choice) log('Choice state active='+choice.active+' open='+choice.isOpen()+' visible='+choice.visible+' index='+choice.index()+' count='+choice.maxItems());
                    var message = scene && scene._messageWindow;
                    var isBattle = window.Scene_Battle && scene instanceof Scene_Battle;
                    if ((isMap || isBattle) && key === 'ok' && message && message.isOpen() &&
                        !(message.isAnySubWindowActive && message.isAnySubWindowActive()) &&
                        (message.pause || message._textState)) {
                        if (window.$gameTemp && $gameTemp._uiSequenceActive && $gameTemp._uiSeqBlockInput) return;
                        if (!message.pause && message._textState) {
                            message._waitCount = 0;
                            message._showFast = true;
                            message.updateMessage();
                        }
                        if (message.pause) {
                            var originalTrigger = message.isTriggered;
                            try {
                                message.isTriggered = function(){return true;};
                                message.updateInput();
                            } finally {
                                message.isTriggered = originalTrigger;
                            }
                        }
                        log(isBattle ? 'Battle dialogue confirm' : 'Single dialogue confirm');
                        return true;
                    }
                    return false;
                };
                var heldKeys={}, pendingKeys={}, virtualTriggers={}, virtualAges={}, frameSerial=0;
                function mappedKey(key){return window.Input && Input.keyMapper[keyCodes[key][0]];}
                function releaseKey(key){
                    if(!heldKeys[key])return;
                    delete heldKeys[key];
                    emitKey('keyup',keyCodes[key]);
                    var mapped=mappedKey(key);
                    if(mapped && !Object.keys(heldKeys).some(function(k){return mappedKey(k)===mapped;})){
                        Input._currentState[mapped]=false;
                        delete virtualAges[mapped];
                    }
                }
                function beginKey(key,tap){
                    if(handleSpecialPress(key)===true)return;
                    if(!window.Input)return;
                    var spec=keyCodes[key], mapped=mappedKey(key);
                    heldKeys[key]={frame:frameSerial, release:tap};
                    emitKey('keydown',spec);
                    if(mapped){
                        Input._currentState[mapped]=true;
                        virtualTriggers[mapped]=frameSerial+1;
                        virtualAges[mapped]=0;
                    }
                    var scene=window.SceneManager && SceneManager._scene;
                    log('Engine input '+key+' scene='+(scene && scene.constructor.name));
                }
                window.rpgControl=function(key,phase){
                    if(!keyCodes[key])return;
                    if(phase==='up'){
                        if(pendingKeys[key])pendingKeys[key].tap=true;
                        if(heldKeys[key])heldKeys[key].release=true;
                        return;
                    }
                    if(heldKeys[key]){
                        heldKeys[key].release=true;
                        pendingKeys[key]={tap:phase==='tap'};
                        return;
                    }
                    beginKey(key,phase==='tap');
                };
                function clearVirtualKeys(){
                    Object.keys(heldKeys).forEach(releaseKey);
                    pendingKeys={};virtualTriggers={};virtualAges={};
                }
                document.addEventListener('visibilitychange',function(){if(document.hidden)clearVirtualKeys();});
                window.addEventListener('blur',clearVirtualKeys);
                window.rpgPress=function(key){window.rpgControl(key,'tap');};
                var keyboardPrevious = '';
                window.rpgKeyboardBegin = function(){ keyboardPrevious = ''; };
                window.rpgKeyboardSync = function(text){
                    var old = Array.from(keyboardPrevious), next = Array.from(text), prefix = 0;
                    while(prefix < old.length && prefix < next.length && old[prefix] === next[prefix]) prefix++;
                    if (activePasscodeSession()) {
                        var oldDigits = keyboardPrevious.replace(/[^08321]/g, '');
                        var digits = text.replace(/[^08321]/g, '');
                        var shared = 0;
                        while (shared < oldDigits.length && shared < digits.length && oldDigits[shared] === digits[shared]) shared++;
                        for (var j=oldDigits.length; j>shared; j--) queuePasscodeKey('backspace');
                        Array.from(digits.slice(shared)).forEach(queuePasscodeKey);
                        keyboardPrevious=text;
                        return;
                    }
                    var scene = window.SceneManager && SceneManager._scene, edit = scene && scene._editWindow;
                    var el = document.activeElement;
                    for(var i=old.length; i>prefix; i--){
                        if(edit && typeof edit.back === 'function') edit.back();
                        else if(el && (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA' || el.isContentEditable)) document.execCommand('delete',false,null);
                        else { var spec=[8,'Backspace','Backspace']; emitKey('keydown',spec); emitKey('keyup',spec); }
                    }
                    var added=next.slice(prefix);
                    if(edit && typeof edit.add === 'function') {
                        added.forEach(function(ch){edit.add(ch);});
                    } else if(el && (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA' || el.isContentEditable)) {
                        if(added.length) document.execCommand('insertText',false,added.join(''));
                    } else {
                        added.forEach(function(ch){var spec=[ch.toUpperCase().charCodeAt(0),ch,''];emitKey('keydown',spec);emitKey('keypress',spec);emitKey('keyup',spec);});
                    }
                    keyboardPrevious=text;
                };
                window.rpgType = function(text) {
                    if (activePasscodeSession()) {
                        Array.from(text.replace(/[^08321]/g, '')).forEach(queuePasscodeKey);
                        return;
                    }
                    var scene = window.SceneManager && SceneManager._scene;
                    var edit = scene && scene._editWindow;
                    if (edit && typeof edit.add === 'function') {
                        Array.from(text).forEach(function(ch){edit.add(ch);});
                        log('Name entry sent to game');
                        return;
                    }
                    var el = document.activeElement;
                    if (el && (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA' || el.isContentEditable)) {
                        document.execCommand('insertText',false,text);
                        return;
                    }
                    Array.from(text).forEach(function(ch,i){
                        setTimeout(function(){var spec=[ch.toUpperCase().charCodeAt(0),ch,''];emitKey('keydown',spec);emitKey('keypress',spec);emitKey('keyup',spec);},i*100);
                    });
                };
                function hasClickTrigger(e){
                    if(!e || !e.page() || e._erased)return false;
                    if(typeof e.isClickTriggered==='function' && e.isClickTriggered())return true;
                    return (e.page().list||[]).some(function(c){
                        return (c.code===108 || c.code===408) && String(c.parameters[0]).trim().toLowerCase()==='<click trigger>';
                    });
                }
                function activateClickTrigger(e){
                    if(!hasClickTrigger(e))return false;
                    if(e.isStarting && e.isStarting())return true;
                    if(typeof e.onMouseClickTrigger==='function' && typeof e.isClickTriggered==='function' && e.isClickTriggered()){
                        e.onMouseClickTrigger();
                    }else if(typeof e.start==='function'){
                        e.start();
                    }else{return false;}
                    log('Hotspot event '+e.eventId()+' starting='+e.isStarting());
                    return true;
                }
                var sequenceSelection={map:0,index:0};
                function sequenceMenu(key){
                    if(!window.$gameMap || !window.$gameMessage || !window.SceneManager)return false;
                    var scene=SceneManager._scene, id=$gameMap.mapId();
                    if([96,107,205].indexOf(id)<0 || !(scene instanceof Scene_Map) || !scene.isActive() || SceneManager.isSceneChanging() || $gameMessage.isBusy() || $gameMap.isEventRunning())return false;
                    var events=$gameMap.events().filter(function(e){return hasClickTrigger(e);});
                    var cards=events.filter(function(e){return e.y===2;}).sort(function(a,b){return a.x-b.x;});
                    if(sequenceSelection.map!==id)sequenceSelection={map:id,index:0};
                    if(key==='up'||key==='down'){
                        if(!cards.length)return false;
                        sequenceSelection.index=(sequenceSelection.index+(key==='down'?1:cards.length-1))%cards.length;
                        log('Sequence card '+(sequenceSelection.index+1)+'/'+cards.length);
                        if(window.SoundManager)SoundManager.playCursor();
                        return true;
                    }
                    var target=key==='escape'?events.find(function(e){return e.x===22&&e.y===0;}):key==='ok'?cards[sequenceSelection.index]:null;
                    if(target && activateClickTrigger(target)){log('Sequence menu event '+target.eventId());return true;}
                    return false;
                }
                function installMapClick(){
                    if(!window.Scene_Map || !Scene_Map.prototype.updateDestination || Scene_Map.prototype.updateDestination._rpgClick)return;
                    var original=Scene_Map.prototype.updateDestination;
                    var wrapped=function(){
                        if(window.TouchInput && TouchInput.isTriggered() && this.isActive() && !SceneManager.isSceneChanging() && window.$gameMap && window.$gameMessage && !$gameMessage.isBusy() && !$gameMap.isEventRunning() && !(window.$gameTemp && $gameTemp._uiSequenceActive && $gameTemp._uiSeqBlockInput)){
                            var x=$gameMap.canvasToMapX(TouchInput.x),y=$gameMap.canvasToMapY(TouchInput.y);
                            var event=$gameMap.eventsXy(x,y).find(function(e){return hasClickTrigger(e);});
                            if(event && activateClickTrigger(event)){log('Map click '+$gameMap.mapId()+' event='+event.eventId());return;}
                        }
                        return original.apply(this,arguments);
                    };
                    wrapped._rpgClick=true;
                    Scene_Map.prototype.updateDestination=wrapped;
                }
                // Translate a primary finger into the original desktop mouse lifecycle.
                // Queue transitions across engine frames so a quick tap cannot lose its down/up pair.
                var mouseQueue=[], finger=null, mouseHeld=false, lastMouse=null;
                function canvasPoint(t){
                    if(!window.Graphics || !Graphics._canvas)return null;
                    return {x:Graphics.pageToCanvasX(t.pageX),y:Graphics.pageToCanvasY(t.pageY),pageX:t.pageX,pageY:t.pageY};
                }
                function dispatchMouse(type,p,buttons){
                    var target=Graphics._canvas;
                    target.dispatchEvent(new MouseEvent(type,{bubbles:true,cancelable:true,view:window,button:0,buttons:buttons,clientX:p.pageX-window.scrollX,clientY:p.pageY-window.scrollY,detail:type==='click'?1:0}));
                }
                function traceClick(stage,p){
                    try {
                        var map=window.$gameMap, scene=window.SceneManager && SceneManager._scene;
                        var ip=map && map._interpreter;
                        var cmd=ip && ip._list && ip._list[ip._index];
                        log('Click trace '+stage+' map='+(map&&map.mapId())+' event='+(ip&&ip._eventId)+' index='+(ip&&ip._index)+' cmd='+(cmd&&cmd.code)+' lock='+(window.$gameTemp&&$gameTemp._uiSeqBlockInput)+' pressed='+TouchInput.isPressed()+' trigger='+TouchInput.isTriggered()+' release='+TouchInput.isReleased()+' xy='+TouchInput.x+','+TouchInput.y);
                        if(stage==='after down' && map && window.$dataMap && window.Scene_Map && scene instanceof Scene_Map){
                            var x=map.canvasToMapX(p.x),y=map.canvasToMapY(p.y);
                            log('Map tile '+x+','+y+' events='+map.eventsXy(x,y).map(function(e){return e.eventId()+':'+hasClickTrigger(e);}).join(','));
                            var pics=scene&&scene._spriteset&&scene._spriteset._pictureContainer;
                            if(pics)log('Pictures '+pics.children.filter(function(sp){return sp.visible&&sp.opacity>0&&sp.picture&&sp.picture();}).map(function(sp){var b=sp.getBounds();return sp._pictureId+':'+sp.picture().name()+'@'+Math.round(b.x)+','+Math.round(b.y)+','+Math.round(b.width)+','+Math.round(b.height);}).slice(0,20).join(' '));
                            if(cmd)log('Event command '+JSON.stringify(cmd.parameters).slice(0,240));
                        }
                    }catch(e){log('Click trace error '+e.message);}
                }
                function installDesktopTouch(){
                    if(!window.TouchInput || !window.Graphics || !Graphics._canvas || TouchInput._rpgDesktopTouch)return;
                    TouchInput._rpgDesktopTouch=true;
                    var original=TouchInput.update;
                    TouchInput.update=function(){
                        if(mouseQueue.length){
                            var item=mouseQueue.shift(),p=item.point;
                            if(item.type==='hover'){
                                dispatchMouse('mousemove',p,0);
                            }else if(item.type==='down'){
                                dispatchMouse('mousedown',p,1);
                                mouseHeld=true;
                                log('Mouse down '+p.x+','+p.y);
                            }else if(item.type==='move'){
                                dispatchMouse('mousemove',p,1);
                            }else{
                                dispatchMouse('mouseup',p,0);
                                if(item.type==='up')dispatchMouse('click',p,0);
                                mouseHeld=false;
                                log('Mouse release '+p.x+','+p.y);
                            }
                            lastMouse=p;
                        }
                        var result=original.apply(this,arguments);
                        if(item && item.type!=='move' && item.type!=='hover')traceClick('after '+item.type,item.point);
                        if(item && item.type==='down' && window.$gameMap && window.$dataMap && window.SceneManager && window.Scene_Map && SceneManager._scene instanceof Scene_Map && SceneManager._scene.isActive() && !SceneManager.isSceneChanging() && !$gameMap.isEventRunning() && window.$gameMessage && !$gameMessage.isBusy() && !(window.$gameTemp && $gameTemp._uiSequenceActive && $gameTemp._uiSeqBlockInput)){
                            var tx=$gameMap.canvasToMapX(TouchInput.x),ty=$gameMap.canvasToMapY(TouchInput.y);
                            var hit=$gameMap.eventsXy(tx,ty).find(function(e){return hasClickTrigger(e);});
                            if(hit && activateClickTrigger(hit)){
                                log('Direct original map click '+$gameMap.mapId()+' event='+hit.eventId()+' starting='+hit.isStarting());
                                TouchInput._triggered=false;
                            }
                        }
                        return result;
                    };
                    function capture(e){
                        var handled=false;
                        if(e.type==='touchstart' && finger===null){
                            var t=e.changedTouches[0],p=canvasPoint(t);
                            if(!p || !Graphics.isInsideCanvas(p.x,p.y))return;
                            if(e.target && e.target.closest && e.target.closest('input,textarea,button,select,[contenteditable=true]'))return;
                            finger=t.identifier;
                            // Give picture choices two updates to select the hovered item before pressing.
                            mouseQueue.push({type:'hover',point:p},{type:'hover',point:p},{type:'down',point:p});
                            handled=true;
                        }else if(finger!==null){
                            for(var i=0;i<e.changedTouches.length;i++){
                                var t=e.changedTouches[i];if(t.identifier!==finger)continue;
                                var p=canvasPoint(t);if(!p)continue;
                                var type=e.type==='touchmove'?'move':e.type==='touchcancel'?'cancel':'up';
                                if(type==='move' && mouseQueue.length && mouseQueue[mouseQueue.length-1].type==='move')mouseQueue.pop();
                                mouseQueue.push({type:type,point:p});
                                if(type!=='move')finger=null;
                                handled=true;break;
                            }
                        }
                        if(handled){e.preventDefault();e.stopImmediatePropagation();}
                    }
                    ['touchstart','touchmove','touchend','touchcancel'].forEach(function(type){window.addEventListener(type,capture,{capture:true,passive:false});});
                    function reset(){
                        mouseQueue=[];finger=null;
                        if(mouseHeld && lastMouse)dispatchMouse('mouseup',lastMouse,0);
                        mouseHeld=false;
                    }
                    window.addEventListener('blur',reset);
                    document.addEventListener('visibilitychange',function(){if(document.hidden)reset();});
                    log('Touch bridge and active-page hotspots installed');
                }
                // Read the engine's state without calling isReady(), which can initialize maps.
                var lastReadiness = '', lastWait = 0;
                setInterval(function() {
                    var sm = window.SceneManager, scene = sm && sm._scene;
                    if (!scene || document.hidden) return;
                    var state = {
                        scene: scene.constructor.name,
                        started: !!sm._sceneStarted,
                        active: !!(scene.isActive && scene.isActive()),
                        stopped: !!sm._stopped
                    };
                    if (!state.started) {
                        if (scene._mapLoaded !== undefined) {
                            state.mapLoaded = scene._mapLoaded;
                            state.mapData = !!window.$dataMap;
                            state.pendingMap = window.$gamePlayer && $gamePlayer._newMapId;
                        }
                        var cache = window.ImageManager && ImageManager._imageCache;
                        var items = cache && cache._items;
                        if (items) {
                            var pending = Object.keys(items).filter(function(key) {
                                var bitmap = items[key].bitmap;
                                return bitmap && bitmap.isReady && !bitmap.isReady() &&
                                    !(bitmap.isRequestOnly && bitmap.isRequestOnly());
                            });
                            state.pendingImages = pending.length;
                            state.images = pending.slice(0, 12).map(function(key) {
                                var bitmap = items[key].bitmap;
                                return [bitmap.url || bitmap._url || key, bitmap._loadingState];
                            });
                        }
                        state.engineError = window.DataManager && DataManager._errorUrl || undefined;
                    }
                    var signature = JSON.stringify(state), now = Date.now();
                    if (signature !== lastReadiness || (!state.started && now - lastWait >= 5000)) {
                        lastReadiness = signature;
                        lastWait = now;
                        state.frame = window.Graphics && Graphics.frameCount;
                        log('Scene readiness ' + JSON.stringify(state));
                    }
                }, 1000);
                function installInput() {
                    installPasscodeInput();
                    installDesktopTouch();
                    installMapClick();
                    if(!window.Input || !Input.update || Input.update._rpgFrameInput)return;
                    var original=Input.update;
                    var wrapped=function(){
                        frameSerial++;
                        Object.keys(heldKeys).forEach(function(key){
                            var entry=heldKeys[key];
                            if(entry.release && frameSerial-entry.frame>=3)releaseKey(key);
                        });
                        Object.keys(pendingKeys).forEach(function(key){
                            if(!heldKeys[key]){
                                var entry=pendingKeys[key];delete pendingKeys[key];
                                beginKey(key,entry.tap);
                                var mapped=mappedKey(key);if(mapped && heldKeys[key])virtualTriggers[mapped]=frameSerial;
                            }
                        });
                        Object.keys(heldKeys).forEach(function(key){
                            var mapped=mappedKey(key);
                            if(mapped)Input._currentState[mapped]=true;
                        });
                        var result=original.apply(this,arguments);
                        Object.keys(virtualAges).forEach(function(key){virtualAges[key]++;});
                        return result;
                    };
                    wrapped._rpgFrameInput=true;
                    Input.update=wrapped;
                    // Preserve plugin-defined input locks and aliases; supplement simultaneous virtual keys.
                    ['isTriggered','isRepeated','isLongPressed'].forEach(function(method){
                        var base=Input[method];
                        if(typeof base!=='function')return;
                        Input[method]=function(key){
                            if(base.apply(this,arguments))return true;
                            if(window.$gameTemp && $gameTemp._uiSequenceActive && $gameTemp._uiSeqBlockInput)return false;
                            var mapped=(this._isEscapeCompatible && this._isEscapeCompatible(key))?'escape':key;
                            var age=virtualAges[mapped];
                            if(age===undefined || !this._currentState[mapped])return false;
                            var trigger=virtualTriggers[mapped]===frameSerial;
                            if(method==='isTriggered')return trigger;
                            if(method==='isLongPressed')return age>=this.keyRepeatWait;
                            return trigger || (age>=this.keyRepeatWait && age%this.keyRepeatInterval===0);
                        };
                    });
                }
                function fixMobileHover() {
                    if (!window.Imported || !Imported.SDJB_MouseHover || !window.Window_Selectable) return;
                    var proto = Window_Selectable.prototype;
                    if (typeof proto.MoveMouseCursor !== 'function' || proto.MoveMouseCursor._iosFixed) return;
                    var fixed = function() {
                        if (!this.isOpenAndActive() || !this.MouseInsideWindow()) return;
                        if (TouchInput.isTriggered()) {
                            var x = this.canvasToLocalX(TouchInput.x);
                            var y = this.canvasToLocalY(TouchInput.y);
                            var hit = this.hitTest(x,y);
                            if (hit >= 0) {
                                this.select(hit);
                                if (this.isTouchOkEnabled()) {
                                    log('Touch confirm index='+hit);
                                    this.processOk();
                                }
                            }
                        } else if (TouchInput.isMoved()) {
                            this.onTouch(false);
                        }
                    };
                    fixed._iosFixed = true;
                    proto.MoveMouseCursor = fixed;
                    log('Mobile mouse-hover compatibility fix active');
                }
                window.addEventListener('load', fixMobileHover, true);
                setInterval(fixMobileHover, 250);
                window.addEventListener('load', installInput, true);
                setInterval(installInput, 250);
                document.addEventListener('DOMContentLoaded', viewport);
                window.addEventListener('resize', install);
                window.addEventListener('orientationchange', function() { setTimeout(install, 300); });
                setInterval(install, 500);
                window.addEventListener('error', function(e) {
                    console.warn('RPG Player:', e.message || (e.target && e.target.src));
                }, true);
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
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.openDiagnostics), name: Notification.Name("RPGCollectDiagnostics"), object: nil)
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.copyDiagnostics), name: Notification.Name("RPGCopyDiagnostics"), object: nil)

        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.gameInput(_:)), name: Notification.Name("RPGGameInput"), object: nil)
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.keyboardBegin), name: Notification.Name("RPGKeyboardBegin"), object: nil)
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.keyboardSync(_:)), name: Notification.Name("RPGKeyboardSync"), object: nil)
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.keyboardText(_:)), name: Notification.Name("RPGKeyboardText"), object: nil)
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.resumeGameAudio), name: UIApplication.didBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.recoverLocalServer), name: UIApplication.didBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.forceRestoreAudio), name: Notification.Name("RPGRestoreAudio"), object: nil)
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.audioInterrupted(_:)), name: AVAudioSession.interruptionNotification, object: nil)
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
            .standardizedFileURL.resolvingSymlinksInPath()

        server.listenAddressIPv4 = "127.0.0.1"

        server.notFoundHandler = { request in
            if request.path == "/__rpg_player_health" {
                return .raw(200, "OK", ["Content-Length": "2", "Cache-Control": "no-store"], { writer in
                    try writer.write(Data("OK".utf8))
                })
            }
            let rawPath = String(
                request.path.split(separator: "?",
                maxSplits: 1).first ?? "/"
            )

            let decodedPath = rawPath.removingPercentEncoding
                ?? rawPath

            let relativePath = decodedPath == "/"
                ? gameURL.lastPathComponent
                : String(decodedPath.drop(
                    while: { $0 == "/" }
                ))

            guard let fileURL = GameAssetResolver.file(in: gameFolder, at: relativePath) else {
                return .notFound
            }

            let mimeTypes: [String: String] = [
                "html": "text/html; charset=utf-8",
                "htm": "text/html; charset=utf-8",
                "js": "application/javascript",
                "json": "application/json",
                "css": "text/css",
                "png": "image/png",
                "jpg": "image/jpeg",
                "jpeg": "image/jpeg",
                "webp": "image/webp",
                "gif": "image/gif",
                "svg": "image/svg+xml",
                "rpgmvp": "application/octet-stream",
                "rpgmvo": "application/octet-stream",
                "rpgmvm": "application/octet-stream",
                "ogg": "audio/ogg",
                "m4a": "audio/mp4",
                "mp3": "audio/mpeg",
                "wav": "audio/wav",
                "mp4": "video/mp4",
                "webm": "video/webm",
                "ttf": "font/ttf",
                "otf": "font/otf",
                "woff": "font/woff",
                "woff2": "font/woff2",
                "txt": "text/plain"
            ]

            let mime = mimeTypes[
                fileURL.pathExtension.lowercased()
            ] ?? "application/octet-stream"

            guard let data = try? Data(
                contentsOf: fileURL,
                options: .mappedIfSafe
            ) else {
                return .notFound
            }

            var headers = [
                "Content-Type": mime,
                "Content-Length": String(data.count),
                "Accept-Ranges": "bytes",
                "Cache-Control": "no-cache"
            ]
            if let range = request.headers.first(where: { $0.key.lowercased() == "range" })?.value,
               range.hasPrefix("bytes=") {
                let parts = range.dropFirst(6).split(separator: "-", omittingEmptySubsequences: false)
                var lower: Int?
                var upper: Int?
                if parts.count == 2 && data.count > 0 {
                    if parts[0].isEmpty, let suffix = Int(parts[1]), suffix > 0 {
                        lower = max(0, data.count - suffix)
                        upper = data.count - 1
                    } else if let start = Int(parts[0]), start >= 0, start < data.count {
                        lower = start
                        upper = parts[1].isEmpty ? data.count - 1 : Int(parts[1]).map { min($0, data.count - 1) }
                    }
                }
                guard let start = lower, let end = upper, end >= start else {
                    return .raw(416, "Range Not Satisfiable", ["Content-Range": "bytes */\(data.count)"], nil)
                }
                let chunk = data.subdata(in: start..<(end + 1))
                headers["Content-Range"] = "bytes \(start)-\(end)/\(data.count)"
                headers["Content-Length"] = String(chunk.count)
                return .raw(206, "Partial Content", headers, { writer in
                    if request.method != "HEAD" { try writer.write(chunk) }
                })
            }
            return .raw(200, "OK", headers, { writer in
                if request.method != "HEAD" { try writer.write(data) }
            })
        }

        do {
            try server.start(
                8080,
                forceIPv4: true,
                priority: .userInitiated
            )

            let url = URL(
                string: "http://127.0.0.1:8080/"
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

        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "serverRecovery")
        NotificationCenter.default.removeObserver(coordinator)
        coordinator.disposeServer()
    }

    final class Coordinator: NSObject,
                             WKNavigationDelegate,
                             WKScriptMessageHandler {

        let server = HttpServer()
        weak var webView: WKWebView?
        private var recoveringServer = false
        private var disposed = false

        func disposeServer() {
            disposed = true
            server.stop()
        }

        @objc func recoverLocalServer() {
            guard !disposed, !recoveringServer else { return }
            recoveringServer = true
            let url = URL(string: "http://127.0.0.1:8080/__rpg_player_health")!
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 2)
            request.setValue("close", forHTTPHeaderField: "Connection")
            URLSession.shared.dataTask(with: request) { [weak self] data, response, _ in
                let healthy = (response as? HTTPURLResponse)?.statusCode == 200 && data == Data("OK".utf8)
                DispatchQueue.main.async {
                    guard let self = self, !self.disposed else { return }
                    defer { self.recoveringServer = false }
                    if !healthy {
                        self.server.stop()
                        do {
                            try self.server.start(8080, forceIPv4: true, priority: .userInitiated)
                        } catch {
                            print("Local server recovery failed:", error)
                            return
                        }
                    }
                    self.webView?.evaluateJavaScript("window.rpgRecoverResources && window.rpgRecoverResources()", completionHandler: nil)
                }
            }.resume()
        }

        @objc func forceRestoreAudio() {
            resumeGameAudio()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                self?.webView?.evaluateJavaScript("window.rpgResumeAudio && window.rpgResumeAudio(true)", completionHandler: nil)
            }
        }

        @objc func resumeGameAudio() {
            do {
                try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
                try AVAudioSession.sharedInstance().setActive(true)
            } catch {
                print("Audio session resume failed:", error)
            }
            webView?.evaluateJavaScript("window.rpgResumeAudio && window.rpgResumeAudio()", completionHandler: nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.webView?.evaluateJavaScript("window.rpgResumeAudio && window.rpgResumeAudio()", completionHandler: nil)
            }
        }

        @objc func audioInterrupted(_ notification: Notification) {
            guard let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .ended else { return }
            DispatchQueue.main.async { [weak self] in self?.resumeGameAudio() }
        }

        @objc func gameInput(_ notification: Notification) {
            guard let raw = notification.object as? String else { return }
            let parts = raw.split(separator: ":", maxSplits: 1).map(String.init)
            let phase = parts.count == 2 ? parts[0] : "tap"
            let key = parts.last ?? ""
            guard ["tap","up","down"].contains(phase),
                  let data = try? JSONEncoder().encode([key,phase]),
                  let literal = String(data:data,encoding:.utf8) else { return }
            webView?.evaluateJavaScript("window.rpgControl && window.rpgControl.apply(null," + literal + ")", completionHandler:nil)
        }

        @objc func keyboardBegin() {
            webView?.evaluateJavaScript("window.rpgKeyboardBegin && window.rpgKeyboardBegin()", completionHandler: nil)
        }

        @objc func keyboardSync(_ notification: Notification) {
            guard let value = notification.object as? String,
                  let data = try? JSONEncoder().encode(value),
                  let literal = String(data: data, encoding: .utf8) else { return }
            webView?.evaluateJavaScript("window.rpgKeyboardSync && window.rpgKeyboardSync(" + literal + ")", completionHandler: nil)
        }

        @objc func keyboardText(_ notification: Notification) {
            guard let text = notification.object as? String,
                  let data = try? JSONEncoder().encode(text),
                  let literal = String(data: data, encoding: .utf8) else { return }
            webView?.evaluateJavaScript("window.rpgType && window.rpgType(" + literal + ")", completionHandler: nil)
        }

        private func diagnosticMessage(_ result: Any?, _ error: Error?) -> String {
            let logs = (result as? String) ?? error?.localizedDescription ?? "No logs available"
            return "Build \(GameWebView.buildNumber)\n" + logs
        }

        @objc func copyDiagnostics() {
            webView?.evaluateJavaScript("(window.rpgDiagnosticLogs || []).join(String.fromCharCode(10))") { result, error in
                UIPasteboard.general.string = self.diagnosticMessage(result, error)
            }
        }

        @objc func openDiagnostics() {
            webView?.evaluateJavaScript("(window.rpgDiagnosticLogs || []).join(String.fromCharCode(10))") { result, error in
                let message = self.diagnosticMessage(result, error)
                let alert = UIAlertController(title: "Runtime diagnostics", message: message, preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "Copy", style: .default) { _ in UIPasteboard.general.string = message })
                alert.addAction(UIAlertAction(title: "Close", style: .cancel))
                var controller = self.webView?.window?.rootViewController
                while let presented = controller?.presentedViewController { controller = presented }
                controller?.present(alert, animated: true)
            }
        }

        private var errorDisplayed = false

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            if message.name == "serverRecovery" {
                recoverLocalServer()
                return
            }
            if message.name == "launchReady" {
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: Notification.Name("RPGLaunchReady"), object: nil)
                }
                return
            }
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
