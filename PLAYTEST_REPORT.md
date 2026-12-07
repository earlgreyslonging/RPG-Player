# RPG Player playtest report

## 2026-12-06 — Build 51

Episode 8.5 uses Hit Engine's six-slot password HUD inside `Scene_Map`. Build 50's number-window handling did not apply to that HUD. Its image atlas also stores the visible digits in a custom order.

Build 51 routes directional, numeric, Back, and OK input to the original Hit Engine HUD. A typed digit selects its matching visible row and advances the cursor. Back and Backspace move to the previous slot. The HUD retains control over validation, audio feedback, and release of the event wait. The bridge applies only to the six-slot password using the episode's digit atlas.

The headless Chromium test used the original plugin and encrypted atlas with synthetic codes. It passed controller direction, Back, physical digit entry, the iPhone keyboard text-sync bridge, correct and incorrect submission, and keyboard typing outside the puzzle. Native iPhone verification is pending. No game assets, save data, or puzzle solution are included.

## 2026-12-06 — Build 49

Build 48 failed the user's native iPhone test. The blank Load Data screen and inactive map transitions persisted. Windows gameplay remains the reference for game progression, while RPG Player must preserve its iPhone controls, offline import and play, and existing saves.

- Build 49 source: [21c1f27](https://github.com/earlgreyslonging/RPG-Player/commit/21c1f27a095683943517c2b63b85317924e044c1). The [iPhone build workflow](https://github.com/earlgreyslonging/RPG-Player/actions/runs/47654607605) passed and produced the [unsigned Build 49 IPA](https://github.com/earlgreyslonging/RPG-Player/actions/runs/47654607605/artifacts/15989453386).
- The native HTTP server tries an exact in-root file first, then walks path components using unique case-insensitive matches. The fallback rejects ambiguous names, traversal, and symlinks that escape the game folder. It serves the original encrypted bytes and applies to `.rpgmvp` as well as other assets.
- Bundle metadata now takes its build number from `CURRENT_PROJECT_VERSION=49`. The library footer and exported diagnostics read `CFBundleVersion`. Historical hard-coded diagnostic build labels were removed.
- Readiness logging reports the scene, started/active flags, engine frame, pending map data, and pending bitmap paths and states. It samples state without calling `isReady()`, changing scene flags, or advancing events. No save files, storage keys, bundle ID, or loopback port were changed.

| Check | Result |
| --- | --- |
| Encrypted filename on a case-sensitive lookup | `img/pictures/ending1.rpgmvp` returned 404. The tree contains `Ending1.rpgmvp`. Enabling case fallback returned 200 with identical encrypted bytes. |
| Scene_Load with controlled missing bitmap | In Chromium, reserving the real ending image while creating the normal Load scene reproduced `started=false`, `active=false`. The cache showed one pending bitmap, `img/pictures/ending1.png` in `decrypting`, while the network recorded the encrypted-file 404. With fallback enabled, the same scene became active and Back returned to the title. |
| Scene_Map with controlled missing bitmap | Reserving the same image during the Map149 transfer gave `mapData=true`, `mapLoaded=true`, one pending image in `decrypting`, and both lifecycle flags false. With fallback enabled, touch opened Story on Map014, and confirming the episode reached live dialogue on Map004. |
| iPhone-profile Chromium | The legacy inline-video shim could leave the logo video paused despite a ready media element. With a harness-only override to simulate modern inline playback, headful Chromium reached the title. Taps reached the compatibility bridge but did not activate Start in this profile, while the desktop-profile touch fixture passed. The profile difference remains open. The inline override is absent from the iPhone app. |
| iPhone-profile Playwright WebKit | Installed and attempted the original game and the Build 49 patch. Both Windows WebKit runs stopped during boot when the game reported that Web Audio was unavailable. This prevented a WebKit gameplay comparison and does not establish iPhone WKWebView behavior. |
| Media AbortError | Chromium reproduced the warning by interrupting a pending media play request with a pause. The actual game also logged this warning in an active title scene and after the Load scene had started. The warning alone did not explain the readiness stall. Build 49 adds scene and video context to future native traces. |
| Save preservation regression | In an isolated Chromium profile running the Build 49 injected script, the Save menu wrote slot 1. After a full page reload, Load File restored the test marker through the game's Load command. No phone saves were used. |
| Swift resolver tests | The macOS workflow passed the synthetic encrypted-file, case mismatch, missing-file, traversal, and escaping-symlink checks. |

### Native verification still needed

The case-sensitive fixture establishes the mechanism that can leave both scenes inactive. It does not establish that the ending image is the only pending asset in the affected iPhone session. The fixture deliberately reserved the known image to isolate the failure. In Build 49, reproduce Load File or Start on the installed app and capture the in-app DEBUG trace if either remains blank. A false `mapData` points to the map JSON or local-server path. A pending bitmap list with map data already loaded points to image retrieval or decoding. Real-device background recovery, media playback, and the user's existing saves remain native checks. No proprietary game files, screenshots, or save data are included in these commits.

## 2026-12-06 — Build 48

Tested The Forest Legends v14.9 from a local extraction using Edge on Windows. The patched runs injected the JavaScript from `GameWebView.swift` at document start, with native bridge calls stubbed and separate browser storage. The baseline used the original game in Edge. Native iOS behavior requires device testing.

- Build 47 baseline: [b43ee504](https://github.com/earlgreyslonging/RPG-Player/commit/b43ee504110453ccecb584ea1125f93e7844b339). Git history confirms this change removed the mutually rewrapping lifecycle patches and installed a passive monitor.
- Build 48 input fix: [78dc1973](https://github.com/earlgreyslonging/RPG-Player/commit/78dc1973f780e083349443ab81cad6aa2cdba0ba). [Actions run 96](https://github.com/earlgreyslonging/RPG-Player/actions/runs/47649773868) produced an unsigned test IPA. GitHub forced the Node 20 actions onto Node 24 and both steps succeeded.

| Check | Observed result |
| --- | --- |
| Logo, title, Start | Original and patched runs completed the logo and reached the title. Start transferred to Map149 and rendered Story and Dating choices. |
| Story route | Build 48 touch selected Story, reached the episode picker (Map014), and transferred to the opening scene (Map004). Original advanced through the opening dialogue. A patched run lost the browser automation response during the intro, but a repeat with the full patch completed multiple opening lines and reached the first choice. |
| Dating route | Build 48 touch selected Dating, transferred to Map148, displayed the name choice and progressed through it. |
| Load File, Story slots and Back | Build 47 touch on Load File selected Start instead. Build 48 opened the correct picker, rendered the Story save slots and returned to the title using the app Back bridge. Screenshots confirmed the menus rendered. |
| Save persistence | An isolated save written through the engine API survived page reload and loaded with its test marker. This covered browser storage and did not exercise the save menu or a device save. |
| Save and Load menus | An isolated browser test opened the original Save scene through the engine, selected slot 1 and the Save command, and reloaded the page. The title's Load File route and Load command restored the test marker. |
| Battle setup | A direct engine fixture opened Scene_Battle with one party member and one opponent. Normal combat and victory dialogue remain unverified. |
| Directional movement | The forced map-transfer fixture did not move the player. Diagnostics showed an active event and busy message state despite a passable tile, so this did not establish a gameplay movement regression. |
| Browser suspension | DevTools freeze/thaw did not restore gameplay. The unpatched control also remained hidden with a stationary frame counter after thaw. Native iPhone foreground recovery remains unverified. |
| Visible browser | Edge opened visibly. Both loopback and a local-file launch failed to load the game in the visible renderer. Successful gameplay tests ran headlessly. |

### Defects and causes

- **Wrong picture choice on touch — fixed in Build 48.** The bridge dispatched mouse movement and press in the same engine update. The game selects hovered picture choices on its update loop, so the press could act on the previously selected choice. Build 48 gives hover two updates before pressing. The Load File, Story and Dating touch checks passed with this change.
- **Reported missing ending picture — filename mismatch confirmed.** A common event requests `ending1` and the local file is `Ending1.rpgmvp`. Whether this explains the iOS 404 remains to be verified on a device or a case-sensitive fixture.
- **Story intro automation timeout — intermittent.** The patched browser initially stopped answering near a background-audio fade. Repeat tests advanced beyond that point both with the full Build 48 code and with its HTML media-element audio adapter disabled in the harness. The result does not isolate the adapter as the cause. No app audio change was made.
- **Blank Load Data and black screen after Start on iOS — open.** Build 48 rendered both flows in Edge. Map001 event 3 at index 52 (command 230) was observed while the Story load scene was active in both the original and patched browser and resumed on exit.

### Remaining coverage

Exercise naturally reached character movement, combat and victory dialogue, in-game picture hotspots, both save-slot groups with representative saves, and extended media playback. To verify the reported HTTP 0, blank screen and media AbortError, the remaining native checks need the app running on an accessible iPhone with a diagnostic trace or an equivalent WKWebView test environment. The Windows browser harness stubs the app's Swift bridge and cannot exercise Swifter's native suspend/resume path. No game assets, screenshots of the game, or save files are included in this report commit.
