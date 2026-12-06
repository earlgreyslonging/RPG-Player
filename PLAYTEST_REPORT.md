# RPG Player playtest report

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
