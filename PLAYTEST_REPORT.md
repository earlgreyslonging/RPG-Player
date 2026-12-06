# RPG Player playtest report

## 2026-12-06 — Build 48

Tested The Forest Legends v14.9 from a local extraction using Edge on Windows. The patched runs injected the JavaScript from `GameWebView.swift` at document start, with native bridge calls stubbed and separate browser storage. The baseline used the original game in Edge. Native iOS behavior requires device testing.

- Build 47 baseline: [b43ee504](https://github.com/earlgreyslonging/RPG-Player/commit/b43ee504110453ccecb584ea1125f93e7844b339). Git history confirms this change removed the mutually rewrapping lifecycle patches and installed a passive monitor.
- Build 48 input fix: [78dc1973](https://github.com/earlgreyslonging/RPG-Player/commit/78dc1973f780e083349443ab81cad6aa2cdba0ba). [Actions run 96](https://github.com/earlgreyslonging/RPG-Player/actions/runs/47649773868) produced an unsigned test IPA. GitHub forced the Node 20 actions onto Node 24 and both steps succeeded.

| Check | Observed result |
| --- | --- |
| Logo, title, Start | Original and patched runs completed the logo and reached the title. Start transferred to Map149 and rendered Story and Dating choices. |
| Story route | Build 48 touch selected Story, reached the episode picker (Map014), and transferred to the opening scene (Map004). Original advanced through the opening dialogue. A patched run lost the browser automation response during the intro. |
| Dating route | Build 48 touch selected Dating, transferred to Map148, displayed the name choice and progressed through it. |
| Load File, Story slots and Back | Build 47 touch on Load File selected Start instead. Build 48 opened the correct picker, rendered the Story save slots and returned to the title using the app Back bridge. Screenshots confirmed the menus rendered. |
| Save persistence | An isolated save written through the engine API survived page reload and loaded with its test marker. This covered browser storage and did not exercise the save menu or a device save. |
| Visible browser | Edge launched but navigation to the local game timed out. Successful tests above ran headlessly. |

### Defects and causes

- **Wrong picture choice on touch — fixed in Build 48.** The bridge dispatched mouse movement and press in the same engine update. The game selects hovered picture choices on its update loop, so the press could act on the previously selected choice. Build 48 gives hover two updates before pressing. The Load File, Story and Dating touch checks passed with this change.
- **Reported missing ending picture — filename mismatch confirmed.** A common event requests `ending1` and the local file is `Ending1.rpgmvp`. Whether this explains the iOS 404 remains to be verified on a device or a case-sensitive fixture.
- **Story intro automation timeout — open.** The patched browser stopped answering during the opening scene near a background-audio fade. The original browser advanced. The root cause remains unconfirmed.
- **Blank Load Data and black screen after Start on iOS — open.** Build 48 rendered both flows in Edge. Map001 event 3 at index 52 (command 230) was observed while the Story load scene was active in both the original and patched browser and resumed on exit.

### Remaining coverage

Exercise save-menu writes and existing-save loading, character movement and directional controls, battles and victory dialogue, in-game picture hotspots, extended media playback, and native touch and background recovery. Native checks also cover the reported HTTP 0 after backgrounding and media AbortError. No game assets, screenshots of the game, or save files are included in this report commit.
