# Every player, every device (PT13-6)

What was checked on the development PC (Windows 10, GeForce GT 730M, 1920x1080 screen) so Windows and
Mac players can play together, how, and the result. Then a short checklist for what only a real Mac
can show. The friends' handout (install, Tailscale, controls) is `godot/PLAYTEST.md`.

Checked 2026-12-09 on build 0.1.0 (`node autobuild/build.mjs`: `build/CashGrab.exe` 124.1 MB,
`build/CashGrab-mac.zip` 74.1 MB).

## Checked on this PC

### (a) Keys follow position, not letters
- **What:** every gameplay key (move, jump, crouch, seize/free, throw, big map) is stored and read as a
  *physical* key: the key's place on the keyboard. On AZERTY you move with `Z Q S D` (the keys where
  WASD is) and throw with `A`; on QWERTZ the same keys as QWERTY. Settings → Keys shows the letter
  printed on the player's own keyboard (`DisplayServer.keyboard_get_label_from_physical`) and rebinding
  stores the position. F-keys, Esc, Enter and the Space skip stay as they were.
- **How:** `player_settings_test` (bindings case): every action has a default key and a label, no two
  actions share a key, throw is Q, a settings file saved by an older build loads to the same keys (and
  gets throw on Q), a rebind of the key labelled Z at the W position stores W, a rebound throw saves and
  reads back. `net_smoke` (inside `verify.mjs`) walks a guest by injected key events that carry
  physical codes, the way a real keyboard sends them.
- **Result:** pass. Not tried with a real AZERTY keyboard (there is none here): on the Mac checklist.

### (b) Throw on a Mac trackpad, and on the keyboard
- **What:** throw is the right mouse button **or Q** (rebindable). A two-finger click on a Mac trackpad
  arrives as a right click, so it throws with no extra code.
- **How:** Q was free (no other binding, no debug key). Bindings test above; the controls strip, the
  How to play card, the Settings label ("Throw (or right click)") and `HOW_TO_PLAY.md` name both.
- **Result:** pass on Windows. The two-finger click itself is on the Mac checklist.

### (c) Version check between Windows and Mac builds
- **What:** one version string, `0.1.0` (`application/config/version` in `godot/project.godot`), shown on
  the title screen under the links. Both export presets carry it (Windows file / product version
  `0.1.0.0`, Mac short version and version `0.1.0`). The lobby's compatibility check is the number
  `LobbyState.VERSION` inside the lobby bytes, which no platform changes; the host decides the whole
  game and a guest's prediction is always corrected by the host (PT12-0's float-drift test).
- **How:** `lobby_test` (versions case) reads `export_presets.cfg` and checks every preset's version
  against the project's. The Mac zip check in `build.mjs` reads `Info.plist`: `CFBundleName "Cash
  Grab", version 0.1.0`.
- **Result:** pass.

### (d) Low graphics preset on a low-end GPU
- **What:** Settings → Picture → Graphics quality → Low (no sun shadows, 3D drawn at 0.75 scale).
- **Found and fixed:** the 0.75 render scale never reached the game view: it was applied once at
  start-up, before the view of a match exists, so Low only dropped the shadows. It is now applied
  whenever a match's view is built.
- **How:** the exported exe, solo 3v3, `node autobuild/run_game.mjs --exe=build/CashGrab.exe --
  --solo --team-size=3 --quality=low|high --frame-log=27` (real frame times from the lineup on).

  | preset | lineup worst (frames over 50 ms) | play, first 10 s: median / worst | play, first 20 s: worst (over 33 / over 50 ms) |
  |---|---|---|---|
  | High | 236.3 ms (3) | 11.8 / 15.5 ms | 25.2 ms (0 / 0) |
  | **Low** | 200.0 ms (1) | **9.1 / 12.5 ms** | **23.3 ms (0 / 0)** |

  (Low drew 342 draw calls in its worst play frames: no shadow pass.)

  The lineup's worst frame is the first-second shader compile while the lineup fades in (PT13-3 left
  it); play itself has no frame over 33 ms on either preset.
- **Result:** pass. Low runs at about 110 fps median in play on a GT 730M.

### (e) Window and fullscreen sizes, HUD readable
- **What:** every screen and the HUD are laid out for 1600x900. A window smaller than that (in screen
  points) now shrinks the 2D layer to fit (1366x768: 0.854); any bigger window or fullscreen keeps it
  full size and the layout spreads to the edges. On a Retina Mac the 2D layer is drawn at the screen's
  scale (2), so text is the size it is on any Mac app; the 3D view is drawn at the same fitted size.
- **Found and fixed:** at 1366x768 the Settings card ran 124 px past the right edge and 18 px past the
  bottom (the keys column and the Back button were off screen).
- **How:** `node autobuild/layout_check.mjs` runs the game headless with `--layout-report` at each size
  and lists every visible text control: where its text is, its font size and the height it is drawn at
  on screen, anything past the screen edge and any two texts that overlap. "@2" is a Retina stand-in
  (that many pixels at a screen scale of 2: a 13" MacBook Air, and a 14" MacBook Pro at its default).
  Screens: the match HUD 14 s in (after the lineup), the title, Settings, and the Single player card.

  | window | 2D scale | off screen / overlaps | smallest text drawn |
  |---|---|---|---|
  | 1366x768 | 0.85 | 0 / 0 | 11.9 px (the 14 px notes) |
  | 1600x900 | 1.00 | 0 / 0 | 14 px |
  | 1920x1080 | 1.00 | 0 / 0 | 14 px |
  | 2560x1440 | 1.00 | 0 / 0 | 14 px |
  | 2880x1800 @2 (Retina) | 1.80 | 0 / 0 | 25.2 device px (12.6 pt) |
  | 3024x1964 @2 (Retina) | 1.89 | 0 / 0 | 26.5 device px (13.2 pt) |

  Before the fix, 1366x768 Settings had 14 lines off screen. Text a screen draws itself (the family
  strip, the Tab map, marks) is not in the list; it places itself from the screen size.
- **Result:** pass, with one honest limit: on a 1366x768 laptop the smallest notes are 12 px tall.

### Also found
- The exported Windows exe and Mac app printed three "Failed to instantiate an autoload" errors at
  start-up: an editor-only plugin registered itself while the build ran. `build.mjs` now builds with it
  off and its smoke run fails on such an error. Rebuilt; the start-up log is clean.
- `net_smoke` (in the full `verify.mjs`): host and guest agree on every tick, as before.

## Mac checklist (for the user and Mac friends)

Tick each on a real Mac; tell the user which failed and what the screen said.

1. **First open.** Unzip `CashGrab-mac.zip`, drag **Cash Grab** to Applications, right-click → **Open**
   → **Open**. If blocked: System Settings → Privacy & Security → **Open Anyway**. The title screen
   appears with music.
2. **Version.** The title screen says **v0.1.0** under the links, the same as the Windows players'.
3. **Retina / fullscreen.** Text is a normal size (not tiny) in the window and after Settings →
   Fullscreen; nothing is cut off at the edges; switching back to a window keeps it readable.
4. **Join a Windows host.** Both on Tailscale; the Windows player hosts, the Mac joins with the code
   and plays a whole feud (both raids, the end sequence, the bill). Then the Mac hosts and a Windows
   player joins. macOS asks to accept incoming connections when hosting: Allow.
   **Host from the Mac (PT16-5):** before pressing Host, does Multiplayer → **Advanced** show a
   **100.x** address? Does the Windows friend get in? If not: is Cash Grab allowed in System Settings →
   Network → Firewall → Options? And if Tailscale was a *shared machine* rather than one tailnet, only
   the side it was shared TO can join (sharing is one-way): who shared with whom?
5. **Trackpad throw.** Carry a bundle and **two-finger click**: it is thrown. (If two-finger click is
   off in System Settings → Trackpad → Secondary click, use Q.)
6. **Q throws.** Carry a bundle and press **Q**: it is thrown.
7. **Other layouts.** On a French (AZERTY) keyboard **Z Q S D** move and **A** throws; Settings → Keys
   shows those letters. On a Mac with a US / UK keyboard WASD moves.
8. **Sound.** Menu music plays and keeps playing for several minutes; the end sequence plays its
   jingles.
9. **Speed.** A 3v3 solo match plays smoothly; on an older Intel Mac try Settings → Graphics quality →
   Low.
10. **Speed report (PT16-6).** Send the user:
   - the Mac model and chip (Apple menu → **About This Mac**: e.g. "MacBook Air (M1, 2020)", or an Intel
     "Iris Plus Graphics"), and the screen (built-in Retina or an external monitor, and its size);
   - which Graphics quality the game picked on its first start (Settings → Graphics quality; Apple chips
     start on Medium, Intel on Low);
   - with Settings → **Show FPS** on, the number in the top-right corner standing in the **kitchen** and
     in the **yard**, on **Low**, **Medium** and **High**, first with Renderer **OpenGL** and then with
     **ANGLE** (Settings → Renderer (next start) → ANGLE, quit and reopen the game; the one in use says
     "(running)");
   - whether **3D resolution** at 70 % or lower makes it smooth, and how it looks;
   - whether the text looks sharp (it should, at any 3D resolution).
