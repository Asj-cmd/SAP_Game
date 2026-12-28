# Cash Grab — autonomous build plan

**Goal:** a polished, playable, deployable multiplayer version 1 of Cash Grab in Godot 4.7
(Compatibility renderer): a deadpan look (DECISIONS.md D2: blank-faced, slightly off-proportioned
figures in a realistic-leaning suburban house) from free CC0 assets only (D10), the v1 verb set
(D9), menus and audio, Steam-ready networking, a Windows build.

**How to use this file.** The loop gives each session one task. Take the **first unchecked task
whose dependencies are done and which is not marked `BLOCKED`**. Finish it, verify it, tick it,
add a line to `PROGRESS.md`, commit. Do not start another task in the same session if you are past
roughly 60% of your turn budget.

- `[ ]` open · `[x]` done · `[~]` partly done (say what is left in PROGRESS.md) · `[B]` blocked (see BLOCKED.md)
  · `[-]` deferred by the user (never start it; see the Backlog sections)
- **Verify** = what proves it. Visual tasks are not done until a frame has been opened and looked at.
- Standing rules: `DECISIONS.md` (how to decide without asking), `godot/CLAUDE.md` (testing policy,
  look at the frame, conventions), `godot/DESIGN_DIRECTION.md` (settled design — do not reopen
  without new evidence).

## Playtest 30 (user, 2026-12-28): "You have no idea how much I like the graphics and this version"

Done outside the loop (see PROGRESS.md). Do not start the ceiling height: the user has not decided.

- [x] **PT30-1 Vanishing walls and flickering stairs** at the basement.
- [x] **PT30-2 The kitchen dropped to 30 FPS**: draw only what can be seen through openings.
- [x] **PT30-3 The ending on this map**: losers out on the street, winners in front of their house, new cameras.
- [x] **PT30-4 "Bots run too fast"**: measured, no speed changed.

## Playtest 29 (user, 2026-12-26): the suburban map gets its look, one room at a time

The user picked look 2, "Classic American suburb". Rooms are made outside the loop. Do not start another room,
the outside or the ceiling height until the user has played the living room. (Later the same day the user asked for
all of it at once, to test when it is done.)

- [x] **PT29-1 The finished living room** in both houses, the other rooms still grey (see PROGRESS.md).
- [x] **PT29-2 Every other room**, both houses.
- [x] **PT29-3 The outsides**, gardens, paths, street and doors.

## Playtest 23 (user, 2026-12-22): do this before any other open task

Multiplayer without Tailscale (testing until Steam). No pictures: tests, the two-window join and the text of
the screens are the proof. Planner and worker: this is the first task in the file, so it goes first. Nothing
is deleted: Tailscale keeps working as it does today.

- [x] **PT23-1 Join through playit.gg or ZeroTier.**
  (a) The join screen accepts a typed address with its own port, e.g. "abc-def.gl.at.ply.gg:41234" or
  "1.2.3.4:41234": a hostname or IPv4 plus any port. Look the name up (resolve it), then connect there. With
  no port given, keep using 24545. The host still listens on UDP 24545.
  (b) NetworkAddress recognises ZeroTier addresses (interface names containing "ZeroTier", "zt" or "feth"),
  prefers them over a plain home address, and its note says "ZeroTier address - friends on your ZeroTier
  network can join."
  (c) The host screen shows every reachable address it found with a label (Tailscale / ZeroTier / home
  network), plus a line: "Using playit.gg? Give friends your playit address instead."
  (d) PLAYTEST.md gets two short step-by-step sections, for playit.gg (host only) and ZeroTier (everyone),
  written for a non-technical player, including the Mac step of allowing ZeroTier in System Settings >
  Privacy & Security.
  Test: a two-window join using "127.0.0.1:24545" typed with its port, and the resolver with a hostname.
  Quick lookups only; no checker agents or workflows.
  Plan notes: (a) The join card is `_build_join` in `godot/game/match/main_menu.gd` and `_join_pressed`
  (about line 779) refuses anything that is not a code unless it contains ":", so a bare hostname or
  "1.2.3.4" with no port is refused today; allow those too (the port then defaults to 24545), keep short
  codes and "steam:<id>" working, and change the placeholder and the Join card's note so they say a code or
  an address both work. The transport already joins "address:port" (`join_session` in
  `godot/net/enet_transport.gd` splits the token at the last ":"), and a host name can never fit inside a
  `LobbyCode` (it packs four bytes and a port), so the typed address goes straight into a `SessionHandle`
  token and not through the code. Put the parsing in one pure static function (text in; host, port and an
  error out; reject an empty host, a port outside 1-65535 and spaces) so it can be tested without a network.
  Resolve a name with `IP.resolve_hostname(name, IP.TYPE_IPV4)` before connecting; if it returns an empty
  string, show a plain failure on the Join card ("Couldn't find that address. Check it with the host.") and
  do not start a match. A numeric IPv4 skips the lookup. `MatchLink.joins_this_computer` reads the host part
  of the handle, so keep it working with a resolved address and with "localhost". The Join card's other
  failure text mentions Tailscale only; add a line that names playit and ZeroTier too. Words go through
  `Words.say` as the neighbouring lines do.
  (b) `NetworkAddress.best_of` (`godot/game/match/network_address.gd`) takes only an address list, and
  `godot/tests/transport_test.gd` tests it; keep that function and its tests as they are, and add a second
  pure function that takes the interfaces as `IP.get_local_interfaces()` returns them (a list of
  dictionaries with `name`, `friendly` and `addresses`) so a Mac's and a Windows machine's lists can be
  tested. Match interface names case-insensitively: the name or friendly name contains "zerotier", or the
  name starts with "zt" or "feth" (ZeroTier's names on Linux and on Mac; a "zt" or "feth" prefix instead of
  "contains" so an unrelated name is not picked up, say so in `PROGRESS.md`). Order, best first: Tailscale,
  then ZeroTier, then a home network address, then 127.0.0.1. Still IPv4 only and the same rejects as today
  (link-local, 169.254.x.x, IPv6).
  (c) The host card shows the address field behind "Advanced" (`_build_multi`, pre-filled from
  `NetworkAddress.best()`); under it list every IPv4 address found with its label (Tailscale, ZeroTier or
  home network; loopback is left out unless it is the only one), and the playit line, in the same styling as
  the neighbouring notes. The field stays editable and the pre-filled value does not change except that
  ZeroTier now outranks a home address. Keep the line's wording exactly as the user gave it.
  (d) The friends' handout is `godot/PLAYTEST.md` (section 1 is "Get on the same network"; the other
  `PLAYTEST.md` at the repository root is the dev-machine checklist, leave it). Add the two sections after
  section 1 and say in the opening of section 1 that Tailscale is one of three ways. playit.gg is for the
  host only: the friends need nothing installed, so the steps are install and run the playit agent, make a
  UDP tunnel to local port 24545, copy the address it shows (like abc-def.gl.at.ply.gg:41234), then friends
  type it on the Join card. ZeroTier is for everyone: install it, make a free account, the host creates a
  network and shares its ID, everyone joins that ID, the host approves each member on the ZeroTier website
  if it is a private network, then host with the ZeroTier address and friends join with the code as with
  Tailscale. Mac: the first time ZeroTier runs the Mac asks for permission, so open System Settings >
  Privacy & Security, scroll down and press Allow beside the ZeroTier message, then restart ZeroTier. Short
  numbered steps, no jargon; copy the real button names from the playit.gg and ZeroTier pages as they are
  today (quick lookups) and do not guess them. Add the new failure causes to the "If it goes wrong" table.
  Test: add to `godot/tests/` (the existing `transport_test.gd` and `lobby_test.gd` show how): the parser
  (hostname with port, IPv4 with port, no port, a bad port, empty), the resolver with the hostname
  "localhost" (it must give a 127.x address) and with a name that cannot exist (it must give an empty string
  and the Join card failure), the interface picker with Windows, Mac (feth) and Linux (zt) lists, and a
  two-window join in which the guest types "127.0.0.1:24545" with its port on the Join card path and reaches
  the host's lobby (follow how `net_smoke` or the two-instance cases in `godot/PLAYTEST.md` section
  "Two-instance cases" start two windows). Refresh the class list before the commit.

- [x] **PT23-2 Receipt: one stamp sound, proper size.** *(Done 2026-12-23, directly with the user, not by the loop: the receipt's only cue is page_stamp; spacing 1.2x, rules half a line clear, stamp gap 112; 825 px of 1080 at scale 1. The pictures are in `autobuild/slice/pt23/PT23-2/`.)*
  (a) Sound: logged every sound (a real 3v3 match, `--sound-log`); the till bell (TILL_CUE), the `stamp` entry and
  stamp_thunk.ogg are removed; test: the receipt's cue list is exactly [page_stamp].
  (b) Size: about 1.2x line spacing, half a line clear above and below each rule, no blank lines between
  sections, a little more room round the stamp, PT22-3's type size and margins; about 75% of the screen
  height at 1920x1080, fits with margin at 1280x720. Pictures at both sizes.

## Mac build (user, 2026-12-07): do this next, before any open Playtest task

Friends on Mac are waiting. Planner and worker are Opus. **Never tick it while a Mac friend would still be
unable to download, open and join a game.** No frames: checked by the build output, the zip's contents,
tests and `net_smoke`. The full `verify.mjs` runs once at the end. The macOS export template is already
installed on this PC (`%APPDATA%/Godot/export_templates/4.7.1.stable/macos.zip`, checked 2026-12-07).

- [x] **PT12-0 macOS export.** *(Done 2026-12-07: `[preset.1]` macOS, universal, built-in ad-hoc signing, ETC2/ASTC import on; `build.mjs` writes `build/CashGrab-mac.zip` (73.9 MB) and checks it with `autobuild/mac_zip_check.mjs` (plist, executable bit, x86_64 + arm64, ad-hoc signature in both slices, .pck); the app is "Cash Grab.app" (Godot names it after the project). No release.mjs, so nothing uploaded. Net audit: no platform checks; keyframe every 60 ticks (was 150), `prediction_test` 28 -> 51 (guest float drift corrected by every keyframe). HOW_TO_PLAY "Mac players". PT12-3 REDOs done (`match_status_test` 761 -> 774). Not run on a Mac. See PROGRESS.md.)*
  1. Add a **macOS export preset** to `godot/export_presets.cfg`: a universal binary (Intel and Apple
     Silicon), the Compatibility renderer, and Godot's **built-in ad-hoc code signing** (no certificate), so
     it runs on Apple Silicon. No notarization (there is no Apple account). Keep the Windows preset as it is.
  2. **`autobuild/build.mjs`** also produces **`build/CashGrab-mac.zip`** containing `CashGrab.app`. The
     Windows build and its smoke run stay as they are. A Mac build can't be run on this PC, so check the zip
     instead: `CashGrab.app/Contents/MacOS/CashGrab` exists with the executable bit set in the zip, it is a
     universal (x86_64 + arm64) binary, it has an ad-hoc signature, `Info.plist` has the game name and
     version, and the .pck is inside. Print the size. If the macOS export template is missing, put exact
     download steps in `BLOCKED.md` and carry on with Windows (the Mac step is skipped, not a failure).
  3. **`release.mjs`**, if it exists: upload both the Windows exe and the Mac zip. (On 2026-12-07 there is
     no `release.mjs`; then skip this step and say so in `PROGRESS.md`.)
  4. Check that the **version check** and the **network code** treat Windows and Mac players the same:
     host-authoritative, and client prediction must not break if floats differ slightly between CPUs
     (the host's state always wins; corrections are small and smooth; nothing on the guest is compared
     bit-for-bit with the host). Add a test that feeds a guest slightly different float results and checks
     it stays in sync. Run `net_smoke` as normal.
  5. **`HOW_TO_PLAY.md`**: add a **"Mac players"** section in plain steps: download and unzip
     `CashGrab-mac.zip`; move `CashGrab.app` to Applications; the first time, right-click (or Control-click)
     `CashGrab.app` and choose **Open**, then **Open** again in the warning. If macOS still says it can't be
     opened: **System Settings > Privacy & Security >** scroll down **> "Open Anyway"**. Tailscale for Mac
     comes from the Mac App Store or tailscale.com/download.

## Playtest 6 (user, 2026-12-02): do these first, in this order

Written from the user's fifth playtest and their answers to the follow-up questions. Order: PT6-1 to
PT6-14 as listed. Planner and workers are Opus; no task is tagged with a worker model. **Each task is
checked as written: never tick a task the user would still see broken.** Frames: only PT6-8, PT6-9,
PT6-10, PT6-11, PT6-12, PT6-13 and PT6-14 may capture them, one set at the end and at most one redo
(`PROMPT.md`); every other task is checked by tests and numbers, with the full `verify.mjs` once at the
end. Words a player sees come from `godot/content/words.cfg` once PT6-7 is done; the family display
names still come only from the lobby / `family_names.cfg` (PT3-3).

- [x] **PT6-1 Random pick.** *(Done 2026-12-02: the draw at Start was fair; "Play again" / Enter rematched with the lobby already `IN_MATCH`, so a session had ONE draw and the same member every match. Random players now draw again before every rematch (`Lobby.redraw_random`). `lobby_test` 129 -> 140, 400 seeded draws per case, all in band. See PROGRESS.md.)* The user always gets the mom when choosing Random (PT4-3). Add a table
  test that draws 400 solo Random picks (and a lobby case with two humans on one family) and checks
  each member comes up about equally (each within a fair band, say 20 to 30 % of four members; log the
  band). Find and fix the cause (a fixed seed, a seed reused every match, an order that always puts mom
  first, a modulo bias...), and say in `PROGRESS.md` what it was. No frames.
- [x] **PT6-2 Small bugs from the screenshots.** *(Done 2026-12-02: up to 4 holding spots per pen, 70 apart (`jail_spot_spacing`), lowest free spot to a new prisoner, mirrored; `capture_system_test` 53 -> 75. Marks hidden under the lineup and end sequence (they were placed through the chase camera). Headline in the top band, under the cash bar block. No frames. See PROGRESS.md.)* (a) Jailed bodies overlap at one spot in the jail pen:
  give each jailed member its own spot (mirrored for both jails, inside the pen's walls, deterministic in
  the sim; table test for 1 to 4 prisoners). (b) The green teammate marker triangles follow the mouse
  cursor during the lineup: hide them during the lineup. (c) The round-end banner sits over the figures:
  move it clear of them (above the figures' heads in screen space, or to the top third). No frames:
  check (b) and (c) by what the code draws and when.
- [x] **PT6-3 Start-of-match hitch.** *(Done 2026-12-03: `--frame-log=N` measures real frames. The play hitch was every bot walking its first distance table on the first live tick; the bots now walk it during the countdown, one per tick. Sounds load in the background and the chase view is drawn off screen during the lineup. First 10 s of play, worst frame: debug 130 -> 37 ms, exported 81 -> 32 ms, 0 frames over 50 ms in either. See PROGRESS.md.)* The user sees stutter at the start of a match. Load and warm
  everything in the background during the lineup (it lasts 6 s after PT6-9; 3 s until then), as
  multiplayer games do: materials and shaders (draw each once off-screen), meshes, audio streams, bot
  route caches. Spread bot planning across ticks so no single tick plans every bot. Measure **real frame
  times** (not sim ticks) for the first 15 s after the lineup starts, in a debug run and in the exported
  build (`build/CashGrab.exe`), and list the biggest spikes and what caused each. Target: no frame over
  50 ms in the first 10 s of play on this PC (GT 730M). Say in `PROGRESS.md` how much of the hitch was
  only the debug build. No frames.
- [x] **PT6-4 Hints switch.** *(Done 2026-12-03: Settings → Help → Hints, off by default. The step line shows only with Hints on. The controls strip shows in the player's first round ever (`first_round_done` in settings.cfg) or with Hints on. `FirstRunGuide.shows`, `player_settings_test` 44 -> 66. See PROGRESS.md.)* The "Step N of 5..." banner at the top centre moves under a new Settings
  switch **"Hints"**, default **off**, kept for first-time players later. The bottom controls line shows
  only in the user's first round ever (remembered in the settings file), or when Hints is on. Table test
  for when each shows. No frames.
- [x] **PT6-5 Crouch rule setting.** *(Done 2026-12-03: `GameModeDef.crouch_rule` stamped from Settings → Match → "Crouch rule" (solo / host) or the host's lobby state (`LobbyState` v4, guest). Sneak: crouched bodies noticed by bots and the spotted startle only within 300 (`BotDirector.notices`), steps silent. Low catch: crouched target needs a crouched captor, a carrier cannot crouch (stands when there is room). Bots never route through crawl gaps. Tests +31 across five suites. See PROGRESS.md.)* A Settings option **"Crouch rule"**, so both versions can be
  tested:
  - **"Sneak"** (default): a crouched player is noticed by defenders and bots at half the current
    "spotted" distance (PT2-2), and their footsteps are silent.
  - **"Low catch"**: a crouched player can only be seized by a defender who is also crouched; a player
    carrying cash cannot crouch.
  The host's choice is used for the match and sent to every player (lobby message, like the family
  names); solo uses the player's own setting. Bots follow the active rule. Deterministic, the numbers in
  content data. Keep the vent crawl working under both rules. Update D9, the controls help and
  `HOW_TO_PLAY.md`. Table-driven test of both rules (seize allowed or not, crouch allowed or not while
  carrying, noticed distance) and the net smoke test. No frames.
- [x] **PT6-6 Rules clarity.** *(Done 2026-12-03: `godot/content/rules.txt` is the one source, shown by a new pause-menu Rules page and copied into `HOW_TO_PLAY.md`. The shelter is described as the code runs it: every cash room, 5 s from entering, carrying does not end it, re-entering starts a fresh 5 s; it only ever protects a raider. Both cash rooms now have the beige carpet (the study was blue-grey). Keys 1/2 (variant switch) are debug-only. No frames. See PROGRESS.md.)* Add a **"Where you can be caught"** paragraph to `HOW_TO_PLAY.md`: you can
  only be seized on the other family's side of the fence; your own house and yard are safe. Check
  exactly what the cash room's timed protection (`safe_duration_seconds` 5) does today and who it
  applies to (read the sim code and its tests), and describe it truthfully. Say that **both cash rooms
  have the same rules**: today one has a coloured floor and the other does not, which is visual only;
  make the two look alike (PT6-13 dresses them richer later; here only remove the mismatch). Add a
  **Rules** page to the pause menu with the same text (one source, not two copies). No frames.
- [x] **PT6-7 Context words.** *(Done 2026-12-03: `godot/content/words.cfg` read by `Words` (`game/greybox/words.gd`); HUD, countdown and headlines, event lines, pause menu and results card read from it with the standard word as fallback; round -> raid, match -> feud. `family_names_test` 52 -> 71. No frames. See PROGRESS.md.)* Put the in-game words in one easy-to-edit file,
  `godot/content/words.cfg` (key = text, comments allowed, missing keys fall back to the standard word;
  how to edit it in `HOW_TO_PLAY.md`). Replace the standard words while playing: Round -> Raid, Match ->
  Feud, Banked -> Stashed, Caught -> Busted, "was freed" -> "busted out", Play again -> Another raid,
  Main menu -> Back to the street, Resume -> Back to it, "FIRST TO 7" -> "FIRST TO 7 BUNDLES", and the
  countdown reads "RAID 1" and so on. The planner may improve the words (say which in the brief). The
  Settings screen keeps standard wording. Table test of the loader (fallbacks, comments, spaces) and a
  search showing no replaced word is still typed into the UI code. No frames.
- [x] **PT6-8 Replace the minimap.** *(Done 2026-12-03: no corner map; the Tab map is drawn only while held (`TeamTellOverlay.map_shown`). Family strip under each end of the cash bar (`MatchHud.strip_states`): member shapes on a dark plate, banknote badge = carrying, faded + seconds = jailed. Edge arrows (`TeamTellOverlay.arrow_targets`) to a jailed teammate or a thief with your cash, only when off screen. `match_status_test` 100 -> 117. Frames in `autobuild/frames/pt6_8/`; the jailed-teammate arrow was never seen on the lawn (a dark disc added after the redo, unseen). See PROGRESS.md.)* The user found the minimap useless and its icons confusing. Remove
  the always-on map (PT5-2). Add (a) a **family strip** under each side of the cash bar: four member
  icons per family showing free / carrying cash / jailed with the time left; (b) **small, faint
  screen-edge arrows**, shown only when a teammate is jailed or your own family's cash is being carried
  away; (c) **hold Tab** for the full-floor map (the existing one, PT5-2). Presentation only. Table test
  for the strip states and when an arrow shows. **Frames allowed: one set at the end, at most one redo.**
- [x] **PT6-9 Longer lineup.** *(Done 2026-12-03: raid 1 counts down 6 s (`first_pre_round_seconds`); drawn stand-ins of both families face each other 450 either side of the main gate: wide shot along the fence, own family close, other family close; titles from `content/lineup_titles.cfg` (10 per role) picked from the host's `title_seed` (LobbyState v5); one gesture each (dad reaches, mom chin up, son nods, daughter tilts). Frames in `autobuild/frames/pt6_9/`, one redo used. See PROGRESS.md.)* 6 s (was 3). Both families visible, facing each other across the fence,
  with the camera cutting between them. Each member plays an idle gesture and shows a one-line title from
  a content file (`godot/content/lineup_titles.cfg`). Titles are **dry adult humour, not cringe lines**,
  for example: Dad "Calls it 'my thermostat'", Mom "Has the HOA president on speed dial", Son "Has never
  closed a cupboard", Daughter "Will tell your secrets for $5". **At least 8 per member**, picked at
  random each match (the host's pick sent to all, or seeded from the match seed so every machine shows
  the same). The marker triangles stay hidden (PT6-2 b). **Frames allowed: one set at the end, at most
  one redo.**
- [x] **PT6-10 Results as a funny receipt.** *(Done 2026-12-03: `MatchTally` diffs the confirmed world (took / stashed / busted / freed / metres; a rescue goes to the nearest teammate in the jail); awards from `content/awards.cfg` (one per player, priority order, `runner_up` for the count awards); `ResultsPanel` is a cream till receipt. `match_status_test` 117 -> 130. Frames in `autobuild/frames/pt6_10/`, one redo used. See PROGRESS.md.)* Replace the bland stats screen with a receipt: per player
  cash stolen, times caught, rescues, distance walked; family totals; one award each, such as "Sticky
  Fingers" or "Jailbird" (award names and rules in a content file). Track from sim events without
  changing the sim (presentation-side counters, the same on every machine). Table test of the award
  picks. **Frames allowed: one set at the end, at most one redo.**
- [x] **PT6-11 Funny end sequence.** *(Done 2026-12-03: 10 s, two shots in each family's BACK yard (the front lawn is 350 deep): losers in squalor (open carton, cart, boxes, bin fire, noodles, FOR SALE), then winners in luxury (pool, loungers, gold tub, cash piles, 54-bundle rain, sunglasses), dance / shiver / lie-stiff / bundle-overhead roles; captions from `content/end_captions.cfg` (4 groups x 11, `close_at_most = 1`, host's seed). Results REDO: compact HUD, no event lines, darker shade, spaced columns. `match_status_test` 130 -> 148. Frames in `autobuild/frames/pt6_11/`, one redo used. See PROGRESS.md.)* Replaces the PT2-7 one (a short pan by a house with one caption).
  About 10 s, any key skips. First 4 s: the **losing family in squalor** (shopping cart, cardboard boxes,
  a bin fire, instant noodles, a for-sale sign on their house). Then 6 s: the **winning family in
  luxury** (pool lounge, sunglasses, piles and a rain of cash bundles, a gold bathtub). The characters
  animate (fidgeting, sipping, dancing, shivering), not a frozen pan. **Captions** come from a content
  file in four groups, **close win, easy win, close loss, big loss**, chosen by the final score margin
  (the margins in the file), **at least 10 per group**, picked at random; the losers' view shows the
  winners' caption and then their own. **No typed mottos.** Props are CC0 or built from primitives,
  logged in `ASSETS.md`. Update D2: a cash rain is allowed in this sequence only. Presentation only.
  **Frames allowed: one set at the end, at most one redo.**
- [x] **PT6-12 Characters.** *(Done 2026-12-03: thin figure-only outline (inverted hull `next_pass`, 0.7 -> 6 by distance, theme switch); mom's bob with fringe, stacked back and blond streaks; dad glasses frames + mustache, mom apron, both boys a sweatband (the cap fights the mohawk), girls a backpack; bodies 3,639-4,587 triangles. Frames in `autobuild/frames/pt6_12/`, one redo used. See PROGRESS.md.)* They look bland. Add an outline shader (within the P1-1 budgets) and one
  funny accessory per member: dad glasses and a mustache; mom an apron; son a backwards cap or headband;
  daughter a backpack. Same accessories in both families, elder and younger variants following the same
  idea. **Mom's hair:** replace the tall column (it looks like an ice cream) with a short, layered "speak
  to the manager" bob: blunt bangs, a spiky stacked back and blond highlights. Plain painted shapes in the
  figure material as in P2-6, colours in the theme. Judge at close, 20 m and 40 m. **Frames allowed: one
  lineup at the end, at most one redo.**
- [x] **PT6-13 House dressing 2.** *(Done 2026-12-04: `_dress_rooms` puts 4-8 pieces in every room (abstract framed art, clocks, wall shelves, rugs / runners, curtains on every window, basket, boxes, shoes, fruit, books, two more Kenney plants), built in code and vertex-coloured into two theme materials (+2 draws a view). Both cash rooms get the same family vault in the house's family colours: banner and drapes over the safe, family rug, wall band, study curtains. 301 blockers and 18 zones unchanged. Frames in `autobuild/frames/pt6_13/`. See PROGRESS.md.)* The rooms look empty. Add wall art, curtains, rugs, plants, shelves and
  clutter in every room (CC0, logged in `ASSETS.md`; art never feeds collision or the sim), and give both
  cash rooms the same distinct, richer look, each in its family's colour (one is a bare blue floor today).
  Mirrored between the houses. Stay inside the P1-1 budgets (the full verify gates them). **Frames
  allowed: one set at the end, at most one redo.**
- [x] **PT6-14 Title screen redo.** *(Done 2026-12-04: logo in banknote green with a gold outline over four big buttons (Start a raid in cash green, Start a feud, Join a feud, Settings) and three text links; Setup card shared by raid and feud with one big Go; Join card; both families on their lawns either side of the fence in the lineup poses, a slow sway camera, warm low sun, vignette, drifting clouds and a car on the back street (`MenuBackdrop`); words in `words.cfg`; the F1 hint only in editor runs. Plus the PT6-13 REDO (centre rugs, second wall pieces, wider vault banners). Frames in `autobuild/frames/pt6_14/`, one redo used. See PROGRESS.md.)* The main menu is one crowded form. Make it a title screen with four
  large buttons: primary, cash-green **"Start a raid"** (solo vs bots), **"Start a feud"** (host), **"Join
  a feud"** and **"Settings"**, plus Credits, How to play and Quit as small links at the bottom. Words come
  from `words.cfg` (PT6-7). Your name, family names, Play as and team size move to a **setup screen** that
  opens after Start a raid or Start a feud, with one big Go button. Both families idle on their lawns in
  the orbit view, facing each other across the fence (reuse the lineup poses). Warmer late-afternoon
  light and a soft vignette on the menu backdrop, slow clouds, and an occasional car on the street. A
  banknote or gold finish on the logo letters. **Hide the "[F1] debug HUD" label on the menu and
  everywhere in the exported game** (it stays in debug runs). **Frames allowed: one set at the end
  (title, setup, settings, how to play, credits), at most one redo.**

## Playtest 7 (user, 2026-12-03): after PT6-14, in this order

Written from the user's sixth playtest (with screenshots). PT6-12, PT6-13 and PT6-14 above stay as they are and
come first; then PT7-1 to PT7-6 as listed. Planner and workers are Opus. **Each task is checked as written:
never tick a task the user would still see broken.** Frames: only PT7-3, PT7-4, PT7-5 and PT7-6 may capture
them, one set at the end and at most one redo (`PROMPT.md`); PT7-6 may also render its font comparison sheet.
Every other task is checked by tests and numbers, with the full `verify.mjs` once at the end.

- [x] **PT7-1 Bugs from the screenshots.** *(Done 2026-12-04: every display name goes through `FamilyNames.name_of` (list in PROGRESS.md). No code path clears typed names during a session; the default appeared because a family with no human on it could never be named in a hosted lobby, so now the host may type both. Case is never changed except in all-caps headlines. The event lines are hidden during the lineup. "WIN", not "WINS", in words.cfg and the code fallbacks; captions were already plural. `family_names_test` 87 -> 97. No frames. See PROGRESS.md.)* (a) The end sequence caption said "The Orange Family" when the
  families were named Patel and Kumar: use the typed family names everywhere (end sequence, captions,
  receipt, feed, banners, headlines); search for every place a default family name or colour name is still
  used for display and list them in `PROGRESS.md`. (b) The event feed showed "patel Family" and "kumar
  Family" in lowercase: keep names exactly as typed (no case changes anywhere except headlines that are
  all caps by design). (c) During the lineup the event feed overlaps the lineup text at the bottom left:
  hide the feed during the lineup. (d) "KUMAR FAMILY WINS THE FEUD" must be plural ("WIN"): check every
  headline and caption that names a family for verb agreement (a family name is plural: "The Kumars
  win", "KUMAR FAMILY WIN"). Table test with typed names in mixed case and the default names. No frames.
- [x] **PT7-2 Low catch clarity.** *(Done 2026-12-04: yes, a standing bot seized on the first tick of a crouch (seizures resolve before movement sets the stance). Now a crouch counts on the tick it is pressed (`CaptureSystem.is_low_this_tick`, reads this tick's commands in any order), no grace window. HUD mark "CROUCHED · PROTECTED" with a shield under Low catch, "CROUCHED" under Sneak; the pause Rules page opens with the active rule; rule words in `words.cfg`, one source for Rules page, Settings and controls help. `capture_system_test` 84 -> 95, `match_status_test` 148 -> 158. No frames. See PROGRESS.md.)* The user can't tell whether crouching protects them. When the Low catch
  rule (PT6-5) is active, show a small HUD stance icon reading "crouched / protected" while the player is
  crouched (and nothing under the Sneak rule, or a plain crouch mark). Add a test: can a standing bot seize
  a player on the first tick of their crouch? If so, apply the crouch on the same tick, or add a short grace
  (length in content data), and say which in `PROGRESS.md`. Also show the active Crouch rule on the pause
  Rules page (PT6-6), from the same single source. Deterministic; table test. No frames.
- [x] **PT7-3 Simpler receipt.** *(Done 2026-12-04: headline, per family its name and "<n> BUNDLES" (stash total), one line per player with role, name and award name; one closing line from `content/receipt_lines.cfg` (host's seed xor `RECEIPT_MIX`). Columns, totals row, award descriptions, store line and footer removed; rows 18 px. `match_status_test` 158 -> 169. Frames in `autobuild/frames/pt7_3/`, no redo. See PROGRESS.md.)* The receipt (PT6-10) is too cramped. Keep the receipt look, but show only:
  the headline; per family, its total bundles and one line per player (name, role and one award); one funny
  closing line at the bottom, picked from a content file. Remove the TOOK, STASH, BUSTED, FREED and METRES
  columns and the award descriptions. It must fit without crowding at 1600x900. Table test of the closing
  line pick. **Frames allowed: one set at the end, at most one redo.**
- [x] **PT7-4 Lineup timing.** *(Done 2026-12-04: raid 1 counts down 7 s: 2 s wide shot of both families (`lineup_wide_seconds` in the mode files), then 5 s of the viewer's own family close; the other-family close shot is gone. The titles are no longer shown (file, picker and tests kept); each body reads only "<Role> - <name>". Gestures for the own family only. Frames in `autobuild/frames/pt7_4/`, no redo. See PROGRESS.md.)* About 2 s with both families, then about 5 s on the viewer's own family only
  (the timings in content data). Remove the per-member captions (the PT6-9 titles); the role and player name
  stay. The feed stays hidden (PT7-1 c) and the marker triangles stay hidden (PT6-2 b). Keep loading and
  warming in the background during it (PT6-3). **Frames allowed: one set at the end, at most one redo.**
- [x] **PT7-5 Member icons and end sequence quality.** *(Done 2026-12-04: strip heads drawn in code from each member's hair silhouette (`MatchHud.HEAD_SHAPES`, ~22 px), states on top; end sequence with the real figures (dad sits on a box, `sit` re-baked), Kenney boxes / armchair / gold bathtub / plants, captions 34 / 22 / 18 in a top band. Frames in `autobuild/frames/pt7_5/`, one redo (FOR SALE sign moved clear of dad). See PROGRESS.md.)* (a) Replace the shape icons in the family strip
  (square, diamond, circle, triangle; the user can't tell who is who) with tiny head icons drawn from each
  member's real hair silhouette (including mom's bob from PT6-12), in the family colour, with the jailed /
  carrying state on top. If they are still unreadable at that size in the frames, remove the icons and say
  so. (b) The end sequence (PT6-11) is good, but its props and characters are blocky and crude: use the
  real animated family figures (sitting, sipping, dancing, shivering) instead of a head in a box; better CC0
  props (Kenney or Quaternius, logged in `ASSETS.md`); smaller caption text placed so it doesn't cover the
  scene. Presentation only. **Frames allowed: one set at the end, at most one redo.**
- **PT7-6 Fonts and word art** moved to the Playtest 8 section below (after PT8-3), with a logo addition.

## Playtest 8 (user, 2026-12-04): after PT7-5, in this order

Written from the user's seventh playtest (with screenshots). Order of the open tasks: **PT7-5** (above, finish
it), then **PT8-1, PT8-2, PT8-3, PT7-6, PT8-4, PT8-5** as listed here (PT7-6 moved here from the Playtest 7
section, with an addition). Planner and workers are Opus. **Each task is checked as written: never tick a
task the user would still see broken.** Frames: only PT7-5, PT8-1, PT8-2, PT8-3, PT7-6 and PT8-4 may capture
them, one set at the end and at most one redo (`PROMPT.md`); PT7-6 may also render its comparison sheet.
PT8-5 is checked by tests and numbers, with the full `verify.mjs` once at the end.

- [x] **PT8-1 Remove the figure outline.** *(Done 2026-12-04: shader, theme fields, `ArtTheme.figure_outline` and the body-fade hook removed (the fade hook is why it vanished near the camera); figure material rim off, roughness 0.55, specular 0.5; MSAA 2x measured +2.2 to 2.8 ms GPU, over the kitchen budget, so not used. Frames in `autobuild/frames/pt8_1/`, one redo (40 m camera over the side fence). See PROGRESS.md.)* The user never asked for it (it was added in PT6-12) and it looks
  anime. It also disappeared for a moment while playing the mom, then came back after jumping. Remove the
  outline shader entirely (code, materials, settings, tests that expect it; say in `PROGRESS.md` what was
  removed). Instead make the figures sharper: clean silhouettes, better shading and normals, crisper material
  colours, no blur. Stay inside the P1-1 budgets. Keep the PT6-12 accessories and mom's bob. **Frames allowed:
  one lineup at close, 20 m and 40 m, at most one redo.**
- [x] **PT8-2 Daylight back.** *(Done 2026-12-04: measured through the real menu -> raid -> menu -> raid and host -> lobby calls, every match already got the theme's light back exactly; the warmth was the theme's own daylight. Theme sun, sky fill and ambient made neutral (REVIEW); one switch `WorldBackdrop.apply_mood` (MATCH / MENU) sets every field; `player_settings_test` 72 -> 109. REDO: the `--far` row moved clear of the back stair. Frames in `autobuild/frames/pt8_2/`, no redo. See PROGRESS.md.)* After PT6-14 the in-game light turned a warm, yellowish afternoon. Restore
  neutral daylight in matches (as before PT6-14). The warm grade and vignette may stay on the main menu
  backdrop only; make sure leaving the menu for a match (and returning) switches the light every time. Test
  that the match environment is the neutral one. **Frames allowed: one set at the end (a match in both
  houses' yards and the main menu), at most one redo.**
- [-] **PT8-3 Bill-style receipt** *(Replaced 2026-12-04 by PT9-3 in the Playtest 9 section; its partial work, commit 132e1fd, is PT9-3's starting point.)* (replaces PT7-3's layout). A plain bill. Per family: a header with the
  family name (as typed), then line items with plain numbers (bundles stolen, bundles stashed, busts,
  rescues), then a total line **"TOTAL: N BUNDLES"**. At the bottom one line: **"WINNER: <family>"**. No
  awards, no "PRESENT", no jokes or extra sentences (remove the closing line from PT7-3; leave unused
  content files in place, noted in `PROGRESS.md`). Keep the receipt look (paper, zigzag edge, barcode). Must
  fit without crowding at 1600x900. Table test of the bill lines. **Frames allowed: one set at the end, at
  most one redo.**
- **PT7-6, PT8-4 and PT8-5** moved to the Playtest 9 section below (after PT9-3), unchanged.

## Playtest 9 (user, 2026-12-04): do these next, in this order

Written from the user's eighth playtest (with screenshots). Order of the open tasks: **PT9-1, PT9-2, PT9-3,
PT7-6, PT8-4, PT8-5, PT9-4, PT9-5, PT9-6**, as listed here (PT9-3 replaces PT8-3; PT7-6, PT8-4 and PT8-5
moved here from the Playtest 8 section unchanged). Planner and workers are Opus. **Each task is checked as
written: never tick a task the user would still see broken.** Frames: only PT9-1, PT7-6, PT8-4, PT9-4, PT9-5
(camera check only) and PT9-6 may capture them, one set at the end and at most one redo (`PROMPT.md`); PT7-6
may also render its comparison sheet. Every other task is checked by tests and numbers, with the full
`verify.mjs` once at the end.

- [x] **PT9-1 Skin tone.** *(Done 2026-12-04: theme `figure_skin` (0.80, 0.68, 0.57) recolours the bare head, neck and hands of every member like an outfit region, shown (0.74, 0.68, 0.57) because red clips at the shared albedo; albedo, lights and PT8-1 material unchanged. Matched against `autobuild/slice/turnaround_dad.png`. Frames in `autobuild/frames/pt9_1/`, no redo. See PROGRESS.md.)* After PT8-1 / PT8-2 the figures look ghost-white, not mannequin-like. Earlier
  they had a slight skin or putty tint. Restore a warm putty / skin tint on all figures under the in-match
  daylight (the colour in the theme, not hard-coded); compare against the old turnaround frames in
  `autobuild/slice` and say in `PROGRESS.md` which frame you matched. Keep PT8-1's crisp material and no
  outline. **Frames allowed: one lineup at the end, at most one redo.**
- [x] **PT9-2 Bodies and walls.** *(Done 2026-12-05: an airborne body's drawn head is swept on sideways moves and rises (`MovementSystem._head_blocked`), so it stops at a door header's face and passes once down; drawn bodies are nudged off walls by up to `figure_wall_clearance` 30 − 20 (`ContactShadows.wall_nudge`), sim untouched. Table tests in movement_system (+9) and match_status (+11). See PROGRESS.md.)* (a) When jumping under a doorway the player's head passes through the
  wall above the door; (b) players and bots show body parts through walls when standing close. Make the door
  header block jumps for the full drawn height (the sim's collision height matches the drawn figure), and
  keep drawn bodies inside walls (the body radius matches the drawn figure, or the drawn figure is nudged
  away from walls; presentation-only nudges must not change the sim). Deterministic. Table test for a jump
  under a door header and a body standing against a wall, then `verify.mjs`. No sweeps, no frames.
- [x] **PT9-3 Receipt stats** *(Done 2026-12-05: per family raids won (`world.round_wins_for`), busts made (the other family's `caught`), times busted, rescues, then WINNER; no TOTAL, bundle words deleted. `match_status_test` 187 -> 188. See PROGRESS.md.)* (replaces PT8-3's line items; PT8-3's partial work, commit 132e1fd, is the
  starting point). "Bundles stolen" and "stashed" are misleading because the same 7 bundles move back and
  forth. Keep the plain bill look (paper, zigzag edge, barcode; family header with the name as typed), and
  per family show only: **raids won, busts made, times busted, rescues**. Then **"WINNER: <family>"**.
  Nothing else: no awards, no jokes, no extra sentences, no TOTAL line. Counted from sim events on the
  presentation side, the same on every machine. Must fit without crowding at 1600x900. Table test of the
  bill lines. No frames.
- [x] **PT7-6 Fonts and word art.** *(Done 2026-12-05: Lilita One (REVIEW) from `autobuild/slice/fonts_compare.png`; word art on the HUD headline and end caption, a rubber stamp on the results headline, a banknote wordmark logo. Frames in `autobuild/frames/pt7_6/`, no redo. See PROGRESS.md.)* The user finds the fonts plain and generic (Anton headlines, Inter body).
  Replace Anton with a chunkier, friendlier display font with personality: try **Lilita One**, **Bowlby One**
  and one more, all OFL; keep Inter for small text, menus and settings. Render one comparison sheet with the
  three candidates on the title, "RAID 1", the win headline, the end caption **and the logo**, save it to
  `autobuild/slice/fonts_compare.png`, pick the best and log the choice in `DECISIONS.md` as **REVIEW** so the
  user can overrule it. Add word-art treatments only to big titles (logo, raid countdown, win headline, end
  caption): thick outline, hard drop shadow, slight tilt, and a stamped look for the receipt headline. Apply
  through the shared `UiTheme` so every screen updates. Log the fonts in `ASSETS.md` and `CREDITS.md`.
  **Addition (playtest 8): redo the CASH GRAB logo** (the user finds it unimpressive): a proper wordmark in
  the chosen display font with a banknote or money feel (for example banknote green and cream with a fine
  engraved pattern, or letters stamped on a bill), not plain green letters with an outline.
  **Frames allowed: the comparison sheet plus one set of screens at the end, at most one redo.**
- [x] **PT8-4 Standard menu flow** *(Done 2026-12-05: title Single player / Multiplayer / Settings; Single player card with member cards and Start feud; Multiplayer card with Host / Join; team-select lobby with Copy, seat cards, bots switch, cross-family empty/bot seats (`LobbyState` v6); nothing of the match behind menus. `lobby_test` 154 -> 186. Frames in `autobuild/frames/pt8_4/`, one redo. See PROGRESS.md.)* (replaces PT6-14's buttons). The title screen has **Single player**,
  **Multiplayer** and **Settings**, with How to play, Credits and Quit as small links. Remove "Start a raid"
  and "Start a feud" as separate buttons. **Single player** opens one clean setup screen: your name, both
  family names, character pick as four clickable cards showing each member, team size, and a big **"Start
  feud"** button. **Multiplayer** opens **Host** or **Join**. **Host** opens a team-select lobby like
  commercial games: the code at the top with a Copy button, two family columns side by side, each with its
  name box and four seat cards (click a seat to take that member; bots and empty seats shown), a **"Fill
  empty seats with bots"** switch, and "Start feud" for the host. **Join**: one code box and Join. Seat
  choices and family names are sent to every player (as the lobby does today); keep the net smoke test
  passing and add a table test for seat taking (taken seat, swap, bot fill). Words from `words.cfg`.
  **Nothing from the match HUD may show behind any menu or lobby screen.** **Frames allowed: title, single
  player setup, host lobby, join; one set at the end, at most one redo.**
- [x] **PT8-5 Debug text.** *(Done 2026-12-05: `MatchStatus.hint_text`: no hint text with F1 off in any build, except a guest's connecting line; team-tell and code-copied banners gone unless F1; error banners stay. `match_status_test` 188 -> 202. See PROGRESS.md.)* The "HOSTING code ... tick ... [F1] debug HUD" line overlaps the score bar in
  matches. Hide all debug text unless F1 is pressed, in every build (debug runs and the exported game).
  Table test of when it shows. No frames.
- [x] **PT9-4 Lineup gestures and son's hair.** *(Done 2026-12-05: dad reaches, mom hands on hips, son raises his right hand, daughter shrugs (`FamilyLineup.arm_targets`, bone aims, REVIEW); both families gesture in raid 1's wide shot, the own family again in its close shot (`gesture_into`); boys' hair a low, flat, uneven strip, 5 / 4 cm (rebaked), strip head icon follows. `match_status_test` 202 -> 241. Frames in `autobuild/frames/pt9_4/` (one set, one redo, plus one extra set because the redo ran on un-imported meshes). See PROGRESS.md.)* During the lineup only the dad gestures: every member must
  play its own idle gesture, offset in time (both families, in both lineup shots, PT7-4). The son's mohawk
  looks like a sharp blade: make it a short, chunky, slightly messy strip of hair (plain painted shapes in
  the figure material, colours in the theme; the PT7-5 strip head icon follows the new silhouette). Test
  that every member has a gesture playing during the lineup. **Frames allowed: one set at the end, at most
  one redo.**
- [x] **PT9-5 Catching as the daughter.** *(Done 2026-12-05: the sim never reads the member; `capture_system_test` 95 -> 241 (16 pairs alike). Camera unchanged, measured: the daughter's view hides a standing target less than the dad's; a crouched target hides behind any own body; 80 vs 100 look alike for everyone. REDOs: son's wave out to the side, clean sweatband. Frames in `autobuild/frames/pt9_5/`, one redo (moved to open ground). See PROGRESS.md.)* The user found busting harder as the daughter. Table test of a
  seize by each of the four members against each member at the same distances (in the sim, deterministic).
  The capture reach is checked at a fixed chest height, so check it for the smallest bodies (younger
  members, crouched targets). Fix any difference so every member catches equally (numbers in content
  data), and check the daughter's camera height doesn't make targets look further away than they are (camera
  height / pitch / FOV per member vs the reach). Say in `PROGRESS.md` what differed. **Frames allowed for
  the camera check only: one set at the end, at most one redo.**
- [x] **PT9-6 Real cars and street.** *(Done 2026-12-05: Kenney Car Kit sedan / van / SUV parked on both streets (two at the far kerb, one near side), the hatchback joins them in the menu's passing car, painted from `ArtTheme.car_colours` (REVIEW); street furniture: two lamps, a mailbox, two wheelie bins, a hydrant (built in code, the packs have none that scale) and a Kenney street sign; all merged into one `street` mesh (2 surfaces). `import_asset.gd --colormap` splits Kenney's palette-textured models by swatch. Approach view +4 draws. Frames in `autobuild/frames/pt9_6/` (one set, one redo); the final window mapping is unseen. See PROGRESS.md.)* The cars are boxes. Replace them with CC0 cars (Kenney Car Kit or
  similar) and add a few street props (Kenney City Kit Suburban or similar). Art never feeds collision or the
  sim; stay inside the P1-1 budgets. Log in `ASSETS.md` and `CREDITS.md`. If an asset can't be fetched, put
  the exact download link and the folder to put it in into `BLOCKED.md` for the user and carry on with the
  rest. **Frames allowed: one set at the end, at most one redo.**

## Playtest 10 (user, 2026-12-05): do these next, in this order

Written from the user's ninth playtest (with screenshots). Order: PT10-1 to PT10-11 as listed. Weekly usage
was at 75% when this was written, so **PT10-1 to PT10-7 come first**: they are the fixes and the multiplayer
walkthrough. Planner and workers are Opus. **Each task is checked as written: never tick a task the user would
still see broken.** Frames: only PT10-5, PT10-6, PT10-7, PT10-8, PT10-9, PT10-10 and PT10-11 may capture them,
one set at the end and at most one redo (`PROMPT.md`). PT10-7's set is one frame per screen for both
instances, and PT10-9's is its comparison sheet. Every other task is checked by tests and numbers, with the
full `verify.mjs` once at the end. **Character pick (2026-12-06): keep the current figures**, so PT10-10 improves them
and PT10-11 uses them (both reopened).

- [x] **PT10-1 Crouch bugs.** *(Done 2026-12-05: stand-up pushes out from a wall/fence beside the body (REVIEW); crouch intent cleared on phase change, round reset and body switch; bots crouch only under Low catch to catch a crouched target (REVIEW). (a) no member-specific cause found: every slot crouches in the sim, every member's crouch pose drops it to ~46 % height. See PROGRESS.md.)* (a) As the daughter the user cannot crouch at all. (b) Crouching right next to
  the boundary fence and letting go of Shift leaves the player stuck low until they back away: the stand-up
  headroom check is blocked by the fence cap or a wall. Stand up whenever the drawn body fits, and never test
  headroom against things beside the body. (c) The daughter bot moves crouched most of the time. Find out if
  that is bot logic or a bug, and make bots crouch only when the active Crouch rule (PT6-5) makes it useful.
  Say in `PROGRESS.md` what each cause was. Deterministic; table tests for each member (crouch allowed, stand
  up beside the fence and a wall, bot crouch choice under both rules). No frames.
- [x] **PT10-2 Low catch logic.** *(Done 2026-12-05: the rule was already right; the table now also has bot captor/target rows (same answers); label is "CROUCHED · SAFE FROM STANDERS" in words.cfg, words.gd, rules.txt and HOW_TO_PLAY.md. See PROGRESS.md.)* Confirm by a table test that under Low catch a crouched player can be
  seized by a crouched defender and not by a standing one (bots and players alike). Fix it if not. Change
  the HUD label from "CROUCHED · PROTECTED" to **"CROUCHED · SAFE FROM STANDERS"**, through `words.cfg`. No
  frames.
- [x] **PT10-3 Controls: E only.** *(Done 2026-12-05: `CaptureSystem.contextual_verb` picks free or seize for E (free wins); R / pad Y removed from bindings and settings, old saves load; rules text names E. See PROGRESS.md.)* Today E seizes and R frees jailed teammates. Make **E** seize or free
  depending on context (a stated rule for when both are possible, in `PROGRESS.md`). Remove R from the
  bindings, settings, controls help, the Rules page and `HOW_TO_PLAY.md`. Bots unchanged. Table test of the
  context choice. No frames.
- [x] **PT10-4 Standing on props.** *(Done 2026-12-06: one reach rule `CaptureSystem.within_reach`: flat within `capture_reach_up` 130 of height, wall test at the higher chest; bots go to the floor beside the prop (`NavGraph.foot_spot_near`), lean in and seize at full reach. `capture_system_test` 256 -> 274, `bot_director_test` 74 -> 87 (a live bot seizes a raider on each yard table). See PROGRESS.md.)* A player standing on an outside table or box in the other family's yard
  is never caught, because bots cannot get up there. Let a defender standing next to a prop seize a player on
  it if within reach, with the height included in the reach. Bots route to the prop's side. Deterministic,
  numbers in content data. Table test (player on a table, defender beside it, in and out of reach), then
  `verify.mjs`. No frames.
- [x] **PT10-5 Lineup blank before raids 2 and 3.** *(Done 2026-12-06: the lineup is skipped after raid 1 (`FamilyLineup.kind_for`); raids 2 and 3 count down in the live chase view under the existing "RAID N" headline; at every countdown the chase camera snaps onto the body and turns toward the other house (it was pressed into the own house wall). `--start-raid=N` debug jump. `family_names_test` 97 -> 106. Frames in `autobuild/frames/pt10_5/`, one redo. See PROGRESS.md.)* The lineup screen shows a dark blank background with only
  labels. Either the camera shows the families as in raid 1, or the lineup is skipped after raid 1 and a short
  **"RAID N"** card shows over the live view. Say which in `PROGRESS.md`. Test what each raid's lineup draws.
  **Frames allowed: one set at the end (raid 2 and raid 3 starts), at most one redo.**
- [x] **PT10-6 Rug flicker.** *(Done 2026-12-06: the rug borders' tops were exactly the ground floor's drawn finish (base + 1.2). Every rug top is now 2.0 / 2.6 / 3.2 over the floor drawn under it, the edges reach below the floor, and the Kenney doormat is raised to match. `greybox_level_test` 40 -> 69 (all 28 rugs and mats, gap 2.0 each). Frames in `autobuild/frames/` (room_*, cam_kitchen_look_down), no redo. See PROGRESS.md.)* Area rugs and carpets flicker or merge with the floor (z-fighting). Lift them
  slightly or use a depth offset; check every room in both houses (a test listing every rug and its gap
  above the floor). Art never feeds collision. **Frames allowed: one set at the end, at most one redo.**
- [x] **PT10-7 Multiplayer walkthrough.** *(Done 2026-12-06: `node autobuild/mp_walkthrough.mjs` drives host + guest windows through the whole flow. Fixed: a same-PC guest took the host's seat; with bots on, a guest was seated in the host's family (bots counted); a guest that fell behind froze (prediction rebuilt per host tick, now once per frame). HOW_TO_PLAY "Playing online with a friend". Frames in `autobuild/slice/mp_walkthrough/`, no redo; the guest's raid-1 lineup was lost to warm-up on the shared laptop. See PROGRESS.md.)* The user has not played online yet. Run two instances of the game
  (host and guest) on this PC and go through the whole flow: Multiplayer > Host; Join with the code; both pick
  members and family names in the lobby; fill seats with bots; Start feud; lineup; raids; results; Another
  raid; Back to the street. Fix anything broken or confusing, and list what you fixed in `PROGRESS.md`. Save
  one frame per screen for both instances to `autobuild/slice/mp_walkthrough/`. Write the exact steps in
  `HOW_TO_PLAY.md` (how to host, how a friend joins, what each screen does). The net smoke test must still
  pass. **Frames allowed: one frame per screen for both instances, at most one redo of what looks wrong.**
- [x] **PT10-8 Receipt.** *(Done 2026-12-06: the "WINNER:" row is gone (stamp only); per family an MVP line ("MVP · Daughter - Bot", "3 busts · 1 rescue · 2 bundles moved") by the `[mvp]` points in `awards.cfg` (bust 2, rescue 2, bundle 1; new per-player `busts` stat); one line per raid ("Raid 1 · Kumar Family", "by 6 bundles"; a draw "Drawn / replayed"); family names capitalised per word (display only). The tally now sees every confirmed tick (`MatchLink.on_confirmed_tick`), so host and guest print the same MVP. `match_status_test` 241 -> 254, `family_names_test` 106 -> 109. Frames in `autobuild/frames/pt10_8/`, one redo. See PROGRESS.md.)* The winner appears twice (the stamp and the "WINNER:" line): keep only the stamp.
  Add a raid-by-raid tally (who won each raid and by how many bundles) and one MVP line per family (most busts,
  rescues or cash moved; the rule in content data). It must stay short and readable at 1600x900.
  **Capitalise the first letter of each family name everywhere** (players type lowercase). This replaces
  PT7-1 (b)'s "exactly as typed"; all-caps headlines stay all caps. Table test of the tally, the MVP pick and
  the capitalising. **Frames allowed: one set at the end, at most one redo.**
- [x] **PT10-9 Character art choice (the user decides).** *(Done 2026-12-06: `autobuild/slice/characters_compare.png` shows current vs A (Quaternius Ultimate Modular, modelled hair, family outfit) vs B (Kenney Mini Characters, chibi, own colours), front / 3-4 / 20 m. B's faces still show eyes on the sheet: the blank pass hit the back of the head; fixed in the tool, not re-rendered. The pick is asked in `BLOCKED.md`. See PROGRESS.md.)* The figures look blocky and crude, "like AI slop".
  Hair and accessories built from shapes clip: the daughter's bag straps pass through her chest, the mom's
  dress breaks, and the mohawk looks wrong. Build the family of four from the **Quaternius Ultimate Modular
  Men and Women** packs already in `autobuild/Incoming` (modelled hair, clothes, accessories), and one more
  CC0 option (**KayKit** or similar; if it can't be fetched, its exact link and folder go in `BLOCKED.md`).
  Keep the silly mannequin tone: blank or simple faces, distinct members (dad belly and comb-over, mom manager
  bob, son mohawk shaped like real hair, daughter pigtails). Render a comparison sheet to
  `autobuild/slice/characters_compare.png`: current vs option A vs option B, close and at 20 m. Log the packs
  in `ASSETS.md`. Do not swap the game's figures yet. Add a `BLOCKED.md` entry asking the user to pick (A, B
  or keep current), pointing to the sheet. **Frames allowed: the comparison sheet, at most one redo.**
- [x] **PT10-10 Improve the current characters** *(Done 2026-12-06: daughters' backpack straps cast on the body's own outline and skinned to it; mom's skirt weights eased across the legs; both boys' mohawk six uneven pointed spikes; carry on both palms turned up under the bundle's ends (`CARRY_HAND_LIFT` 3); strip head icon follows. No other proportion or colour change. Frames in `autobuild/frames/pt10_10/`, one redo (mohawk). See PROGRESS.md.)* (the user's pick, 2026-12-06: **keep current**). The
  user looked at `autobuild/slice/characters_compare.png` and finds the current in-game figures the best and
  funniest. Do **not** switch to the Quaternius Ultimate Modular or Kenney sets. Keep improving the current
  figures until they are the best they can look within today's constraints (same bodies and rig, the P1-1
  budgets, plain painted shapes in the figure material, colours in the theme, the deadpan mannequin tone).
  Fix what the user saw: accessories that clip (the daughter's bag straps through her chest; the mom's dress
  breaking), a mohawk that reads as real hair (short, chunky, slightly messy; PT9-4), and a natural two-handed
  overhead carry (the hands on top look unfinished). Then refine silhouettes, proportions, shading and
  details so each member reads clearly at close, 20 m and 40 m. The elder/younger variants follow the same
  idea, and the strip head icons (PT7-5) follow any hair change. Say in `PROGRESS.md` what changed per member.
  **Frames allowed: one lineup and one carry close-up at the end, at most one redo.**
- [x] **PT10-11 Ending redo.** *(Done 2026-12-06: losers sit on the pavement at the kerb outside their own railings, on boxes and their armchair, with a sofa and teddy bear, TV, floor lamp, plant, cart, bin fire and noodles (Kenney TV / bear / floor lamp added), under a SOLD board on a tall post in their front lawn; camera on the road. Winners' rain lands on the lawn and stays, never over the pool; stacks on the rim's top. Space only, after 3 s (`EndSequence.skips`). `match_status_test` 254 -> 260. Frames in `autobuild/frames/pt10_11/`, one redo; smoke puffs dropped after it (unseen). See PROGRESS.md.)* The end
  sequence is blocky and not cohesive. Losers sit on the kerb of the street with their belongings and a
  **"SOLD"** sign on their house; winners by the pool with cash bundles that never sink into the pool edge. Use
  the current characters as improved by PT10-10 (real animated figures, as in PT7-5) and better CC0 props (logged in `ASSETS.md`); one consistent look. Captions as in PT6-11
  / PT7-5. **Skippable only with Space, and only after 3 s.** Presentation only. **Frames allowed: one set at
  the end, at most one redo.**

## Playtest 11 (user, 2026-12-06): do these next, in this order

Written from the user's tenth playtest (with screenshots). Order: PT11-1 to PT11-7 as listed. Planner and
workers are Opus. **Each task is checked as written: never tick a task the user would still see broken.**
Frames: only PT11-1, PT11-2, PT11-3, PT11-4 and PT11-5 may capture them, one set at the end and at most one
redo (`PROMPT.md`). PT11-6 and PT11-7 are checked by tests and numbers, with the full `verify.mjs` once at
the end.

- [x] **PT11-1 Carry pose.** *(Done 2026-12-06: `CarryIK` solves both arms on each figure every frame while a `carry_*` clip plays; palms flat under the bundle's ends, fingers forward and in, clavicles left as the clip has them (≤ 10° raise only when out of reach); the bundle sits on the palms in play, in the end sequence and on capture stand-ins. The boys' mohawk tips sit inside the bundle (REVIEW). `carry_pose_test` 90 (6 members × idle / jog / crouch). Frames in `autobuild/frames/pt11_1/`, one redo; mom's thick bone-scaled upper arms still bulge at the shoulder. See PROGRESS.md.)* Holding cash overhead looks off for every member: the palms sit on the sides of
  the head instead of on top under the bundle, and the mom's shoulders look wrong (bunched up) while
  carrying. Make a natural two-handed overhead carry: palms flat under the bundle, elbows out, shoulders
  relaxed, the bundle resting on the hands just above the head, scaled per member (all six bodies, elder and
  younger). The same pose while walking, running and crouching (where carrying is allowed). Presentation only.
  Test the hand and bundle positions per member (palms under the bundle, bundle above the head top).
  **Frames allowed: one carry close-up per member, front and side, at the end; at most one redo.**
- [x] **PT11-2 Mom's dress.** *(Done 2026-12-06: the apron stays, as ONE clean sheet cast over the dress (skirt from above the knee to the waist, a step in to the bib up to the chest, straight sides, 0.8 cm out, 0.6 cm thick), each station skinned to the dress triangle right behind it; the dress itself is no longer repainted. Mom 4,823 triangles (apron 236 + straps 48). `tools/apron_probe.gd`: no dress corner in front of the apron in idle / walk / jog (was 7.7 cm mid-jog with nearest-point weights). Frames in `autobuild/frames/pt11_2/`, one redo; the final one-sheet step is unseen. See PROGRESS.md.)* The front panel of the dress looks broken: a white apron strip cuts through it.
  Make a clean dress, either with a proper apron (one clean shape that follows the body) or with no apron.
  Say which in `PROGRESS.md`. Both families, elder and younger variants alike. **Frames allowed: one set at
  the end, at most one redo.**
- [x] **PT11-3 Grass patches.** *(Done 2026-12-06: one cause for both: the lineup camera had Godot's default near plane 0.05, so the flat lawn-coloured ground box beat the textured lawn 0.3-0.6 above it (pale, flat, banded; under the green table only box + lot lawn, so a flat patch). Lineup camera near 10 like every other; lawn anisotropic; no two ground surfaces within 1.5 (ground-level yard patches dropped under the identical lot lawn, ground box drawn 3 down, horizon plane 1.5 down). Frames in `autobuild/frames/pt11_3/` (diag/ = before), no redo. See PROGRESS.md.)* (a) In the lineup shot with both families the lawn looks faded and shows
  horizontal lines (likely texture mipmaps, anisotropic filtering, or z-fighting with the yard overlay). (b)
  Under the green family's outdoor table the lawn is a flat faded green patch. Find each cause and say it in
  `PROGRESS.md`, fix both, and check every exterior camera (lineup, play, orbit / menu, end sequence). Stay
  inside the P1-1 budgets. **Frames allowed: one set at the end, at most one redo.**
- [x] **PT11-4 Ending animations.** *(Done 2026-12-06: winners `dance` / `carry_dance` (slowed jog on the spot, bundle on the palms, body turning) / `dance_seat` (raise the roof) / `dance_tub` (arms swung overhead, hips rolling); losers: the dad (slot 0, so every size has one) cries on his box, hands on his face, shoulders jerking; mom and the boy slump; the girl pokes at a noodle cup on her left palm. Library bodies plus IK arm poses made in `build_figure_anims.gd`. `match_status_test` 288. Frames in `autobuild/frames/pt11_4/`, no redo. See PROGRESS.md.)* (a) Every member of the winning family does a funny dance, like the dad's,
  and no two are the same; nobody just stands. (b) One member of the losing family cries (shaking shoulders,
  hands to the face); the others slump or poke at noodles. CC0 clips (Quaternius Universal Animation Library
  or similar) or poses made by IK, logged in `ASSETS.md`. Test that every member has a moving clip and the
  winners' four clips differ. Presentation only. **Frames allowed: one set at the end, at most one redo.**
- [x] **PT11-5 Ending captions.** *(Done 2026-12-06: 15 lines per group, the user's 24 kept word for word, 10 old ones that pass the worldwide rule kept, 17 new; `{family}` placeholder (`{name}` still works), built-in fallback 3 per group from the file. `match_status_test` 348: 15 per group, every line filled with a long name fits 2 lines of the 1280 px box (widest 2010 of 2304 px). Frames in `autobuild/frames/pt11_5/`, no redo. See PROGRESS.md.)* Replace all caption groups in the end-caption content file (PT6-11). The
  audience is worldwide: jokes must work in any country, with no local slang, no country-specific
  references, no real people, brands or shows, and no swearing. Humour style: the newly rich showing off,
  petty neighbour rivalry, family dynamics. Use these lines as the standard (keep `{family}`), write more at
  the same level until **each group has 15**, and cut anything weaker:
  - **Easy win:** "Dad leaves the price tags on everything now." / "The {family} bought a second fridge. Just
    to have one." / "The {family} built a taller fence. Then a second one, out of spite." / "The {family}
    renamed the dog 'Dividend'." / "Mom now answers the phone with 'Who's asking?'" / "The {family} hang the
    neighbours' cash on the fridge like a school drawing." / "The {family} wave at the neighbours from the
    car. With the windows up." / "Dad wears sunglasses indoors and keeps walking into things." / "The
    {family} bought the house next door just to leave the lights on." / "Grandma is now on the payroll. Her
    job is looking disappointed at the neighbours." / "The {family} hired a man to open doors that were
    already open." / "Mom has learned to say 'I don't look at prices' in four languages."
  - **Close win:** "The {family} won by one bundle and have had it framed." / "The {family} won by a nose.
    The nose is now insured."
  - **Big loss:** "The {family} are calling it minimalism." / "The kids lent Dad money from the piggy bank.
    They're charging interest." / "The {family} are now stealing Wi-Fi from the people who stole their
    money." / "Mom is selling Dad's car. Dad is still in it." / "The {family} told the relatives they're
    'travelling'. They are on the pavement." / "New house rule: one noodle each." / "Dad has three jobs now.
    All of them are this bin fire." / "The {family} have been unfollowed by the bank."
  - **Close loss:** "One bundle short. It was under the sofa the whole time." / "One bundle short. The
    {family} are blaming the son. The son is blaming the dog. They don't have a dog."

  Table test: 15 lines per group, every `{family}` filled, no line too long for the caption box at 1600x900.
  **Frames allowed: the end card with three captions (one set at the end, at most one redo).**
- [x] **PT11-6 Receipt order.** *(Done 2026-12-06, verify healthy: shop header (CASH GRAB, this machine's date and time, the raid count) → families (4 items, MVP) → raids → bold TOTAL per family (banked at each raid's end, summed) → "WINNER: <family>" last, barcode under it; stamp and band removed. `match_status_test` 351. No frames. See PROGRESS.md.)* Like a real bill, the total goes at the bottom. Order, top to bottom: the shop
  header (**CASH GRAB**, date and time, the raid count) → each family as line items (raids won, busts made,
  times busted, rescues, MVP) → the raid-by-raid tally → a bold **TOTAL** line per family (bundles across the
  feud) → at the very bottom **"WINNER: <family>"** as the final total line, with the barcode under it.
  Remove the stamp at the top, so the winner appears once, at the bottom (this replaces PT10-8's
  stamp-only choice). Same on every machine; fits at 1600x900. Table test of the line order. No frames.
- [x] **PT11-7 Lobby for hosts.** *(Done 2026-12-07: host move / swap / kick / lock (`Lobby.host_move`, `host_swap`, `kick`, `set_locked`; lock marks everyone picked), `LobbyState` v7, HELLO carries the typed name, TAG_KICK; Join box filled from a valid clipboard code, bad codes refused before launch, failures back on the Join card. `lobby_test` 187 -> 250. mp_walkthrough 0 failed on both ends. See PROGRESS.md.)* Players still click a seat to pick their member, but the host can also:
  click a player's card to **move** them to another seat or **swap** two players; **kick** a player from the
  lobby; **lock the teams** so seats stop changing. Joining: the Join box **fills in automatically** if a
  valid code is on the clipboard; the host sees each player's name **the moment they connect**; a **clear
  message** if the code is wrong or the host can't be reached. Every change is sent to every player (as the
  lobby does today). Table tests (move, swap, kick, lock, a seat change refused while locked, the clipboard
  code check), the net smoke test, and a two-instance run with `node autobuild/mp_walkthrough.mjs` (PT10-7)
  checked by its log and numbers, no frames. Update `HOW_TO_PLAY.md`.

## Playtest 12 (user, 2026-12-07): do these next, in this order

Written from the user's eleventh playtest (screenshots from several different matches). Order: PT12-1 to
PT12-3 as listed. Planner and workers are Opus. **Each task is checked as written: never tick a task the user
would still see broken.** Frames: only PT12-2 and PT12-3 may capture them, one set at the end and at most one
redo (`PROMPT.md`). PT12-1 is checked by tests and numbers, with the full `verify.mjs` once at the end.

- [x] **PT12-1 Ending captions overlap.** *(Done 2026-12-07: one caption per scene in one place, the same on every machine (`EndSequence.scene_at`); close/easy by the feud's bundle margin, `close_bundles_at_most = 4` (`MatchTally.total_banked`, shared with the receipt). `match_status_test` 351 -> 389. See PROGRESS.md.)* On the losing player's view, the winners' caption and the losers'
  own caption are drawn at the same time, overlapping, over the winners' scene. Show **one caption per
  scene, in the same screen position**: the winners' caption during the winners' scene, the losers' caption
  during the losers' scene, never both at once. Check that "close" vs "easy" (and "close loss" vs "big
  loss") is decided clearly, for example by total bundles across the feud, and log the rule in
  `DECISIONS.md`. Table test that each scene shows the right family and caption for both winners (team_a and
  team_b) and both viewers (a winner and a loser), and that no two captions are ever visible at once. No
  frames.
- [x] **PT12-2 Ending quality.** *(Done 2026-12-07: props from Kenney Furniture Kit in two tables (sofa + bear, armchair, boxes, TV, `trashcan` fire bin; two loungers, gold tub, two plants, two piles), the pool one code-built mesh; every role a UAL clip as authored (`dance`, `carry_dance`, `sit_talk` with a drink, `talk`; `cry` / `slump` / `noodles` with one held arm pose), no code sway; each shot a straight eased push-in (`EndSequence.push_in`). `match_status_test` 389 -> 750 (clearance, clips, camera). Frames in `autobuild/frames/pt12_2/`, one redo (pool colours, lower eye, 4v4); the pool still fills the bottom quarter, its coping reads pale and the tub is a plain gold block. See PROGRESS.md.)* It still looks blocky, patchy and broken, and the arm movements look
  unnatural: the props are boxes built in code and the arms are moved by code. Rebuild with **fewer, better
  props from free CC0 packs** (Kenney, Quaternius): a proper pool, loungers, sofa, boxes, bin. Use **real
  animation clips** for dancing, sitting, sipping and crying, from the existing Quaternius library or another
  CC0 source, not code-driven arm waving. **One well-framed camera shot per scene, with a slow push-in.**
  Nothing clipping: no cash sinking into the pool edge, no figures inside props (a test that checks the
  figures' and bundles' positions against the props' bounds). Keep PT12-1's one caption per scene, PT10-11's
  layout (losers on the kerb, SOLD sign; winners by the pool) and the Space-only skip after 3 s. Log the props
  and clips in `ASSETS.md` and `CREDITS.md`. Presentation only. **Frames allowed: one set at the end (both
  scenes), at most one redo.**
- [x] **PT12-3 Results screen as a printing bill** *(Done 2026-12-07: receipt on the right (CASH GRAB, date, one line per raid with the winner's bundles, a drawn raid "4–4", bold TOTALs, a red "WINNER · <FAMILY>" stamp at −10°, barcode), a stats card per family on the left (busts made, times busted, rescues, MVP); a pure timeline (`ResultsPanel.print_steps` / `state_at`): paper slides up, lines print with a till bell and count up, TOTALs count, the stamp thumps, the cards fade in; Space skips, the buttons take no focus until done. `match_status_test` 750 -> 761. Frames in `autobuild/frames/pt12_3/`, one redo (darker family ink). See PROGRESS.md.)* (replaces PT11-6's layout). **Right side, the receipt**,
  shows only: the shop header (CASH GRAB, date), then one line per raid ("Raid 1 · <family> … <bundles>"),
  then a TOTAL line per family, then a WINNER stamp. Animate it: the paper slides up; each raid line prints
  one at a time with its number counting up and a short till "ka-ching"; then the TOTAL lines count up; then a
  red WINNER stamp thumps down at an angle with a stamp sound. **Left side, a simple stats card per family**
  (busts made, times busted, rescues, MVP) that fades in after the stamp. **Space skips to the finished
  state.** Keep the receipt look (paper, zigzag edge, barcode). The same on every machine; fits at 1600x900.
  CC0 sounds, logged in `ASSETS.md` and `CREDITS.md`. Table test of the line order and the animation steps
  (and that Space lands on the finished state). **Frames allowed: the finished screen plus one mid-print
  frame, at the end; at most one redo.**

## Playtest 13 (user, 2026-12-09): do these next, in this order

Written from the user's twelfth playtest (screenshots and a terminal log). Order: PT13-1 to PT13-6 as listed.
Planner and workers are Opus. **Each task is checked as written: never tick a task the user would still see
broken.** Frames: only PT13-4 and PT13-5 may capture them, one set at the end and at most one redo
(`PROMPT.md`). Every other task is checked by tests, logs and numbers, with the full `verify.mjs` once at the
end. **Leave the receipt / results screen as it is (PT12-3) until after the multiplayer playtest**: no task
here changes it.

- [x] **PT13-1 Errors in the log.** *(Done 2026-12-09: `marks_hidden` was set one frame late (in `_render`, before the lineup and ending update), so each cut-away's first frame drew marks through the just-snapped chase camera; now set again after them, and `TeamTellOverlay.mark_points` skips any mark behind / within 1 m / 64 px off screen / under 1 px² / not finite. The 21 leaked objects were the sound warm-up's threaded-load tokens, never collected; `GameAudio._collect_warm` closes every request. `match_status_test` 774 -> 789. Lineup and lineup-to-ending (`--end-after=5`) runs: no polygon error, no leak. See PROGRESS.md.)* (a) "ERROR: Invalid polygon data, triangulation failed" from
  `team_tell_overlay.gd` `_draw_marks` (lines 266-267) during the lineup and the end sequence: the teammate
  triangle's corners blow up when the point is very close to the camera or off-screen. Skip a mark when the
  projected point is not finite, is off-screen by a margin, or the camera is within a minimum distance;
  never call `draw_colored_polygon` on a degenerate triangle. Hide teammate marks during the lineup and the
  end sequence. (b) "20 ObjectDB instances were leaked at exit": find them with `--verbose` and free them;
  say in `PROGRESS.md` what they were. Add a test so the overlay never draws a degenerate polygon (points
  behind, at and very near the camera, off-screen, NaN), and check that a solo run and a lineup-to-ending run
  exit with no polygon error and no leak warning. No frames.
- [x] **PT13-2 Audio.** *(Done 2026-12-09: the music is stepped every frame by a pure `GameAudio.music_step` (no Tween): a music screen always ends playing, unpaused, at full volume within one 1 s fade, whatever stopped or muted the player, and a paused one resumes where it was; `menu.ogg.import` loop=true too. Jingles follow the scene for every viewer (`EndSequence.jingle_between`): `lose` at the losers' scene, new `win_scene` (Kenney SAX07, 1.74 s, unheard, REVIEW) at the winners'. `music_rule_test` 7 -> 59, `match_status_test` 789 -> 801. See PROGRESS.md.)* (a) The background music stops for good after a few minutes: make every music stream
  loop, and make sure fades between menu, lobby, match and results can't leave the music stopped or at zero
  volume (a test that drives the fades through every switch, including quick back-to-back ones, and checks
  the music is playing at its set volume at the end). (b) The losers' scene plays its jingle, but the winners'
  scene that follows plays none: add a short, cocky, savage-funny **winners' jingle** (CC0, logged in
  `ASSETS.md` and `CREDITS.md`) that starts with the winners' scene. No frames.
- [x] **PT13-3 Match-start stutter.** *(Done 2026-12-09: every play frame over 33 ms was one bot route search (15-36 ms) inside a tick; the bots' next-tick drain now runs on a worker thread between ticks (REVIEW), same commands, `crew` reads wait for it, the collision memo is locked. Exe play 20 s: 5 frames over 33 ms -> 0, worst 38.1 -> 31.5 ms (10 s worst 20.3); debug 14 -> 0; guest arrival gap p99 60.5 -> 44.6 ms, keyframe snaps 0 cm. Left: a compile hitch in the lineup's first half second. See PROGRESS.md.)* The user still sees stutter or lag just after the lineup countdown (they
  ran the debug build from Godot). Measure **real frame times and network jitter for the first 20 s** in
  both the debug run and the exported exe (and a host + guest run for the jitter), list the worst spikes and
  their causes, and fix them: preload, warm shaders and animation trees during the lineup, spread bot route
  planning, avoid allocations on the first ticks. Report the **before / after numbers** in `PROGRESS.md`,
  and how much of what the user saw is only the debug build. No frames.
- [x] **PT13-4 Character finish.** *(Done 2026-12-09: necklines cut along one smooth ring (skin above, the zone's clothing paint below, V-necks filled); mom's apron dropped (REVIEW), one clean dress; grouped fingers built and compared in one frame, cruder than the mitten, so the mitten is kept with a rounded tapered tip (REVIEW). Six bodies 4,005-4,775 triangles; carry solve unchanged. Frames in `autobuild/frames/pt13_4/`, one redo. See PROGRESS.md.)* (a) The shirt collars show sharp peaks instead of a rounded neckline. (b)
  The mom's apron still breaks through the dress (after PT11-2): make the dress and apron clean (one clean
  shape, or drop the apron). (c) The palms are blocky with only a thumb: try simple fingers (two or three
  grouped fingers plus a thumb, still low-poly) and compare in one frame; keep them only if they look
  better, otherwise improve the mitten shape. Say which in `PROGRESS.md`. All six bodies; stay inside the
  P1-1 budgets; the carry (PT11-1) still looks right. **Frames allowed: one set at the end (collars, the
  mom's dress, the hands comparison), at most one redo.**
- [x] **PT13-5 Ending, wilder and funnier for adults** *(Done 2026-12-09: the eight roles move by a pure `EndSet.pose_at` and play library clips or keyed held poses: losers dad sobs and slurps from a noodle cup, mom pitches the sofa to a sedan that pulls up, daughter toasts one noodle on the bin fire, son (4v4) rides the SOLD board down the road; winners dad runs, dives and swims on the cash pile, mom jogs laps flinging bundles, daughter fires a cash cannon, son (4v4) skims bundles across the pool. `match_status_test` 801 -> 767 (old seat roles gone) with path clearance at 180/145 cm and 2v2-4v4. Frames in `autobuild/frames/pt13_5/`, one redo. Left: the parked sedan covers the sofa in the kerb scene's last second (REVIEW). See PROGRESS.md.)* (worldwide, no local references). The figures move
  around, not stuck in place. **Winners:** mom does victory laps around the pool flinging cash like feeding
  birds; dad belly-flops onto the cash pile and makes a "money angel"; son skims bundles across the pool like
  stones; daughter sprays everyone with a cash cannon. **Losers:** dad cries into a noodle cup, slurping
  between sobs (his current crying looks off); mom tries to sell the sofa to a passing car; son rides the
  SOLD sign like a sledge; daughter toasts a single noodle on the bin fire. Remove the mom running on the
  spot with a bundle. Real animation clips where possible (CC0, logged); nothing clipping (keep PT12-2's
  bounds test, extended to the moving paths). Keep one caption per scene (PT12-1), the shots with a slow
  push-in, the jingles (PT13-2) and the Space-only skip after 3 s. Presentation only. **Frames allowed: one
  set at the end (both scenes, a few moments each), at most one redo.**
- [x] **PT13-6 Every player, every device.** *(Done 2026-12-09: gameplay keys are physical positions (labels from the player's keyboard), Q throws beside RMB, one version string 0.1.0 on the title screen and in both presets (`lobby_test`), Low preset's render scale now reaches the match view (exe Low: play worst 23.3 ms in 20 s, 0 over 33), windows under 1600x900 fit the 2D layer and Retina draws at the screen scale (`layout_check.mjs`: 0 off-screen at 1366x768 to 2560x1440 and two Retina sizes; Settings ran off screen at 1366x768 before), builds no longer carry the editor plugin's autoloads. `PLAYTEST.md` has the results and a Mac checklist. `player_settings_test` 114 -> 145, `lobby_test` 250 -> 255. See PROGRESS.md.)* Check Windows and Mac players together and write the results
  in **`PLAYTEST.md`** (new file): what was checked on this PC, how, and the result; and, for what can only
  be checked on a real Mac, a short checklist for the user and their Mac friends. (a) Controls follow key
  **position**, not letters, so AZERTY and other layouts move with the same physical keys (Godot physical
  keycodes); a test of the bindings. (b) Mac trackpads: throw works with a two-finger click, and add a
  **keyboard alternative for throw** (for example Q; no clash with other keys). (c) The version check works
  between Windows and Mac builds (same version string from both presets; a test). (d) Low-end GPUs: the Low
  graphics preset still runs (measured here). (e) Window and fullscreen at common sizes (1366x768,
  1920x1080, 2560x1440, Mac Retina scaling) with the HUD readable, checked by layout numbers. Update the
  controls help, the Rules page if it lists keys, and `HOW_TO_PLAY.md`. Net smoke as normal. No frames.

## Playtest 14 (user, 2026-12-09): after the weekly usage reset, in this order

Written from the user's thirteenth playtest and an audit by the user's assistant; the code facts below were
checked against the code on 2026-12-09 (file:line as of then). Weekly usage was at 95% when this was
written: **these run after the weekly reset** (the user starts the loop). Order: PT14-1 to PT14-8, then the
Production audit section (PA-1 to PA-7). Planner and workers are Opus. **Each task is checked as written:
never tick a task the user would still see broken.** Frames: only PT14-3, PT14-4, PT14-6, PT14-7 and PA-1
may capture them, one set at the end and at most one redo (`PROMPT.md`). Every other task is checked by
tests and numbers, with the full `verify.mjs` once at the end. PT14-6 is the user's own receipt task: it
lifts the Playtest 13 receipt freeze.

- [x] **PT14-1 Random seed per match.** *(Done 2026-12-10: the seed rides in the StartMatch/Rematch command (seed 0 = no reseed, so every tool is unchanged) and restarts `world.rng`; the host rebuilds the bots from it (`BotCrew.reseed`); `LobbyState` v8 carries it for the debug HUD; `--seed=N` replays. The late-start bug was real: the guest sat in the lobby a tick behind until the next keyframe (up to 2 s); Start now goes out through `link.advance`. See PROGRESS.md.)* `greybox_main.gd` `_build_world()` (about line 1377) builds every
  world with `SimWorld.new(20260802)`. The bots' private random streams are hashed from that seed
  (`BotCrew.create(..., world.rng.state)` in `match_link.gd` about line 238, then `BotDirector.for_actor`), so
  bots make the same "random" choices every match and players learn their paths; a rematch keeps the same
  world and crew. The host (and solo) draws a **fresh random seed per match and per rematch** and sends it to
  guests with the match settings (today those travel in `LobbyState`, TAG_LOBBY, version 7, next to
  `title_seed`; bump the version). Deterministic within a match. Keep fixed seeds for tests and tools
  (`bot_match --seed=`, the net tools, `verify.mjs`'s bot-match twice-run and `symmetry_probe` "exact" gates
  must still pass) and add a `--seed=N` launch option for replays. While there, check a likely bug found by
  reading the code: `_begin_match()` steps StartMatch on the host world directly, outside
  `MatchLink.advance`, so guests already seated in a menu-hosted lobby only learn of the start from the next
  keyframe (up to 2 s late); fix it if real. Test: two matches with different seeds give different bot
  choices; the same seed still replays identically; a guest gets the seed and the start on time. No frames.
- [x] **PT14-2 Network smoothness.** *(Done 2026-12-10: the tick stream and guest input are unreliable on channel 1 with the last 4 ticks in every packet, stepped in tick order; lobby / seat / hello / kick / keyframes reliable on channel 0; a late keyframe is replayed forward. The own-body rubber band was late input, not loss: the host now reports how early each guest's input lands and the guest's prediction clock runs 2 ticks ahead of need (REVIEW). Counters `MatchLink.NetStats` (F1, `--frame-log`), `net_loopback --link`, `net_smoke --loss=`. 100 ms + 2 %: stalls 101 -> 22 of 900, own snaps 21 (max 82.5 cm) -> 0; 150 ms + 5 %: stalls 369 -> 53, own snaps 16 (max 278 cm) -> 0. See PROGRESS.md.)* Every message is sent RELIABLE on ENet channel 0
  (`session_transport.gd` defaults to RELIABLE; `enet_transport.gd` opens 2 channels and never uses channel
  1), including the per-tick command batches (TAG_COMMANDS, one tick per packet, no redundancy), so one lost
  packet stalls all later ticks (head-of-line blocking) and shows as stutter on real internet links. Guest
  input (TAG_INPUT) is also sent once, only when the intent changes. Send the per-tick batches and guest
  input **UNRELIABLE with redundancy** (each packet carries the last few ticks; the receiver drops
  duplicates and steps in tick order), and keep lobby / seat / hello / kick / keyframes **reliable on their
  own channel**. There are no runtime counters today: add them (stalls, corrections, rubber-band distance,
  prediction lead). Corrections are applied instantly today; smooth small ones if that is what makes the
  rubber-banding. Measure with `LinkConditions` (today used only by `net_loopback` and `transport_test`; the
  game's ENet path has no loss injection, so add it for the measurement or measure through `net_loopback`) at
  **100 ms + 2% loss and 150 ms + 5% loss, before and after**, and report the numbers in `PROGRESS.md`. Add a
  `net_smoke` case with loss. Also measure the Windows-vs-Mac float drift corrections (through the
  cross-CPU drift test in `prediction_test`, since no Mac is here) and report them. Fix the wrong line in
  `godot/ARCHITECTURE.md` that says `net_prediction` uses LinkConditions. No frames.
- [x] **PT14-3 Ending glitches.** *(Done 2026-12-10: a real dive (arc rising ~60, straight body pitching to face down, belly 0.5 cm on the bed's top layer, then the swim's arms swept as the money angel), measured with `tools/end_pose_probe.gd`; dad's lane and bed 60 back so the mom's flinging arm clears his swept arms; no resting cash on her lap; piles 1 cm / 0.5 cm apart, unturned; no post at 4v4, the son crouched on the board. Drawn-body tests, `match_status` 767 -> 778. On screen she still passes in front of him (REVIEW). See PROGRESS.md.)* Keep the jokes; fix paths, landings and props so nothing clips. (a) The
  dad's belly-flop floats sideways in mid-air instead of landing on the cash pile: today it is an upright
  tuck pose rotated 90° and slid along a nearly straight path; make a real dive that arcs up and lands on top
  of the pile, then the money angel. (b) The mom's victory laps run through the dad and props: in the set's
  own layout her lap misses them, so check the real placed scene (the lying dad's whole body, the yard's own
  objects, the cash rain) and route her clear. (c) Bundles in piles intersect: today each bundle gets a small
  random turn that makes neighbours overlap by 1-2 cm, and layers touch exactly. (d) The SOLD sign lies flat
  on the road with an empty signpost (at 4v4 the board is taken off the post on purpose): make the sledge
  read, e.g. the son sitting on the board and sliding or being dragged, with no empty post left behind.
  Extend the clearance tests from feet points to the drawn bodies (tipped / lying dad, arms), the dad's
  air path and pile contact, bundle-to-bundle overlap, and the mom's lap against everything in the placed
  scene. Presentation only. **Frames allowed: one set at the end (both scenes, a few moments each), at most
  one redo.**
- [x] **PT14-4 Characters.** *(Done 2026-12-10: the neckline's crossing triangles are refined and cut exactly on the ring, plus `--ring-grow=2` on the three shirts for the flecks under the collar; non-uniform theme nudges on bones with bones below them move into the mesh at load (`ArtTheme`, 5 % limit), so mom's arms no longer shear; REDOs: bed 5x4 right of the pool by the house corner, the son sits tipped back on the board, the daughter out of the camera's line to the dad. Bodies 4,315-4,971 triangles. See PROGRESS.md.)* (a) The shirt collars still show sharp peaks instead of a rounded neckline
  (after PT13-4). The neckline is baked into the bodies by the rerig tool, so fix it there and re-run it (the
  packs are in `autobuild/Incoming`). (b) The mom's arms and shoulders still look odd, in carry and idle. A
  likely cause found in the code: her theme gives `spine_03` and her upper arms non-uniform scales, which turn
  into a shear when the arms rotate (and the carry IK, `CarryIK`, notes her arm length changes when bent).
  Move her shape into the mesh or use uniform bone scales so the arms rotate cleanly; keep her silhouette and
  bob. All six bodies, inside the P1-1 budgets; the carry (PT11-1) still right. **Frames allowed: close-ups
  (collars on every body; the mom in idle and carry, front and side) at the end, at most one redo.**
- [x] **PT14-5 Winners' jingle.** *(Done 2026-12-11: the old SAX07 was the losers' own falling line (F-E-D#-D, D minor) on sax; the Kenney pack reuses its melodies by index. Now `jingles_SAX10`, 0.64 s: D-E-F#-G rising to the tonic, major, +5 semitones, centroid 1446 Hz vs the losers' 1189. Measured with the new `autobuild/jingle_features.mjs`; REVIEW. See PROGRESS.md.)* The current one (PT13-2) sounds like a losing theme. Replace it with a
  short, sarcastic, cocky **winning** jingle (CC0, logged in `ASSETS.md` and `CREDITS.md`); listen-check
  it against the losers' jingle by their musical features (major key, rising, bright) and say in
  `PROGRESS.md` why it reads as a win. No frames.
- [x] **PT14-6 Receipt like a real one, different every match.** *(Done 2026-12-11: `MatchTally.lifts_by_room` (first lift of a rival bundle per raid, by the lifter's room); per-family blocks (rooms, bail, fines, SUBTOTAL), one silly charge (`receipt_lines.cfg` [charges], 14), TOTALs, Change due: 0, Cashier: the winners' MVP, WINNER stamp, sign-off; number/charge/sign-off from the match seed. Print <= 7 s. `match_status_test` 778 -> 796. Frames: finished and mid-print, no redo. Layout REVIEW. See PROGRESS.md.)* Itemised lines from what actually happened,
  e.g. "Bundle lifted · master bedroom ×5", "Bail paid (rescues) ×3", "Fines (times busted) ×4"; one random
  silly charge from a content file ("Dad's sunglasses tax"); SUBTOTAL; TOTAL; "Change due: 0"; "Cashier:
  <MVP>"; a receipt number; then the WINNER stamp and a random sign-off line (content file). Keep the
  printing animation (PT12-3). Today the per-raid numbers are each family's score at raid end, and no room
  names exist: track where each bundle was lifted on the presentation side (`MatchTally`, the zone at pickup:
  bedroom_a/b, study_a/b...) and name the rooms in `words.cfg`. The same on every machine (random picks from
  the match seed); fits at 1600x900. Table test of the lines and the picks. **Frames allowed: the finished
  receipt plus one mid-print frame at the end, at most one redo.**
- [x] **PT14-7 Tab map icons.** *(Done 2026-12-11: `pointer()` returns the head kind, radius 6 / 7.5 px and a facing tick from the egg's edge; `_draw_pointer` draws `MatchHud.draw_head` in the family colour, then the tick, two-tone (charcoal on cream, your own cream on charcoal), 7 px. Frames: one set and one redo (the plain tick was lost in the hair). `match_status` 796 unchanged. See PROGRESS.md.)* The big map (`team_tell_overlay.gd`) still draws members as squares,
  diamonds, circles and triangles. Use the same head icons as the HUD family strip (`MatchHud.HEAD_SHAPES` /
  `draw_head`), in family colours, your own icon outlined, scaled for the map, with a small facing tick (the
  heads have no facing of their own). Update the pointer tests (`match_status_test.gd`). **Frames allowed:
  one set at the end, at most one redo.**
- [x] **PT14-8 Bot strategies and difficulty.** *(Done 2026-12-11: `TeamPlan` (rush, split, turtle, decoy, gate ambush) per bot family of 2+ bots, picked from a stream hashed from the match seed and team, roles as multipliers on the scorer's values plus posts; switches when behind by 2 or under 40 % of the raid left; a new steal route may go by another room up to 25 % longer (weighted random, no extra searches). Easy / Medium / Hard profiles (thinking only: reaction, mistakes, perception, coordination; Hard adds vault cover, rescue first, longer lead, memory of a human's ways in). Settings "Bots" row, lobby dropdown, `LobbyState` v10, default Medium. Table tests: bot_director 96 -> 122, lobby 263 -> 269, player_settings 145 -> 150. See PROGRESS.md.)* Today bots have no roles and no team plan: each
  `BotDirector` scores tasks with one shared `BotProfileDef`, always takes the shortest path, and sees every
  standing enemy. (a) Each match the bot family picks a **team plan** at random (rush; split, two raid two
  defend; turtle and counter; decoy; gate ambush) and **switches plan** when behind or late; varied routes
  chosen by weighted random (not always the shortest). The team-level layer fits at `BotCrew.drain` (the only
  cross-bot point, deterministic order); randomness only from seeded streams (PT14-1). (b) Settings and
  lobby: **Bot difficulty Easy / Medium / Hard**, the host's choice sent to all. No speed, reach or rule
  changes, only thinking: reaction delay, mistake rate, perception range, coordination. Hard: role
  assignment, vault cover, rescue priority, cut-off pursuit, adapting to a player's repeated routes. This
  overrides the "Backlog: bots" pause for these items. Check with short staged scenarios and `verify.mjs`
  only (the bot-match determinism and symmetry gates must pass); no long sweeps. No frames.

## Production audit (user's assistant, 2026-12-09): after PT14-8, in this order

- [x] **PA-1 Colour-blind option.** *(Done 2026-12-11: Settings "Colours: Standard / Colour-blind safe" (per machine, `[video] colours`, never sent; `--colour-palette=`); safe pair Okabe-Ito blue #0072B2 / orange #E69F00 (contrast 2.3:1, standard 1.3:1) swapped into the theme's colour dictionaries in place; diagonal hatch on team_b's HUD bar share, Tab map footprint, lobby stripe, name-box swatch and receipt chip. 2D updates live, 3D (outfits, doors, roofs, dressing) on the next match from the menu. Family names unchanged (REVIEW). `player_settings_test` 150 -> 173. Frames in `autobuild/frames/pa_1/`, no redo. See PROGRESS.md.)* Green vs orange-red families are hard for red-green colour-blind players
  (their brightness differs only about 1.3:1). Add a Settings option with a safe pair (for example blue vs
  orange) plus a pattern or shape tell. It is each player's own view (not sent to others). Several places
  build the colours once and keep them (the team-tell overlay, the lobby stripe, the family name box swatch,
  door paint and roofs, outfits, the wristband, derived tints in the HUD and ending): switching must update
  them all, live or on the next match (say which). Table test of the palette pick. **Frames allowed: one set
  at the end (lineup, HUD strip, Tab map, results in the safe pair), at most one redo.**
- [x] **PA-2 Error log.** *(Done 2026-12-11: `debug/file_logging/enable_file_logging=true` (Godot's rotating `user://logs/godot.log`, 5 files, in exports too); `ErrorLog` header first in `greybox_main._ready` (version, Godot, OS, CPU, GPU, renderer, window, locale, time, the `user://` log path, `unknown` when empty); Settings "Error log" row: Open log folder / Copy log (last 64 KB, cut at a line start; never in unattended runs); HOW_TO_PLAY "send the log". `player_settings` 173 -> 204. See PROGRESS.md.)* Godot already writes `user://logs/godot.log` (rotating, 5 files; on Windows
  `%APPDATA%\Godot\app_userdata\Cash Grab\logs`, on Mac `~/Library/Application Support/Godot/app_userdata/
  Cash Grab/logs`). Make sure exported builds keep it and that each run starts with a short header (game
  version, OS, GPU, renderer). Settings gets **"Open log folder"** and **"Copy log"**; `HOW_TO_PLAY.md` says
  how to send it. Test the header and the buttons' paths. No frames.
- [x] **PA-3 Host left, guest dropped, wrong version.** *(Done 2026-12-11: `close()` on every transport tells the other end first (ENet guest hears it in 0 ms, was ~30 s); a guest whose host left lands on the title "The host left."; a dropped guest's body stops (host sends `MoveCommand.stop`), everyone sees "<name> dropped. A bot takes over in 8 s" / "A bot took <name>'s place" / "<name> is back" from `LobbyState.seat_news`; `LobbyState` v11 seat flags (away / held), a held seat shows as a bot; HELLO carries protocol + version, mismatch -> `TAG_REFUSE` and "Different version: you have X, the host has Y". `lobby_test` 269 -> 297, `transport_test` 50 -> 52, net_lobby and `mp_walkthrough --host-leaves` checks. No frames. See PROGRESS.md.)* (a) When the host leaves (Esc > Leave, F10, Back to
  the street, lobby Cancel), the transport is destroyed without telling the guests, so they only notice
  after ENet's timeout (about 30 s): disconnect peers properly first, and show a clean **"The host left"**
  screen that returns everyone to the menu. (b) A guest dropping mid-match: today the body keeps walking on
  its last intent during the 8 s grace, nothing is announced, and the lobby still shows the seat as that
  human; stop the body, show a short notice, hand the seat to a bot after the grace, and show it as a bot.
  (c) A player on a different game version is told nothing today (only `LobbyState.VERSION` and the snapshot
  format exist): show a clear "different version" message on join. Tests with two instances
  (`mp_walkthrough.mjs` / `net_lobby`), checked by logs and numbers. No frames.
- [x] **PA-4 Split greybox_main.gd.** *(Done 2026-12-11: `game/greybox/` -> `game/match/`, `GameMain` (`game_main.gd/.tscn`), `MatchLevel` (`match_level.gd`), `match_level_test`; uids unchanged. `game_main.gd` 4,077 -> 1,429 lines, split into RefCounted helpers holding `main`: `MatchRender` 1,118, `CapturePosing` (game/debug) 589, `EndFlow` 471, `MenuFlow` 311, `MatchHudDriver` 257. No behaviour change: full verify healthy, bot match identical. No frames. See PROGRESS.md.)* It is 4,014 lines (the biggest blocks: rendering, about lines
  2589-3548; debug frame-capture posing, about 634-1208). Split it into match screen, HUD, menus / lobby UI,
  end sequence and debug-capture files, and rename "greybox" where it is now the real game (the folder
  `game/greybox/` with 30 files, `greybox_main.tscn` as the main scene, `greybox_level.gd`, the test
  `greybox_level_test.gd` and its key in `autobuild/test_baseline.json`, docs). No behaviour change. Work in
  steps that each keep every test passing; the full `verify.mjs` passes at the end (bot matches identical).
  No frames.
- [x] **PA-5 Controller and key remapping.** *(Done 2026-12-11: bindings are one int (key, or minus a mouse button); new rebindable `grab` (LMB) and `throw_alt` (RMB); clash and reserved keys refused, old binding kept, "Already used by ..." on the row 2 s; fixed Xbox-named pad layout in a read-only "Pad" column; single view reads keys + the last-used pad; Start pauses; d-pad / stick / A / B drive the menus (focus when the pad was used last); hot-plug event line; Stick sensitivity; F2 debug-only; help names bindings or pad buttons. `player_settings_test` 204 -> 287. See PROGRESS.md.)* Partly there today: rebindable physical keys and gamepads for
  split-screen seats. Finish it: a gamepad for **every** action, including menu navigation (focus), pause,
  and hot-plugging (`joy_connection_changed`); a key-rebind screen in Settings that refuses clashes (today
  two actions can share a key), covers the mouse buttons (grab/drop and throw are hard-wired today) and shows
  the pad buttons; stick sensitivity as a setting; saved. Gate the F2 split-screen key to debug builds. Table
  tests (clash refused, saved and reloaded, pad mapping). Update the controls help and `HOW_TO_PLAY.md`. No
  frames.
- [x] **PA-6 Automatic builds.** *(Done 2026-12-11: `.github/workflows/release.yml`, Windows runner, only on a `v*` tag (release with both files) or Run workflow (14-day artifact); Godot 4.7.1 + templates from `godot-builds`, `GODOT_BIN` set by the workflow; `verify.mjs --quick` then `build.mjs`; a tag must equal `v` + `config/version`. `build.mjs` fails at once with `CI` set and no Mac template. README "Making a release"; never run, first-run steps in `BLOCKED.md`. See PROGRESS.md.)* No CI exists. Add a GitHub Actions workflow that, **on a version tag
  (`v*`) and on a manual "Run workflow" button only** (not on every push: the loop pushes many times a day),
  downloads Godot 4.7.1 and its export templates, runs the tests (`verify.mjs --quick`: the perf gate and the
  render step need a real GPU), builds `CashGrab.exe` and `CashGrab-mac.zip` with `build.mjs`, and attaches
  both to a GitHub release. The scripts default `GODOT_BIN` to a `C:/Godot` path and `build.mjs` finds the Mac
  template through `APPDATA`: make both work on the runner (a Windows runner fits, since `build.mjs`
  smoke-runs the exe). Ad-hoc Mac signing needs no secret; the release uses `GITHUB_TOKEN` with
  `contents: write`. If it needs a secret or a repository setting from the user (for example Actions
  permissions, or minutes on a private repository), put exact steps in `BLOCKED.md`. Write in `HOW_TO_PLAY.md`
  (or the README) how to make a release in plain steps. No frames.
- [x] **PA-7 Practice mode.** *(Done 2026-12-11: a Practice button under Single player starts a solo 2v2 under `content/modes/practice.tres` (one 120 s raid), Easy bots and the step line for that match only; the line leads with "Practice 1:23 · ", a free-play line after the five steps; PRACTICE DONE for 2.5 s, then the title (no end sequence, results or rematch). Guide words, help and the controls strip in `words.cfg` (`guide_*`, a `_pad` version for step 1), step logic as static functions. `player_settings_test` 287 -> 329. `--practice` debug start. No frames. See PROGRESS.md.)* A **2-minute guided practice** against Easy bots (PT14-8), from the title
  screen, using the Hints text (the first-run guide, `first_run_guide.gd`: move, enter their side, grab,
  stash, wait). Move the guide's texts into `words.cfg` and word them for keyboard and gamepad (they mention
  the mouse buttons today). Table test of the steps and the timer. No frames.

## Playtest 15 (user, 2026-12-12): do these next, in this order

Written from the user's fourteenth playtest (the user played and picked from a list of improvements). The
code facts below were checked against the code on 2026-12-12 (file:line as of then): in depth for PT15-1,
PT15-2, PT15-10, PT15-11 and PT15-16, by spot checks for the others (the planner's brief reads the code for
those). Order: PT15-1 to PT15-17 as listed, except that Playtest 16 (multiplayer, PT16-1 to PT16-7) comes between
PT15-10 and PT15-11 (user, 2026-12-13). Planner and workers are Opus; no task is tagged with a worker
model. **Each task is checked as written: never tick a task the user would still see broken.** Frames: only
PT15-4, PT15-7, PT15-8, PT15-9, PT15-12, PT15-13, PT15-14, PT15-15 and PT15-17 may capture them, one set at
the end and at most one redo (`PROMPT.md`; in a before/after set the "before" half is shot before the first
change). Every other task is checked by tests and numbers, with the full `verify.mjs` once at the end. Where
a task asks for tests, add the checks to the existing test files and raise their counts in
`autobuild/test_baseline.json` (for PT15-1 and PT15-10 this overrides "never test audio" in
`godot/CLAUDE.md`).

**Assets:** CC0 first; another free licence only if it allows the files in a public repo; log every file in
`ASSETS.md` and `CREDITS.md`; nothing paid, nothing that needs an account login (if a source needs one,
write exact steps in `BLOCKED.md` and carry on; Freesound downloads need a login, so it is out). Stay inside
the P1-1 budgets on the GT 730M, High and Low presets. The characters stay as they are unless a task says
otherwise.

- [x] **PT15-1 Sound priority.** *(Done 2026-12-12: every `EVENTS` row has a class (key / step / minor / fixed); 12 voices shared by `GameAudio.pick_voice`: steps capped at 4 and dropped under -40 dB, the last 3 free voices kept for key / fixed, a key or fixed sound steals the oldest step, then the quietest minor; key / fixed never stolen. Seize thump and jail sound play once per bust from `MatchTally.take_captures()` (thump at the credited captor, or at the catch spot). `music_rule_test` 59 -> 83, `match_status_test` 796 -> 801. Not listened to. See PROGRESS.md.)* Busts are sometimes silent. `game/audio/game_audio.gd` has `POOL_SIZE` 8
  plain `AudioStreamPlayer`s (line 17) shared by `play()` (every world sound, about line 231) and
  `play_flat()` (cash, sting, tick, spotted, the jingles, the receipt's till and stamp, about line 255), and
  `_free_player()` (about line 400) returns null when all are busy, so the sound is dropped; with 6 to 8
  bodies running, footsteps fill the pool (a 0.25 s step every 120 cm at 540 cm/s: about 1.1 voices per
  runner). Give important sounds (seize, jailed, free, grab, cash, drop, throw, spotted, sting, tick)
  reserved voices; when none is free, steal the oldest or quietest footstep (`step`) or landing (`land`);
  cap footsteps at about 4 voices and skip any below about -40 dB (another body's step is -13 dB before
  fall-off and drops below -40 dB only past about 24 m of the 25 m range, so the cap does the real work).
  Give every `EVENTS` row a class so the others (`bundle_land`, the jingles, `till`, `stamp`) are placed
  too, the jingles and the receipt's sounds never stolen, and keep the voice records apart from the player
  nodes so PT15-10 can add pan. Also the seize thump (the `seize` event: `seize_thump.ogg` or
  `seize_cloth.ogg`) only plays when a catcher is found near the victim: `MatchRender._animate`
  (`game/match/match_render.gd` about lines 512-518) plays `jailed` at the victim, then `_act_nearest`
  (about line 642) takes the nearest free enemy within `INTERACT_REACH` 400 of the victim's previous-frame
  position, and `_act` (about line 667) plays `seize` only if there is one. Play it every time, for the
  catcher `MatchTally` credits (`_captor_of`, `game/match/match_tally.gd` about line 300, private and per
  tick today: add a read-only record of each capture with the victim, the credited captor or none, and the
  catch spot), or at the catch spot when nobody is credited; drive the thump and the jail sound from that
  one record so neither plays twice (keep the interact animation). Presentation only. Tests: a crowded 4v4
  moment of footsteps never blocks a bust (a pure voice-allocation function, in `tests/music_rule_test.gd`);
  every bust plays exactly one thump and one jail sound (`tests/match_status_test.gd`). No frames.
- [x] **PT15-2 Kid Swap and words.** *(Done 2026-12-12: every name, body and icon asks `ArtTheme.member_of` (the active Kid Swap: `TeamTell.active_kid_swap`, the match's while one is live); `member_for` is called only by it. The host's Kid Swap travels in `LobbyState` v12; a guest's F8 / Settings box change only its saved setting. "Another feud" in words.cfg and the docs. `match_status_test` 801 -> 829, `lobby_test` 297 -> 307, `player_settings_test` 329 -> 340. No frames. See PROGRESS.md.)* The user keeps Kid Swap and Identical + wristband (a challenge mode).
  Bug: bodies use `member_for(team, slot, kid_swap)` but names use `member_for(..., false)`, so with Kid
  Swap on a "Daughter" is drawn as the son. Facts from the code: `ArtTheme.member_for` is in
  `game/art/art_theme.gd` (about line 548); the shipped theme swaps only family B
  (`art/theme/default_theme.tres` about line 729), so the wrong names show on family B's slots 2 and 3 at
  3v3 and 4v4. The bodies, the lineup stand-ins, the ending's and the backdrop's figures, the HUD strip
  (`match_hud.gd` about line 276), the Tab map heads (`match_render.gd` about lines 398-413) and the event
  lines read this machine's `TeamTell.current().kid_swap`; these pass false: `FamilyLineup.slot_words`
  (`family_lineup.gd` about line 305; through `roster` it names the results, the receipt, the MVP card and
  the ending's winners line), the lineup labels (`game_main.gd` about line 901), the lobby and Play as head
  icons (`lobby_panel.gd` about line 439, `main_menu.gd` about line 501), and the lineup and backdrop
  gestures (`game_main.gd` about line 967, `menu_backdrop.gd` about line 117). Make one source of truth:
  everything that names, draws or icons a member asks the same function with the active Kid Swap value
  (lineup, lobby cards, Play as, HUD strip, Tab map, ending, receipt, menu backdrop). The ending's roles
  stay by slot (`end_set.gd`); only its names line is wrong. Kid Swap changes who a seat is, so it becomes a
  match setting: the host's choice is sent to every player (like the crouch rule), and its Settings note
  says "host's choice in multiplayer". It is presentation only (nothing in `sim/` or `net/` reads it), so
  carry it in `LobbyState` like `bot_difficulty` (`MatchLink.lobby_view`, `match_link.gd` about lines
  978-988), not in `GameModeDef` or any digest; `LobbyState.VERSION` 11 -> 12 (update its stale layout
  comment and `lobby_test`'s hand-built frames). Today it is per machine in `TeamTell`
  (`game/art/team_tell.gd`, saved in `user://settings.cfg` `[team_tell_2]`; also F8 at `game_main.gd` about
  line 1367 and the Settings grid): keep the saved key; on a guest, F8 and the Settings box change only the
  saved setting, never the match's value; back on the title a guest uses its own setting again. Identical +
  wristband stays a personal display option. Words: "Another raid" becomes "Another feud" (`words.cfg`
  `play_again`, about line 173, and the lowercase "another raid" in `way_on_host`, about line 84), and every
  doc that names the button (`HOW_TO_PLAY.md` about lines 104, 342, 397 and 402; `godot/PLAYTEST.md` about
  line 121). New `DECISIONS.md` rows replace the ones this changes (P2-4: the team tell is never synced;
  PT4-2 / PT4-3: names without kid swap; PT6-7: "Another raid"). Tests: names match bodies with Kid Swap on
  and off, solo and host + guest, including family B at 3v3 and 4v4 (`match_status_test`, `lobby_test`,
  `player_settings_test`). Later tasks (PT15-4, PT15-5, PT15-7, PT15-8, PT15-15) name members through this
  same function. No frames.
- [x] **PT15-3 Hide the HUD after the match.** *(Done 2026-12-13: one rule `MatchHudDriver.hud_hidden_after_match(phase, sequence, results_visible)` hides the bar, strips, chips, headline, event lines, guide, team-tell overlay and reach pip from the first MATCH_END frame through the sequence and receipt, back when the rematch leaves MATCH_END; `MatchHud.compact` removed; practice exempt. `match_status_test` 829 -> 840. No frames. See PROGRESS.md.)* The score bar, family strips and other HUD show through the
  end sequence and the receipt (`EndFlow`, `game/match/end_flow.gd`, hides none of it today). Hide all match
  HUD during the end sequence, the front page (PT15-15 adds it later: hide for the whole end flow so it is
  covered) and the receipt; bring it back for the next feud. Solo, host and guest. Checked by a test of the
  HUD's visibility through the end flow and the rematch. No frames.
- [x] **PT15-4 One-bill receipt.** *(Done 2026-12-13: `ResultsPanel.bill_rows`: one centred paper with CASH GRAB / date / No., a line per raid, a two-family table (Busts made, Rescues, Time in jail), TOTAL BUNDLES (= the raid scores summed), the stamp once, MVP (why under it), one record (`pick_record`: getaway / jail / dropped), sign-off, barcode; stats cards, rooms, bail, fines, charge, change and cashier gone. `MatchTally` adds jail ticks, dropped when busted, best getaway. `match_status_test` 840 -> 842 (cases rewritten). `layout_check --screens=results` 0 problems. Frames in `autobuild/frames/pt15_4/`, one redo. See PROGRESS.md.)* Replace the receipt and the stats cards on the left with ONE bill (both
  are in `game/match/results_panel.gd` today: the PT14-6 receipt and `stat_cards`). Each number appears once
  and the numbers add up. Contents: header (CASH GRAB, date, time, receipt No.); one line per raid ("Raid 1
  · <winner> 7 – 2"); a two-column table with the two family names as column heads and three rows: Busts
  made, Rescues, Time in jail (mm:ss, family total); TOTAL BUNDLES per family (must equal the sum of that
  family's raid scores); the WINNER stamp, once; two highlight lines: MVP (role, name and why) and one
  record that changes match to match, the most notable of: fastest getaway (grab to stash, seconds), longest
  stay in jail, most bundles dropped when busted (counted presentation-side from the confirmed world, as
  `MatchTally` does now; add there what it does not count yet); one short sign-off line from a content file
  (not the ending's caption); barcode. Remove the room lines, bail and fines, the random silly charge,
  "Change due" and "Cashier". Keep the printing animation (lines print, numbers count up, the stamp thumps).
  Names through PT15-2's function; the button stays "Another feud". Fits at 1366x768 and 1920x1080 without
  crowding (`autobuild/layout_check.mjs`). A table test of the bill's lines and that every total adds up.
  New `DECISIONS.md` rows replace the PT14-6 receipt rows. **Frames allowed: the finished bill at 1366x768
  and 1920x1080, at the end, at most one redo.**
- [x] **PT15-5 Ping.** In the lobby, each player's ping in ms next to their name (green under 80, yellow
  under 150, red above; bots show BOT). In multiplayer matches, a small connection dot near the timer with
  the ms on Tab, and a short notice when ping is over 200 ms or packets are being lost. Use ENet's
  round-trip time on the host and share it in the lobby state; guests measure their own to the host. Hidden
  in solo and practice. Nothing measures ping today (no round-trip reads in `net/` or `game/match/`); ENet
  gives it per peer (`ENetPacketPeer.get_statistic`: `PEER_ROUND_TRIP_TIME`, packet loss), and PT14-2's
  `MatchLink.NetStats` already counts stalls. A new `LobbyState` field bumps `VERSION` again (12 after
  PT15-2); check how often the lobby frame goes out so the ping refreshes (about once a second) without
  flooding. The in-process transport the tests use has no ENet peer: let it report a set value so tests can
  pin the colour bands and the notice rule. No frames.
- [x] **PT15-6 Transitions.** Screens cut instantly. Add quick fades (about 0.25 s) between title, setup,
  lobby, lineup, match, end sequence and results, and short open/close animations for pause and settings.
  Add a soft hover sound to buttons (Effects volume) and a clear focus highlight for controller navigation.
  Nothing may delay input or the match start (the fade draws over the screen; the match's start tick and
  clock never wait for it). Today buttons scale on hover (`game/match/ui_theme.gd` about line 413),
  `GameAudio` has a `ui` click on its own player (`game_audio.gd` about line 72), and PA-5 gave the menus
  pad focus. A test of the fade timing and that input passes during a fade; `layout_check.mjs` as usual. No
  frames.
- [x] **PT15-7 Jail.** *(Done 2026-12-13: in jail, LMB / pad RB cycles seat 0's camera own -> free teammates by id -> own (`MatchHudDriver.next_watch` / `watch_target`), snapping, back at once when freed; "Watching <who>  ·  [LMB] next" and "Help is coming: <who>" (nearest free teammate within 1500 cm flat, closing by > 10 cm, held 0.5 s; bots by distance only) under the JAILED chip. `match_status_test` 842 -> 869. Frames in `autobuild/frames/pt15_7/`, one redo; the help line is in no frame. See PROGRESS.md.)* (a) A jailed player can watch a free teammate: click (controller: a shoulder button;
  RB is throw, unused in jail) cycles the camera through free teammates and back to their own cell; the HUD
  says "Watching <name>"; it snaps back on release (when they are freed). (b) "Help is coming: <name>" when
  a free teammate is within about 15 m of that jail and getting closer (or a bot whose task is the rescue;
  check whether a guest can know a bot's task, and if not, the distance rule covers bots there).
  Presentation only; works for host and guests. The jailed camera today: `game/match/chase_camera.gd` (P4-4
  REDO). Names through PT15-2's function. **Frames allowed: one jailed view, at the end, at most one redo.**
- [x] **PT15-8 Emotes.** *(Done 2026-12-13: `EmoteCommand` through the sim (60-tick cooldown, not carrying, jail ok, ended by move / jump / seizure / its length; snapshot v6); hold T wheel or 1-4, pad D-pad; four IK arm clips (`emote_clap/shrug/point/rub`); a busted bot emotes in the pen ~1 in 3 by hash, bot match identical. Tests +40. Frames in `autobuild/frames/pt15_8/`, clap redone. Verify failed only on the 3v3 tick budget under load (old code measured the same). See PROGRESS.md.)* Four deadpan emotes: slow clap, shrug, point, money rub. Hold T (controller: D-pad)
  for a small wheel, or 1-4 while holding T; rebindable in Settings (PA-5's bindings in
  `game/match/player_settings.gd`, about line 44: T is free; 1 and 2 are debug-build variant switches in
  `game_main.gd`, about lines 1371-1381, which must not fire while T is held; check that the D-pad is free
  in matches). Visible to every player in multiplayer (sent like other player actions, no gameplay effect;
  bot matches stay deterministic, `verify.mjs`), at most one per 2 s, cancelled by moving; allowed in jail,
  not while carrying. Bots now and then do one after a bust (from their seeded streams). Real animation
  clips (the Quaternius library first: its Universal Animation Library [Standard] is already in use,
  `ASSETS.md`; CC0 only). **Frames allowed: one per emote, at the end, at most one redo.**
- [x] **PT15-9 Cash bundle model.** *(Done 2026-12-13: `godot/tools/build_cash.gd` (no Blender here) builds `cash.glb`: 6 rounded-corner note slabs, a little offset and turned, 2 top notes fanned / lifted at one end, a paper band, the seal; one green (the alternating greens were the stripes); 314 triangles, 44.2 x 17.1 x 25.6 cm (was 44.0 x 17.1 x 26.4), same 4 material names. Unmoved bundles are now drawn on the floor under their cash point (they hovered 20 cm, before this task too). Frames in `autobuild/frames/pt15_9/`, one redo. See PROGRESS.md.)* The bundle is a striped box. Make a proper low-poly bundle: a slightly
  uneven stack of notes with rounded edges, a paper band and a few fanned notes, in the cash green; same
  size and collision as now (the ending's `BUNDLE_SIZE` is 44 x 17.1 x 26.4 cm, `game/match/end_set.gd`
  about line 231, with its mesh from `EndFlow._end_bundle_mesh`, `end_flow.gd` about line 218; the sim's
  bundle size and collision do not change). Use it everywhere a bundle appears (vault, carry, throw, piles,
  ending), one shared mesh, inside the P1-1 budgets (the ending's piles draw many). **Frames allowed: a
  close-up and a carried bundle, at the end, at most one redo.**
- [x] **PT15-10 Sound direction.** *(Done 2026-12-13: `GameAudio.pan_of` (flat bearing from the body the camera follows, dotted with the camera's right, x `PAN_MAX` 0.8; 0 within 50 cm, ahead / behind, no listener); each of the 12 pool voices plays on its own runtime `VoiceN` bus with an `AudioEffectPanner`, sending to SFX / Footsteps / Music; own-body and flat sounds centred; fall-off unchanged. While watching from jail, the watched teammate is the centre. `music_rule_test` 83 -> 97. Not listened to. See PROGRESS.md.)* World sounds only get quieter with distance. Add left/right direction
  relative to where the camera looks (own body centred), so a thief can be heard on one side. Keep the
  current fall-off; a pure function for the pan, with tests; works with PT15-1's priorities. Facts: the
  pool's voices are plain `AudioStreamPlayer`s, which have no pan (`game_audio.gd` lines 10-11: 3D players
  were avoided because the seats live in SubViewports and the world is in centimetres), so pan through
  per-voice buses with `AudioEffectPanner` that send to the row's bus (SFX, Footsteps or Music, so the
  sliders still work), or through `AudioStreamPlayer2D`. Today the listener is seat 0's chase camera, 350 cm
  behind the body (`set_listener` from `MatchRender._render`, `match_render.gd` about line 232), with no
  facing; `ChaseCamera.forward()` and `right()` (`chase_camera.gd` about lines 235-239) give the yaw.
  Measure from the own body with the same formula; straight ahead and straight behind are centre (stereo has
  no front or back). While a jailed player watches a teammate (PT15-7), say which body the listener follows.
  Tests in `tests/music_rule_test.gd`: the left/right sign, centre, no listener. No frames.
## Playtest 16: multiplayer (user, 2026-12-13): after PT15-10, before PT15-11, in this order

Written from the user's first Windows + Mac test (the user hosted on Windows, a friend joined from a Mac
over Tailscale, on the build from before Playtest 15). Finish PT15-10 first, then PT16-1 to PT16-7 as
listed, then the rest of Playtest 15 (PT15-11 on, below). The code facts were found by quick lookups on
2026-12-13 (file:line as of then); the planner's brief reads the code again. Planner and workers are Opus;
no task is tagged with a worker model. **Each task is checked as written: never tick a task the user would
still see broken.** Frames: only PT16-3 and PT16-4 of these may capture them, one set at the end and at most
one redo (`PROMPT.md`). Every other task is checked by tests and numbers, with the full `verify.mjs` once at
the end. Where a task asks for tests, add the checks to the existing test files and raise their counts in
`autobuild/test_baseline.json`; PT16-7 is the one exception and gets its own test tool, because the user
asked for it. Stay inside the P1-1 budgets on the GT 730M, High and Low presets. The characters stay as they
are.

- [x] **PT16-1 Bots drive a guest's body.** *(Done 2026-12-13: cause confirmed: `_begin_match` and F3 filled with `_seated_actors()` (this machine's seats only). `BotCrew.reserved` (the lobby's human seats) is honoured by every `fill_lobby`; `MatchLink.fill_bots` is the one fill the game calls. `net_smoke` fails if a bot drives the guest. `bot_director_test` 122 -> 134 (all in that suite; lobby_test unchanged). No windowed two-instance run (PT16-7). See PROGRESS.md.)* The guest joined and took a seat; the host turned on "Fill empty
  seats with bots" and started; a bot drove the guest's body all match while the guest's inputs did nothing.
  With bots off the guest could play. Reproduce with two instances (host and guest on this PC), find the
  cause (look at `BotCrew.fill_lobby`, `crew.release`, seat changes after the bots filled, the guest's actor
  id in `frame_seat`), and fix: a seat with a human never has a bot, and a seat change releases any bot on
  the new seat. Tests. Likely cause, to confirm by the reproduction: `GameMain._begin_match` (`game_main.gd`
  about line 482) and the lobby's bots switch (about line 1487) call
  `link.crew.fill_lobby(world, _seated_actors(), ...)`, and `_seated_actors()` (about line 529) lists only
  THIS machine's `LocalPlayerInput` seats, so on the host every guest's seat counts as empty and gets a bot.
  `MatchLink._refill` (`match_link.gd` about line 1357) passes `lobby.human_actor_ids()`, which is right.
  `MatchLink._after_seats_moved` (about line 1334) already releases bots on human seats; check it also runs
  when a guest's seat changes after the fill. Make the rule hold in one place (a seat with a present human
  is never driven, whoever calls the fill), and check the guest's commands are applied to its own actor on
  the host. Tests in `tests/bot_director_test.gd` and `tests/lobby_test.gd`: a fill with a guest seated, a
  fill then a seat change, the bots switch turned on after a guest sat down.

- [x] **PT16-2 Empty seats and empty families.** *(Done 2026-12-13: the start / rematch command carries a roster and `MatchFlowSystem.keep_roster` removes every other actor in the sim (none sent when every seat has someone); Start refused for a family with nobody, bots off ("Each family needs at least one player: move someone or turn on bots.", host and guests, `LobbyState` v14); lineup, ending and receipt follow the bodies that exist; a late arrival is told, not seated on nothing. `lobby_test` 352 -> 371, `command_codec_test` 31 -> 33, `scoring_flow_test` 54 -> 56. No windowed run (PT16-7). See PROGRESS.md.)* With bots off a 4v4 spawned all 8 bodies and the empty ones
  stood frozen all match; it also started with both humans on one family and nobody on the other. With bots
  off, only seated players get bodies. "Start feud" is refused with a clear message when a family would have
  nobody ("Each family needs at least one player: move someone or turn on bots"). Tests. Facts: the match
  starts from `MatchLink.start_from_lobby` (`match_link.gd` about line 1290); `BotCrew.fill_lobby` already
  refuses to make an uneven match quietly (`declined_reason`, `bot_crew.gd` about line 75). Check everything
  that counts bodies or seats copes with fewer bodies than seats (scores, the receipt, the map's head icons,
  the ending's family line-up, jail and rescue, the bots' plans). The words go in `content/words.cfg`; the
  refusal shows in the lobby for the host, and a guest sees why the match has not started. Tests in
  `tests/lobby_test.gd`: bots off spawns only seated bodies; the start is refused for an empty family and
  allowed once someone moves or bots are on.

- [x] **PT16-3 Remove the yellow ball.** *(Done 2026-12-13: the ball and "REACHING..." are deleted with nothing in their place; a guest's own seize / free starts its `interact` reach on the press. Waiting actions clear when their tick passes (taken or refused), on a re-seat (`PredictedSession.reseat`) and at MATCH_END. `prediction_test` 60 -> 66. One guest chase frame: nothing yellow, no REACHING. See PROGRESS.md.)* On the guest a big yellow ball flashed over the guest's head all
  match. It is `main._reach_marker` (`match_render._show_reach`), a placeholder shown while an action waits
  for the host. Remove it; if feedback is needed, start the reach or grab animation at once instead. Check
  that `awaiting()` always clears. Frames allowed: one guest view. Facts: the ball is built in
  `match_render.gd` about lines 1055-1063 (a yellow pip, `_flat(Color(1.0, 0.85, 0.2))`), shown by
  `_show_reach` (about line 768) while `link.awaiting()` (`match_link.gd` about line 434, the guest
  session's `pending_actions()`) is not empty, and hidden in `menu_flow.gd` about line 251; the HUD's
  "REACHING..." line (`match_hud_driver.gd` about line 404) reads the same list, so make sure no player sees
  it. The ball showing ALL match means the guest's waiting list never emptied, probably because the bot
  (PT16-1) drove the body and the guest's actions were never answered; test that every waiting action clears
  once the host confirms or refuses it, after a seat change, and at the end of the match (in
  `tests/prediction_test.gd` or the session's existing test).

- [x] **PT16-4 Connecting screen.** *(Done 2026-12-14: a connecting card on the menu (title, code, busy dots, Cancel) over the menu backdrop, the match view hidden until seated; Cancel / Esc / B / F10 back to the Join card with the code; a failed join shows "Couldn't reach the host." and a check line (placeholder for PT16-5). Two frames. See PROGRESS.md.)* While a guest connects, the camera shows the empty world from under the
  ground, with "CONNECTING to the host... [F10] cancel" in debug text. Show a proper connecting card over
  the menu backdrop: "Connecting to the host...", the code, a Cancel button, and after about 10 s the clear
  "Couldn't reach the host" message with what to check. Frames allowed. Facts: the line is
  `match_hud_driver.gd` about line 403; the words "Couldn't reach the host..." already exist
  (`content/words.cfg` line 42, `join_unreachable`, also shown from `main_menu.gd` about line 144); the
  guest's wait before giving up is in `match_link.gd` about lines 34-45 (`_joining_since`; it cannot shorten
  the transport's own timeout, which also decides when a connected player is dropped). Keep the 3D view
  hidden until the guest has its seat (`link.is_ready()`), and show the menu backdrop (`menu_backdrop.gd`)
  behind the card. Cancel works with the mouse, Esc and the pad's B, and returns to the Join screen with the
  code still typed. The "what to check" text is PT16-5's. Frames: the connecting card and the "Couldn't
  reach the host" card.

- [x] **PT16-5 Joining a Mac host.** *(Done 2026-12-14: the picker already preferred 100.x and skipped IPv6; it is now a pure `NetworkAddress.best_of` with a strict IPv4 guard (four numbers 0-255, no `:` / `%`), so a Mac's list (IPv6 Tailscale, scoped link-local, utun, 169.254, garbage) picks the 100.x in any order. `transport_test` 52 -> 63. The unreachable card's two check lines name the one-way sharing; HOW_TO_PLAY "Which network" and "Hosting from a Mac" (Allow prompt, Firewall > Options, Advanced shows 100.x), godot/PLAYTEST.md and the Mac checklist. No frames. See PROGRESS.md.)* The user couldn't join when the Mac friend hosted. Tailscale machine
  sharing is one-way: a shared machine can receive connections but cannot start them, so whoever was shared
  TO can't be joined unless they share their machine back. Say this in `HOW_TO_PLAY.md` and in the "Couldn't
  reach the host" message. Also document the macOS "allow incoming connections" prompt for the host (System
  Settings > Network > Firewall > Options). Check the Mac's address picker picks the 100.x Tailscale
  address. Facts: Tailscale is explained in `HOW_TO_PLAY.md` about lines 62-69 and 136-137; the picker is
  `game/match/network_address.gd` (`_is_tailscale`, 100.64.0.0/10, from `IP.get_local_addresses()`). On a
  Mac the list also holds IPv6 Tailscale addresses (fd7a:115c:a1e0::/48), link-local addresses and other
  `utun` tunnels; add a test with a Mac-like list (`tests/transport_test.gd`; there is no network-address
  test yet). Keep the in-game message short (one or two lines: the code, the host still in the lobby, and
  "on Tailscale, the host's computer must be shared with you, or you must be on the same tailnet"); the full
  steps go in `HOW_TO_PLAY.md` and `godot/PLAYTEST.md`.

- [x] **PT16-6 Mac performance.** *(Done 2026-12-14: (a) measured: on Retina the 3D already renders at the screen's point count (2880x1800 at scale 2 -> 1440x900, the seat views are in the 2D layer's units), so no extra factor; (b) first-launch preset from the chip (Apple Medium, Intel / software Low, else High), only when no preset is saved; (c) "Show FPS" (no node when off) and "3D resolution" 50-100 % in Settings → Picture; (d) Mac-only "Renderer (next start)" OpenGL / ANGLE through a user override file (checked on Windows: ANGLE started); (e) PLAYTEST.md Mac speed report. `player_settings_test` 375 -> 428. No frames. See PROGRESS.md.)* The Mac friend's game lagged even in single player (probably integrated
  graphics on a Retina screen, about 4x the pixels). (a) On high-DPI screens render the 3D at a lower
  internal resolution by default (UI stays sharp); (b) on first launch pick the graphics preset from the
  graphics chip (integrated Intel or Apple: Medium or Low); (c) Settings: an FPS counter toggle and a 3D
  resolution slider; (d) a Graphics setting that switches the Mac renderer to Godot's ANGLE driver
  (`opengl3_angle`) on next start, so the Mac player can compare; (e) `PLAYTEST.md`: what a Mac player
  should report (Mac model, FPS on each preset and renderer). Facts: presets are `PlayerSettings.QUALITY`
  (`player_settings.gd` about lines 116-127; scale 1.0 / 1.0 / 0.75 for High / Medium / Low);
  `apply_render_scale` (about line 410) multiplies the preset's scale by `render_fit`, which
  `MatchHudDriver._apply_ui_scale` (`match_hud_driver.gd` about line 22) sets from the window size only, so
  a Retina screen renders at full pixel count today; `DisplayServer.screen_get_scale()` gives the screen's
  scale. The chip's name and vendor are already read in `error_log.gd` about line 97
  (`RenderingServer.get_video_adapter_name()` / `_vendor()`); make the pick a pure function with tests, used
  only when no settings file exists yet. There is no in-game FPS counter today (`game/debug/render_stats.gd`
  is debug only); it must cost nothing when off. Godot picks the rendering driver at start
  (`rendering/gl_compatibility/driver.macos` in `project.godot`, or `--rendering-driver opengl3_angle`), so
  save the choice and restart with it; show the setting on the Mac only, and say in the setting which driver
  is running now. Tests in `tests/player_settings_test.gd`: the saved values, the preset pick, the high-DPI
  scale. Check the GT 730M budgets are unchanged on Windows (the high-DPI scale is 1 there).

- [x] **PT16-7 A real multiplayer test.** *(Done 2026-12-14: `node autobuild/mp_cases.mjs` (+ `game/debug/net_case.gd`): headless host + guest over ENet, `--net-latency-ms` (new, debug only) 100 ms + 2 % loss, through the menu, lobby, Start, results, Another feud and leaving; each end's own body driven by a private bot brain (`GameMain.autopilot`). All eight cases ok, about 10 min, not in verify; table in `godot/PLAYTEST.md`. No game bug found; three harness faults fixed. See PROGRESS.md.)* PT10-7's walkthrough missed all of this. Make a repeatable
  two-instance test (host and guest on this PC through the real ENet transport, with the lag simulator at
  100 ms + 2% loss) that checks every human controls their own body, no bot ever drives a human's seat, no
  frozen bodies, and the match reaches the results, for: (1) opposite families, bots on; (2) same family,
  bots on; (3) opposite families, bots off; (4) same family, bots off: start refused; (5) the guest changes
  seat after the bots filled; (6) Another feud; (7) the guest leaves and rejoins; (8) the host leaves. Run
  it from `verify.mjs` (or its own script, if it is too slow for verify) and write the results in
  `PLAYTEST.md`. Facts: `verify.mjs` (about lines 172-182) runs `net_loopback` and `net_lobby` in one
  process and `net_smoke` as two headless processes over ENet on localhost (about 70 s, the tick hashes must
  agree); `game/debug/playtest_pilot.gd` drives two real windows through join, a match, a rematch and F10
  (PT10-7). The lag simulator, `net/link_conditions.gd`, only wraps `LoopbackTransport` today, so give
  `ENetTransport` the same conditions on its sends (opt-in, off in real play). "Controls their own body":
  each side sends scripted moves and the test checks its own actor followed them and that `crew.drives()`
  was false for every human's actor on every tick. A failing case names the case and the tick.

## Playtest 15, continued (user, 2026-12-12): after PT16-7, in this order

- [x] **PT15-11 Ambience.** *(Done 2026-12-14: `Ambience` (own players, own RNG, owned by GameAudio): wind bed outdoors, room tone indoors, the outdoors on an `AmbOutdoor` low-pass bus (20 kHz -> 800 Hz, -9 dB) inside; indoors = `zone_at` held 0.5 s, mixed over 1.5 s; far-off birds / dog / car one at a time every 12-30 s; match screen only. Birds and dog CC0 (OpenGameArt); wind, room tone and car generated (`tools/make_ambience.gd`). Levels by measurement, 18 dB+ under a default footstep (REVIEW). Settings "Background ambience" (on), `player_settings_test` 428 -> 434. No frames. See PROGRESS.md.)* Matches are silent apart from effects. Add a subtle, realistic background:
  outdoors light wind, distant birds, the odd far-off dog or car; indoors a quiet room tone with the
  outdoors muffled; crossfade as the listener goes in or out. Very low, never masking footsteps or busts; no
  music in matches. Settings: "Background ambience" on/off (on by default), on the Effects volume. CC0
  recordings (wind and room tone may be generated). Leave alternates in `content/ambience/candidates` for
  the user to try (not shipped: a `.gdignore` and an `exclude_filter` entry in both presets, like
  `content/music/candidates`). Facts: indoors or out comes from `SimWorld.zone_at(point)`
  (`sim/core/sim_world.gd` about line 298) and `ZoneDef.outdoor`; only `yard_a` and `yard_b` are outdoor,
  and the 30 cm gaps between room boxes (the doorways) read as yard, so hold the answer briefly or fade
  slowly enough that a doorway does not open the outdoors. The Effects slider drives the SFX bus
  (`godot/default_bus_layout.tres`: SFX, Music, Footsteps); a muffled outdoors needs a low-pass bus that
  sends to SFX. Ambience gets its own players, never PT15-1's pool. The setting is saved by `PlayerSettings`
  (`player_settings_test`); the Settings panel must still fit 900 px high
  (`layout_check.mjs --screens=settings`). Freesound needs a login (out): use OpenGameArt CC0 or generated
  sound, and if no CC0 dog, car or birds can be had without a login, write it in `BLOCKED.md`. Measuring the
  files' levels (`godot/tools/audio_probe.gd`, `decode_audio.gd`) is part of this task, not a banned probe.
  No frames.
- [x] **PT15-12 Realistic interior.** *(Done 2026-12-14: oak veneer (diffuse + normal) and linen normals on the shared furniture materials; bookcases -> Poly Haven display shelves with their own maps (`--keep-textures`), unmerged with their own LODs; Low drops normal maps; other pieces keep their Kenney shapes (no CC0 fit). Gates approach 272k / railing 259k triangles. See PROGRESS.md.)* Make the house interior look realistic (characters stay as they are).
  Replace flat-coloured low-poly furniture and appliances (the Kenney kit) with textured, realistic CC0
  models (Poly Haven and similar, as already used for the armchair and table: `ASSETS.md`, imported with
  `autobuild/fetch_polyhaven.mjs` and `tools/import_asset.gd`): consistent scale and materials, rooms
  dressed believably. Keep every collision shape, door and route so bots and players move as before
  (`verify.mjs`). Decimate and use LODs to stay in budget; Low may use simpler versions. **Frames allowed:
  one before/after set of every room (the "before" half shot before the first change), at most one redo.**
- [x] **PT15-13 Realistic exterior.** *(Done 2026-12-14: no CC0 tree or car model fits, so the shapes stay and the materials change: tree crowns are a dark leafy core plus 50 alpha-scissor beech-leaf spray cards each (ambientCG LeafSet024, composed by `tools/make_foliage.gd`); every hedge band wears a seamless beech-leaf tile; the lawn gets large dry / lush patches (detail layer); car bodies a clear-coat surface; pool water `water.gdshader`, tiled wall, paving coping; REDO: granite worktop (fixed), linen bed and herringbone dressing cloth (their weave still not visible). Approach 438 draws / 254,970 triangles. Frames in `autobuild/frames/pt15_13/`, one redo. See PROGRESS.md.)* The same outside (built in `game/art/exterior_builder.gd`): trees
  (today cartoon blobs), hedges, fences, cars (today the Kenney car kit), street furniture, ground variation
  and the pool, realistic CC0 models and textures matching the house. Keep collision and routes. **Frames
  allowed: one before/after set (the "before" half shot before the first change), at most one redo.**
- [x] **PT15-14 Lighting trial.** *(Done 2026-12-14: no bake (Forward+ crashes on the GT 730M; LightmapGI bakes only from the editor, on a saved scene). Settings > Lighting: Standard / Rich, default Rich (REVIEW). Rich = `RoomShading`: dark seams along the foot and top of every room wall and down inside corners, soft patches under indoor furniture, warm sun patches inside sun-facing openings, ambient x0.9; +2 draws, ~+3k triangles, kitchen GPU +0.1 ms; Low within budget. `player_settings_test` 434 -> 442. Sheet `autobuild/slice/lighting_compare.png`, frames in `autobuild/frames/pt15_14/`, one redo. See PROGRESS.md.)* Rooms look flat-lit. Try a "Rich" look: darker corners and contact shadows
  under furniture (fake ambient occlusion), patches of window light, and baked lighting (LightmapGI) if
  Godot can bake it on this PC and it renders in the Compatibility renderer (`project.godot`:
  `gl_compatibility`; the lights are set up in `game/match/world_backdrop.gd`). Put it behind a Settings
  choice "Lighting: Standard / Rich" so the user can compare and switch back; save a side-by-side image to
  `autobuild/slice/lighting_compare.png`; default to Rich only if it stays in budget (High and Low on the GT
  730M); log as REVIEW. If baking isn't possible here, keep the fake parts and say why in `PROGRESS.md`.
  **Frames allowed: one set at the end (the same views in Standard and Rich), at most one redo.**
- [x] **PT15-15 Ending redo (cuts and front page).** Rebuild the end sequence as quick sitcom-style cuts
  with fewer, clearer gags, then a newspaper front page. (1) Losers: two shots of about 2.5 s, each framed
  on one gag that reads in a still frame (keep dad crying into his noodles and the son toasting a noodle on
  the bin fire; replace gags that don't read: the SOLD-sign sledge looks like a fall, and the sofa sale to a
  half-visible car). (2) Winners: two shots of about 2.5 s (dad's money angel lying ON the cash pile, never
  floating; mom's victory laps; the kids' cash cannon by the pool). (3) The last winners' frame freezes and
  becomes the photo on a newspaper front page: masthead, date, the winners' caption as the headline, a photo
  caption naming who played, and a small "Classifieds" corner with the losers' caption; about 3 s, then the
  receipt. No captions over the shots any more (they move to the front page). Real models instead of shapes
  everywhere in the sequence: an animated fire (flipbook or particles) and smoke instead of cones and
  spheres (today `CylinderMesh` cones and `SphereMesh` puffs, `game/match/end_set.gd` about lines
  1161-1190), a proper cash cannon (leaf-blower style), a pool with a water shimmer, loungers and props in
  the realistic style of PT15-12 and PT15-13, the new bundle from PT15-9. A "Save picture" button on the
  front page saves a PNG to the player's Pictures/Cash Grab folder (Windows and Mac;
  `OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)`) and says where. Skippable with Space after 3 s, as now
  (`EndSequence.SKIP_AFTER`; today `LENGTH` 10 s with the scene cut at `SPLIT` 4 s,
  `game/match/end_sequence.gd` about line 66; the jingles follow the scenes through
  `EndSequence.jingle_between`, which PT15-16 retimes). Nothing clips (extend the end-shot clearance tests
  in `match_status_test`). Every team size works (2v2 has no children). Names through PT15-2's function. New
  `DECISIONS.md` rows replace the ending's earlier REVIEW rows (PT12-2, PT13-5, PT14-3, PT14-4) where they
  no longer apply. **Frames allowed: one per shot plus the front page, at the end, at most one redo.**
- [x] **PT15-16 Jingles and front-page sounds.** *(Done 2026-12-15: `godot/tools/make_jingles.gd` (run by `node autobuild/make_jingles.mjs`) synthesizes a plunger trombone "womp womp womp wommmp" (2.6 s), a kazoo-and-brass "ta-da-DAAA" with a trill (2.1 s; also `win`) and a shutter + press thunk for the front page (0.8 s), at the menu track's loud-part RMS (-26.3 dBFS), peaks -12 to -14 (effect -3.2); two alternates each in `art/audio/music/candidates/` (not exported). Unheard: REVIEW. Also PT15-15's REDO (money angel on his back, two-handed sob, noodle on the stick). See PROGRESS.md.)* The jingles are generic, not funny. The user's assistant
  picked: losers get a sad trombone "womp womp womp wommmp" (four falling notes, the last one wobbling);
  winners a short, cocky kazoo-and-brass "ta-da-DAAA" with a smug little trill; plus a camera shutter and a
  printing-press thunk when the front page appears. Make them from scratch with a small script (WAV, so
  there are no licence questions), level-matched to the other music, no clipping, 1.5 to 3 s each (the two
  jingles; the shutter and the thunk are short effects), timed to the cuts of PT15-15. Leave two alternates
  of each in `art/audio/music/candidates/` (not shipped: a `.gdignore` and the presets' exclude filter) and
  say in `HOW_TO_PLAY.md` how to swap one in by renaming (candidates use the shipped file's extension).
  Sessions cannot hear audio: check length, loudness and clipping by measurement
  (`autobuild/jingle_features.mjs`, `godot/tools/decode_audio.gd`; nothing records today's music loudness,
  so measure it first) and mark the choice REVIEW for the user's ears. Facts: today's jingles are Kenney
  OGGs in `godot/art/audio/music/` (`jingle_lose.ogg`, `jingle_winners.ogg`, `jingle_win.ogg`), played
  through the `GameAudio.EVENTS` rows `lose`, `win_scene` and `win` (`win` only when there is no end
  sequence: give it the new ta-da too, or say why not); the rows name `.ogg` paths (ship the WAVs and change
  the paths, or encode with `autobuild/encode_ogg.mjs`). These sounds are the user's explicit ask and
  override the "no meme audio" notes (D2, Playtest 2) for the ending only: log that in `DECISIONS.md`.
  Credit the new files as the project's own in `ASSETS.md` and `CREDITS.md`. No frames.
- [x] **PT15-17 App icon and splash.** *(Done 2026-12-15: `godot/art/icon/` (CG icon 16-1024 px, icon.ico, splash.png) drawn by `node autobuild/make_icon.mjs`; project.godot and both presets point at them; the built exe carries the icon, the Mac app an icns that is not the template's. See PROGRESS.md.)* The window title bar and the .exe still show the Godot logo, and the
  game opens on Godot's splash (`project.godot` has `config/icon="res://icon.svg"`, a file that does not
  exist, and no boot splash; both export presets have `application/icon=""`). Make a Cash Grab app icon (a
  cash bundle or the logo's "CG", readable at 16 px) as PNG, ICO (Windows exe and window) and the Mac app
  icon, and a boot splash with the logo on the brand background; set `project.godot` (`config/icon`, boot
  splash) and both export presets (`godot/export_presets.cfg`). Check in a build (`autobuild/build.mjs`)
  that the exe and the Mac app carry the icon. **Frames allowed: an icon sheet at 16, 32, 64 and 256 px, and
  the splash, at the end, at most one redo.**

## Playtest 17 (user, 2026-12-15): do these next, in this order

Written from the user's sixteenth playtest (the user played the new ending and described screenshots). The
code facts were found by quick lookups on 2026-12-15 (file:line as of then); the planner's brief reads the
code again. Order: PT17-1 to PT17-7 as listed. Planner and workers are Opus; no task is tagged with a worker
model. **The user wants the ending done properly: take as many sessions as each task needs (leave it `[~]`
with a note in `PROGRESS.md` and carry on next session), look at every shot's frame and fix what looks wrong
before ticking. Never tick a task the user would still see broken.** Frames: every PT17 task may capture
them, one set at the end plus up to two redo rounds (`PROMPT.md`); PT17-7 as stated there. Where a task asks
for tests, add the checks to the existing test files and raise their counts in
`autobuild/test_baseline.json`. Run the full `verify.mjs` once at the end of each task.

**Assets:** CC0 first, CC-BY with credit (for this playtest this widens D10's CC0-only rule; every CC-BY
file is credited in `CREDITS.md`); log every file in `ASSETS.md` and `CREDITS.md`; nothing paid, nothing
behind a login (if a source needs one, write exact steps in `BLOCKED.md` and carry on). **No melody, riff,
chord progression or sample copied from any real song or game.** No real currency, newspaper masthead or
brand. Stay inside the P1-1 budgets on the GT 730M, High and Low presets. The characters stay as they are
unless a task says otherwise.

- [x] **PT17-1 Stuck after the front page in fullscreen.** *(Done 2026-12-15: `FrontPage._ready` set full-rect anchors while in the tree, which keeps a zero rect via offsets of minus the start window, so the page was (window now - window at start): 320x180 after a 1600x900 -> fullscreen switch (small sheet, the backdrop as a black box, buttons off screen). Now anchors and offsets, layout from the viewport's visible rect again on every resize, `FrontPage.layout_for` pure; a held page continues after 30 s (`EndSequence.page_done`); Space / Enter / keypad Enter always continue. `match_status_test` 1044 -> 1069. Frames in `autobuild/frames/pt17_1/`, no redo; 2560x1440 by test only (the screen clamps the window). See PROGRESS.md.)* In fullscreen (1920x1080) the newspaper is drawn
  small on the left, a black box shows in the top-left corner, and "Save picture" and "Continue" never
  appear, so the game is stuck; in a smaller window it works. Find why the layout or viewport size differs
  in fullscreen (`front_page.gd` `_layout` uses `size` or `get_viewport_rect`; content scale; the PT16-6 3D
  resolution; the photo viewport) and fix it. Space and Enter always continue; if the page hasn't continued
  after 30 s, it continues by itself. Layout tests at 1366x768, 1600x900, 1920x1080 and 2560x1440, windowed
  and fullscreen, and at 2x (Retina) scale; frames at each. Facts: `FrontPage._layout` (`front_page.gd`
  about line 218) sizes the sheet with `paper_size(view)` (0.88 of the height at aspect 1.15, keeping
  `SIDE_ROOM` 250 px each side) and puts the buttons to the RIGHT of the sheet (about line 234), so a wrong
  `view` puts them off-screen; `MatchHudDriver._apply_ui_scale` (`match_hud_driver.gd` about line 22) sets
  the window's `content_scale_factor` from the screen scale and the window fit on every resize; PT16-6 added
  the high-DPI 3D scale. `EndSequence` (`end_sequence.gd`): the page shows for `PAGE_HOLD` 3 s, and moving
  the mouse or clicking on it holds the page (about lines 22 and 106); the 30 s limit applies even while
  held. Today only Space or a pad's A skips (about line 417); add Enter. Make `_layout` a pure function of
  the view size and scale so the tests can call it.

- [x] **PT17-2 Realistic cash.** *(Done 2026-12-15: a made-up "BANK OF THE FEUD" 100 note drawn by `godot/tools/make_cash_textures.gd` (`node autobuild/make_cash_textures.mjs`): `note.png` 512x320 (face + stacked-edge strip in one atlas, so the bundle stays two draws), `band.png` 256x64 (tan strap "100 x 100", red stamp). `build_cash.gd` gives the bundle UVs (same 314 triangles, 44.2 x 17.1 x 25.6, origin at the bottom) and fans the top notes' caps from the fold (a note used to show through the strap). Theme materials textured, mint gone; HUD note icon redrawn. Frames in `autobuild/frames/pt17_2/`. Left: faint bright dots along the slab joins at chase distance outdoors, there since PT15-9. See PROGRESS.md.)* The bundles are bright mint green and don't read as money. Redesign as a
  fictional banknote (no real currency): muted grey-green paper with a fine engraved pattern, an oval
  portrait of a blank-faced mannequin, "100" in the corners and "BANK OF THE FEUD"; stacks show the edges of
  individual notes, slightly uneven, with a tan paper band printed with the amount. Same size and collision.
  Use it everywhere (vaults, carried, thrown, piles, ending, front page, any HUD bundle). Frames: close-up,
  carried, a pile. Facts: the bundle is built by `godot/tools/build_cash.gd` into
  `res://art/models/cash.glb` (PT15-9; origin at the bottom centre, which `CarrySystem` relies on); its four
  material names (NotePale, NoteDeep, Band, Seal) are dressed by the theme (`ArtTheme.dress`, colours in
  `default_theme.tres`), which is where the mint green comes from. Make the note and band textures at build
  time (a tool writing PNGs; the engraving, portrait and lettering drawn in code or from CC0 sources) and
  keep them small enough for the budgets (mipmapped; the note's detail must not shimmer at a distance). The
  ending's bundles use `BUNDLE_SIZE` (`end_set.gd` about line 231) and `EndFlow._end_bundle_mesh`
  (`end_flow.gd` about line 218); find every other place a bundle or a cash icon is drawn (HUD, receipt,
  front page, menus) and switch it. The app icon (PT15-17) stays unless the user asks.

- [x] **PT17-3 Above the vaults.** *(Done 2026-12-15: one dressing atlas drawn by `godot/tools/make_portraits.gd` (`node autobuild/make_portraits.mjs`): both families' portraits from the real figures, gold / silver certificates, two clock faces, six landscapes from CC0 Poly Haven HDRIs. House A classic (gilt oval portrait, gilt certificate, gold cups, painted landscapes in moulded frames, roman clock), House B modern (box canvas print, silver certificate and cups, framed photos, bar clock) (`FurnitureDresser.house_of`, REVIEW). Banner, drapes and wall band gone; still two dressing draws a house. Frames in `autobuild/frames/pt17_3/`, no look redo. Left: curtains unchanged. See PROGRESS.md.)* Every vault has a code-built "banner" (cloth, emblem disc, fringe) over
  it; it looks ugly and fake. Replace the code-built wall dressing above and around the vaults, and any
  other code-built dressing that looks fake (art, clocks, curtains, shelves), with believable household
  objects. Each house gets the same set of objects in its own style so the two houses differ: e.g. above the
  bedroom vault a framed family portrait of the four blank-faced members (one house a classic gilt oval
  frame, the other a modern canvas print); in the study a trophy shelf or framed certificate (gold in one
  house, silver in the other). Real CC0 models or carefully made textures; nothing abstract. Frames: every
  vault room in both houses. Facts: the banner is `_banner` in `game/art/furniture_dresser.gd` (about line
  252: a gold rod, a cloth in the family's colour, an emblem disc, a fringe); the framed pictures there are
  code-built abstract designs (about line 178); PT15-12's realistic pieces live in
  `res://art/props/polyhaven/` and are NOT merged (each keeps its own LODs, about line 80). The family
  portraits: render the real family models (blank faces, as they are) to an image with a tool at build time
  and commit the PNG, one per house in its own frame style. Art never feeds collision or the sim.

- [x] **PT17-4 Winners' jingle.** *(Done 2026-12-15: `jingle_winners.ogg` is now (a), a synthesised G-funk stinger (92 BPM, G minor, swung beat, gliding sub, Rhodes stabs, whistle lead, one hit; 4.4 s); candidates `jingle_winners_gfunk_a/b/c.ogg` ((b) Rami99's CC0 "Piano hip hop tune", (c) omfgdude's CC0 "Lofi Hip Hop Loop" slowed, each one bar ending on our hit) and the old `jingle_winners_kazoo.ogg`, all at -26.3 dB loud-part RMS; listed in HOW_TO_PLAY.md. REDO from PT17-3: pleated curtains on rings, slim shelf brackets. See PROGRESS.md.)* The kazoo "ta-da" sounds average. The user wants something savage and
  cocky in the spirit of West Coast G-funk or a classic open-world crime-game theme, but entirely original.
  Make 3 candidates of 3 to 5 s: (a) a synthesized original G-funk swagger (slow heavy beat, sparse piano
  stabs, deep bass, a high gliding whistle-like synth lead); (b) and (c) edited from CC0 or CC-BY hip-hop
  loops (credited) into a stinger ending on a hit. Level-matched, no clipping. Use (a) by default; put all
  three in `art/audio/music/candidates/` and list them in `HOW_TO_PLAY.md` so the user can listen and pick;
  mark REVIEW. Keep the losers' sad trombone. Facts: the jingles are made by `godot/tools/make_jingles.gd`;
  today's files are `godot/art/audio/music/jingle_winners.ogg` (the kazoo), `jingle_lose.ogg` and
  `front_page.ogg`; `candidates/` already holds PT15-16's alternates (`jingle_winners_b.ogg`, `_c`, and the
  others), and `HOW_TO_PLAY.md` lists them (about line 498). Do not overwrite or delete those: give the new
  three new names (for example `jingle_winners_gfunk_a.ogg`, `_b`, `_c`). Check the level against the other
  jingles with `tools/decode_audio.gd` or `tools/audio_probe.gd`. Nothing in `candidates/` ships in the exe.
  No frames needed (audio).

- [x] **PT17-5 Ending shots.** *(Done 2026-12-16, three sessions: five shots (L-A 0-3, L-B 3-6, W-A 6-9, W-B 9-12, PHOTO 12-13, page at 13; `EndSequence.SHOTS` / `plan`), roles by slot (sob on a box with the "DAD - OFFERS" tag, yard sale with TV / lamp tags, piggy shake with one coin, noodle over the bin fire; money angel on his back, fan dance, gold tub with sunglasses, blower over the fence; the photo row with fans, flash and `photo_shutter.ogg`). Drop rule: roster by seats; a shot nobody is left in is dropped (2v2 page at 7 s). One stride rule `FigureAnimator.rate_for`. Cannon, laps, skim, slump, sulk, pool throw and cash rain removed. `match_status_test` 1069 -> 1107. Storyboard `autobuild/ENDING_STORYBOARD.md`, board `autobuild/slice/ending_board.png`, frames `autobuild/frames/pt17_5/`. Left for PT17-7: the coin is hard to spot in a still; the angel dad's feet hang a little past the pile. See PROGRESS.md.)* Rebuild the end sequence to this storyboard (about 14 s, Space skips after 3
  s). All members of both families appear, two per shot; every gag reads in a still frame; every motion runs
  at a natural speed (the mom's run played in slow motion: match every walk or run clip's playback to its
  ground speed, everywhere in the game); nothing clips; real props.

  1. Losers A (about 3 s): dad sobbing into a noodle cup on the kerb; mom running a yard sale: a table
     of their things with price tags (TV, lamp, and a tag on dad: "DAD - OFFERS").
  2. Losers B (about 3 s): the son toasting one noodle over the bin fire; the daughter shaking an
     empty piggy bank upside down until one coin falls out.
  3. Winners A (about 3 s): dad on his back on the cash pile doing a "money angel"; mom fanning
     herself with a fan of notes and doing a small smug dance.
  4. Winners B (about 3 s): the son with the leaf blower blowing notes over the fence into the losers'
     yard; the daughter lounging in the gold bathtub full of cash, in sunglasses. No cash cannon, no cash
     thrown into the pool.
  5. Photo (about 1 s): the winning family lines up in front of their house for a smug family photo,
     cash fanned; flash and shutter sound; this frame becomes the newspaper photo.

  Write the storyboard into `autobuild/ENDING_STORYBOARD.md` with one frame per shot in
     `autobuild/slice/ending_board.png`, for both families as winners and at 2v2, 3v3 and 4v4 (smaller
     families drop members by a fixed rule, written in the storyboard). Facts: the shots are
     `EndSequence.SHOTS` (`end_sequence.gd` about line 86: L1, L2, W1, W2 at 2.5 s each, the page at
     `PAGE_AT` 10 s, `SKIP_AFTER` 3 s); the sets, props and roles are in `end_set.gd` (about 1580 lines;
     `SQUALOR_ROLES` noodle_sob, slump, toast_noodle, sulk and `LUXURY_ROLES` money_angel, victory_laps,
     cash_cannon, skim, about lines 50-51; the cannon about line 153). In matches `FigureAnimator` sets each
     walk or jog clip's playback from its `stride_speed` so feet do not slide (`figure_animator.gd` about
     lines 15 and 114); the ending moves the mom at its own speed with `JOG_STRIDE` (`end_set.gd` about line
     108), which is where the slow motion comes from. Use one rule for every place a figure walks or runs
     (matches, the ending, the menu backdrop, the lobby line-up) and test it. Names and bodies follow PT15-2
     (`ArtTheme.member_for`, Kid Swap). The camera, flash and shutter sound are new; the shutter and the
     flash happen on the photo frame that the front page uses (PT17-6).

- [x] **PT17-6 Newspaper finish.** *(Done 2026-12-16: the sheet is laid out at 912x793 in its own SubViewport (stretched, so the type is rasterised at the drawn size), shown as a texture, re-rendered at 2400x2087 for "Save picture" (never the screen); spins in over 1 s (0.08 -> 1, two turns + tilt, ease-out) with `page_whoosh.ogg`; a worn red "RICH!" stamp lands on the photo's corner at 1.25 s with `page_stamp.ogg` and a 6 px shake; Classifieds carries a small photo of the losers' L-A shot; "Open folder" after a save; paper 0.85 of the height. Frames `autobuild/frames/pt17_6/`. See PROGRESS.md.)* After the photo, the newspaper spins in (rotating and zooming from small
  to large, about 1 s, with a whoosh; an original masthead, not any real paper's), lands filling about 85%
  of the screen height, then a big red rubber stamp thumps onto it ("RICH!") with a stamp sound and a tiny
  shake. Headline: the winners' caption; photo: the family photo from shot 5 at full resolution, large and
  sharp; the "Pictured:" line; the Classifieds corner gets a small photo of the losers on the kerb and the
  losers' caption. "Save picture" renders the page off-screen at high resolution (at least 2048 px wide),
  saves it to Pictures/Cash Grab and shows the path with an "Open folder" button; "Continue" goes on to the
  receipt. Frames: the page at three sizes, and the saved PNG. Facts: the page is `game/match/front_page.gd`
  (about 300 lines; `PAPER_HEIGHT_SHARE` 0.88, `TILT_DEG`; the words come from `content/words.cfg`); the
  winners' names under the photo come from `end_flow.gd` (about line 160). `save_picture` (about line 280)
  grabs the SCREEN (`get_viewport().get_texture().get_image()`) and crops the sheet out of it, so the saved
  picture is only as big as the sheet on screen; render the page into its own `SubViewport` at 2048 px wide
  or more instead. The folder is `picture_folder()` (about line 270, the system's Pictures folder); "Open
  folder" can use `OS.shell_show_in_file_manager`. The new sounds (whoosh, stamp) go through `GameAudio`
  like the others. Keep PT17-1's layout rules (buttons always on screen, Space and Enter, 30 s).

- [x] **PT17-7 Ending check, until clean.** *(Done 2026-12-16: three check rounds, the third clean (`autobuild/frames/pt17_7/r3/board_r3.png`); fixed: SOLD board cut off, winners peeking from behind the page, upside-down 100s, the angel dad floating; stuck-screen log check passes windowed and fullscreen. User note at the top of PROGRESS.md and in godot/PLAYTEST.md.)* Watch the whole ending (shots, photo, newspaper, receipt,
  buttons) with Green winning and with Orange winning, at 2v2, 3v3 and 4v4, Kid Swap on and off, windowed
  and fullscreen. List every problem in `PROGRESS.md` (clipping, floating, wrong speed, unreadable gag,
  missing member, text overflow, wrong names, stuck screen) and fix them; repeat until a round finds
  nothing, up to four rounds (anything left after that goes to the user as a list). Finish with a short note
  for the user on what to look at. Frames: one set per round (every shot, the photo, the page, the receipt
  and the buttons for each case above); a round's set may be taken again after its fixes. The note for the
  user goes at the top of `PROGRESS.md` and in `godot/PLAYTEST.md`.

## Playtest 18 + asset upgrade (user, 2026-12-16): do these next, in this order

Written from the user's seventeenth playtest and the user's asset upgrade. **Order: PT18-7 first (it needs
the downloaded files), then PT18-8, PT18-9 and PT18-10, then PT18-1 to PT18-6.** The tasks are listed below
in that order, because the loop takes the first open line. The task text is the user's; the "Plan notes"
under a task were added at the plan update (2026-12-16, quick lookups, file:line as of then) and the
planner's brief reads the code again. Planner and workers are Opus; no task is tagged with a worker model.
**Never tick a task the user would still see broken.**
**Pictures (the user, 2026-12-16):** only PT18-3, PT18-4, PT18-5, PT18-6 and PT18-8 may capture them: one set at
the end plus up to two redo rounds each (`PROMPT.md` says which views). For PT18-8, one picture per room in each
house, from the same camera spot in both houses (mirrored), so the user can compare them. Save each task's
final pictures in `autobuild/slice/pt18/<task id>/` (committed) and list every path in `PROGRESS.md`. Every
other PT18 task is checked by tests, numbers and the clip audit. Where a task needs tests, add the checks to the
existing test files and raise their counts in `autobuild/test_baseline.json`. **Refresh the class list
before each commit:** run Godot headless with `--import` on the project
(`"$GODOT_BIN" --headless --path godot --import`), so a new or renamed `class_name` is in
`godot/.godot/global_script_class_cache.cfg` before the commit (the user asked for this step; `PROMPT.md`
does not say it yet, so this line is the rule for PT18). Run the full `verify.mjs` once at the end of each
task.

**Assets:** CC0 first; CC-BY 4.0 with credit (the 10 Sketchfab models are CC-BY 4.0, the user's choice;
PT18-10 has the exact credit lines); log every file in `ASSETS.md`; nothing paid, nothing behind a login (if
a source needs one, write exact steps in `BLOCKED.md` and carry on). Stay inside the P1-1 budgets on the GT
730M, High and Low presets (PT18-9 measures it). The characters stay as they are.

- [x] **PT18-7 Import the new furniture models.** Free licences: CC0 needs no credit; CC-BY needs credit.
  (a) Find the 10 .glb files downloaded today in C:\Users\Jampa\Downloads (bed, wardrobe, kitchen set,
    fridge, toilet, bathtub, vanity sink, washing machine, TV, office chair). If any are missing, stop and
    tell me which ones. Otherwise move them into the project's asset folder, following the existing
    conventions in ASSETS.md and tools/import_asset.gd.
  (b) Fetch these Poly Haven models (CC0) at 1k textures with autobuild/fetch_polyhaven.mjs: sofa_02,
    mid_century_lounge_chair, modern_arm_chair_01, modern_coffee_table_01, modern_wooden_cabinet,
    modern_ceiling_lamp_01, ceiling_fan, throw_pillows_01, dining_table, dining_chair_02,
    bar_chair_round_01, metal_office_desk, desk_lamp_arm_01, steel_frame_shelves_01, drawer_cabinet,
    potted_plant_01, potted_plant_02, potted_plant_04, wall_clock, standing_picture_frame_01,
    street_lamp_01, exterior_aircon_unit, outdoor_table_chair_set_01, planter_box_01.
  (c) Import settings: textures no bigger than 1024, mipmaps on, compressed. Scale each model to
    real-world size, because Sketchfab scales vary (bed about 2.1 m long, fridge about 1.8 m tall, toilet
    about 0.75 m tall, and so on). Give each one simple box/convex collision, never trimesh.
  Plan notes: (a) all 10 files were found at the plan update (2026-12-16, 16:43 to 16:49):
    `poliform_bed.glb`, `modern_wooden_wardrobe.glb`, `kitchen_modern_set_3d_model.glb`,
    `french_door_refrigerator_-_stainless.glb`, `toilet.glb`, `bathtub.glb`,
    `legion_single_sink_bathroom_vanity__sink.glb`, `washing_machine.glb`, `tv.glb`,
    `office_chair_modern.glb` (0.02 to 5.3 MB each). Copies are already in `autobuild/Incoming/sketchfab/`
    (gitignored, the pipeline's step-1 folder): work from those copies and leave the Downloads folder alone
    (never delete anything). `tv.glb` is only 16 KB (3 meshes, no textures): a plain model, not a broken
    download; check it looks like a TV. The pipeline:
    `node autobuild/import_asset.mjs <source> --out=res://art/props/<name>.glb`
    (`godot/tools/import_asset.gd`, whole pipeline in `godot/art/README.md`; it bakes the scale into the
    vertices, 1 unit = 1 cm), one `ASSETS.md` row per file like the existing ones. (b)
    `fetch_polyhaven.mjs <slug> --res=1k` downloads into `autobuild/Incoming/` and checks every file's md5;
    if a slug does not exist on Poly Haven, use the nearest real one, say which in `PROGRESS.md`, and carry
    on. (c) Collision: the art never carries collision (`import_asset.gd` step 2, WORLD_AUTHORING §6); in
    this game furniture collides through the level's box blockers, which `godot/tools/build_house.gd` writes
    from the same table as the furniture. So "box/convex collision, never trimesh" means each piece's
    blocker is a box (or a few boxes) fitted to its real size in that table, never a trimesh and never
    inside the art file. Add a check that every imported piece is within 10% of its real-world size.

- [x] **PT18-8 Put the new models in both houses.** (Done 2026-12-16: fridge, dining table, dresser,
  open shelf, washers, lifted bed, wardrobe, desk, screen, office chair and the yard table set placed in both
  houses through the theme, same 301 blockers; no living room / bathroom exists, so those models are
  unplaced (REVIEW in DECISIONS); render gate raised a little after cuts; pictures in
  `autobuild/slice/pt18/PT18-8/`.) Replace the blocky Kenney furniture room by room:
  bedrooms, living room, kitchen, bathroom, laundry, study and the outside props. Keep both houses mirrored,
  so each family gets identical placement. The look is a rich, modern home; characters stay as they are.
  Keep these unchanged: vaults, jail, climbable props, hiding spots and paths. Any replacement must keep the
  same gameplay footprint and stay clear of doorways. The kitchen set may include wall panels, so fit or
  trim it to the room. If a model fails to import, keep the old piece and note it in STATUS.md.
  Plan notes: `autobuild/STATUS.md` is the loop's own heartbeat file, rewritten and committed alone by
    `status.mjs` on every status change, so a note there would be lost: write a failed import in
    `PROGRESS.md` and `BLOCKED.md` instead. The furniture table and the blockers are in
    `godot/tools/build_house.gd`; the furniture is drawn by `game/art/furniture_dresser.gd`, which keeps
    PT15-12's realistic pieces unmerged (about line 80), and the PT17-3 objects above the vaults stay. Same
    footprint means the same blocker boxes; the house tests (`tests/match_level_test.gd`) must pass
    unchanged apart from counts.

- [x] **PT18-9 Performance check on the GT 730M.** (Done 2026-12-17: Low leaves out the small decor
  and draws the realistic pieces at 0.4x LOD bias; Low after within 0.1-0.3 ms of before in every view, draws
  at or under before; High over the 9 ms GPU budget in the kitchens as it was before PT18-8; clip audit
  re-run is PT18-2's. Table in PROGRESS.md.) Measure FPS on the High and Low presets in the busiest
  room, before and after. Low must stay at or above the old FPS. If it drops: hide small props on Low, merge
  static meshes and share materials. Then re-run the PT18-2 clip audit.
  Plan notes: measure with `godot/tools/perf_probe.gd` against `autobuild/render_budget.json` and
    `autobuild/metrics_budget.json` (the P1-1 budgets); the "before" numbers must be taken before PT18-8's
    first change, so take them at the start of PT18-8 and write them in `PROGRESS.md`. The PT18-2 clip audit
    does not exist yet at this point (it comes later in the order): build it in PT18-2 and run it there over
    the new furniture; this task's re-run is done by PT18-2.

- [x] **PT18-10 Credits.** (Done 2026-12-17: `CREDITS.md` and its in-game copy list the 19 new Poly Haven
  models ("credited with thanks") and a "Models under CC BY 4.0" block with the 10 Sketchfab lines as given,
  plus what was changed; ASSETS rows point to it; the credits screen scrolls, layout check clean at 1366x768.)
  Add every new model to ASSETS.md and to the in-game credits screen. Poly Haven
  items are CC0: credit "Poly Haven" as a courtesy. The 10 Sketchfab models are CC-BY 4.0. Credit each
  exactly like this (title, author, link), with "Licensed under CC BY 4.0":
  1. "Poliform_Bed" by Alexis Ramos -
    https://sketchfab.com/3d-models/poliform-bed-16070c2e6faa405391ab7ada8bb0aed6
  2. "Modern Wooden Wardrobe" by M4nT1Core -
    https://sketchfab.com/3d-models/modern-wooden-wardrobe-aff452c30e724283ae2c4f17297e0ef7
  3. "Kitchen Modern Set 3D model" by OscarLomas3D -
    https://sketchfab.com/3d-models/kitchen-modern-set-3d-model-76550bb22a75422db2393573efd4f9d7
  4. "French Door Refrigerator - Stainless" by Smokahontas -
    https://sketchfab.com/3d-models/french-door-refrigerator-stainless-ebe62ed6dd9b446a9c9b7d7d6a8086e7
  5. "Toilet" by HippoStance - https://sketchfab.com/3d-models/toilet-132a8ee2af3a40d39d270fbed3d3666c
  6. "Bathtub" by 3ddominator -
    https://sketchfab.com/3d-models/bathtub-3350f81025974c53808a2efd2b31d4fd
  7. "Legion Single Sink Bathroom Vanity & Sink" by allenbranch -
    https://sketchfab.com/3d-models/legion-single-sink-bathroom-vanity-sink-750dfa5fab444c28baf30e063d2b56d3
  8. "Washing Machine" by sixpence -
    https://sketchfab.com/3d-models/washing-machine-4949ac257c7848c7a6c9149218ecfaae
  9. "TV" by CN Entertainment - https://sketchfab.com/3d-models/tv-1b7eff20a86b4cc692bc4222ac1ac252
  10. "Office Chair Modern" by thethieme -
    https://sketchfab.com/3d-models/office-chair-modern-675f34f7304e4d92812a41e9750539aa
  Plan notes: the credits screen is built in `game/match/main_menu.gd` (`show_credits` about line 200,
    `_build_credits` about line 754, from `CREDITS.md` through `credits_bbcode`); add the lines to
    `CREDITS.md` too. Check the credits screen still fits at 1366x768 with the new lines (it scrolls if
    needed).

- [x] **PT18-1 One naming rule everywhere.** (Done 2026-12-17: `FamilyLineup.player_text` is the one
  helper: "Sam" / "Sam (you)" / "Daughter (bot)", names capitalised per word; lineup, roster (MVP, records,
  jail HUD), newspaper, event lines (family-coloured), lobby cards, Kick, dropped/rejoined lines.
  `match_status_test` 1124 -> 1128. See PROGRESS.md.) A human shows as their name, plus " (you)" for the local
  player, e.g. "AJ" / "AJ (you)". A bot shows as role + "(bot)", e.g. "Daughter (bot)". Apply this to the
  lineup (FamilyLineup.player_text, which now gives "Daughter - aj (you)" / "Son - Bot"), the MVP line ("MVP
  - AJ (you)" / "MVP - Daughter (bot)"), the newspaper (now "Dad (Sam)"), the event feed
  (GameFeedback.member_words shows raw ids like "elder girl") and the scoreboard. Use one shared helper so
  they can't drift apart again.
  Plan notes: `FamilyLineup.player_text` is `family_lineup.gd` about line 262;
    `GameFeedback.member_words` is `game_feedback.gd` about line 114; the MVP row is `results_panel.gd`
    about line 512 (words `bill_mvp`, "MVP · %s"); the newspaper's "Pictured:" line is `front_page.gd` about
    line 564. Find every other place a player's name is shown (the HUD's score lines, the map's head icons,
    the lobby) and use the helper there too. Role words follow PT15-2 (`ArtTheme.member_for`, Kid Swap).
    Tests for the helper: human, human you, bot, Kid Swap on and off.

- [x] **PT18-2 Automated clipping audit.** (Done 2026-12-17: `node autobuild/clip_audit.mjs [--only=...]`,
  ~12 min, its own command. Fixed: bundles drawn out of walls, washers, table, curtains as valances over the
  walk-through windows, shelves off standable tops, safe trim, coat rack, body nudge. Last run: props 7,
  doors 0, bundles 14, bodies 36, lineup 0, ending 8 / 1 (PT18-3 / PT18-4's), each listed with its reason in
  PROGRESS.md.) Build autobuild/clip_audit.mjs plus a headless Godot tool that
  reports overlaps as a list of file, position and what hit what. It must check:
  - props against walls, floors and each other (every prop has collision; nothing floats);
  - every character in every animation next to walls, door frames, under shelves and on climbable
    props (headroom);
  - thrown bundles never passing through walls or doors (use swept collision);
  - the lineup and ending scenes, sampled 10 times a second;
  - the thin green strings in a doorway.
  Fix everything it finds. Run it again after PT18-9.
  Plan notes: "Run it again after PT18-9": in this order PT18-9 comes first, so this task's final run
    covers the new furniture and is PT18-9's re-run. "Every prop has collision" means every blocking prop
    has its box blocker from `build_house.gd`'s table (rugs and wall dressing do not block). Run it from
    `verify.mjs` if it is fast enough, otherwise on its own like the PT16-7 network test, and write the last
    run's result in `PROGRESS.md`.

- [x] **PT18-3 Losers' ending scene fixes:** (Done 2026-12-17: sign on a neck string, cup in his left
  palm, one-hand sob with heaves and pale-blue tears, piggy held by its flanks; `clip_audit --only=ending`
  losers 0 at 4v4 and 2v2. The sob palm sits on his right eye and cheek, not squarely over both eyes
  (DECISIONS). Frames in `autobuild/slice/pt18/PT18-3/`, see PROGRESS.md.)
  - the "DAD - OFFERS" sign hangs from his neck on a string, not through his thighs;
  - his cup sits in his hand, not floating;
  - make the crying a clear sob with tear drops, not face-washing;
  - he holds the piggy bank in his hands, not through his palms;
  - every family member is clearly visible and easy to identify.
  Plan notes: the ending's sets, props and roles are in `game/match/end_set.gd`, the shots in
    `end_sequence.gd` and the storyboard in `autobuild/ENDING_STORYBOARD.md` (PT17-5); update the storyboard
    with the change. Check it with PT18-2's audit on the ending.

- [x] **PT18-4 Winners' ending scene redo:**
  - no leaf blower; the son "makes it rain" by throwing bills;
  - the daughter is fully visible in the gold tub;
  - dad wears gold chains, big sunglasses and a gold watch;
  - the family photo has a cash pyramid and swagger poses, so it feels like an achievement;
  - held cash is exactly the same colour as all other cash.
  Plan notes: the leaf blower came from PT17-5 (`end_set.gd`); remove it and its sound everywhere it
    is used. The photo frame is also the newspaper's photo (PT17-6), so check the page too. Held cash uses
    the same material as every other bundle (PT17-2's notes); add a test that the held bundle's material is
    the shared one. Update `autobuild/ENDING_STORYBOARD.md`.

- [x] **PT18-5 Lineup taunts.** (Done 2026-12-18: eight taunt clips, one rule `FamilyLineup.taunt_at`
  (neighbours and the members facing each other never alike, table test 2v2-4v4), menu backdrop too;
  `match_status_test` 1132 -> 1129; clip audit lineup 0, ending 0 / 0 after the PT18-4 REDO. Frames in
  `autobuild/slice/pt18/PT18-5/` and `PT18-4/redo/`, two redo rounds; see PROGRESS.md.) The lineup barely moves. Give each member big, clear, hostile and cool
  actions: "I'm watching you" (two fingers to eyes, then point), a slow mocking clap, a head shake, shoulder
  dusting, a finger wag, a beckoning "come here", flexing, and a fake yawn. Cycle them so no two neighbours
  do the same one at once.
  Plan notes: the lineup's gestures are timed in `family_lineup.gd` (`GESTURE_START`, `GESTURE_STEP`,
    `GESTURE_TIME`, `OTHER_LAG`, about lines 65-68). Make the cycling rule a pure function with a test (no
    two neighbours share a taunt at any moment, at 2v2, 3v3 and 4v4). PT18-2's audit covers the lineup.

- [x] **PT18-6 Newspaper edges.** (Done 2026-12-18: the sheet's quad fades out over its outer 2 real
  pixels in a canvas shader (screen-space distance, so every window size, scale and the spin), the newsprint
  fill under it inset to match with its anti-aliasing on; the saved picture untouched (opaque, straight).
  Frames in `autobuild/slice/pt18/PT18-6/`, one redo round; see PROGRESS.md.) Make the newspaper edges clean and anti-aliased at every window size,
  including fullscreen.
  Plan notes: the sheet is a tilted Control (`TILT_DEG` -1.2, `front_page.gd` about line 41), so its
    edges are drawn without anti-aliasing; fix it (for example a soft one-pixel border in the sheet's
    texture or 2D multisampling) at 1366x768, 1920x1080, 2560x1440 and 2x scale, and make sure the saved
    picture (PT17-6) is clean too.

## Playtest 19 (user, 2026-12-18): do these next, in this order

Written from the user's eighteenth playtest. **Order: PT19-1 first (it needs the downloaded files), then
PT19-2, PT19-3 and PT19-4, then PT19-5 to PT19-11, and PT19-12 last**, which is the order they are listed in
below (the loop takes the first open line). The task text is the user's; the "Plan notes" under a task were
added at the plan update (2026-12-18, quick lookups, file:line as of then) and the planner's brief reads the
code again. Planner and workers are Opus; no task is tagged with a worker model. **Never tick a task the
user would still see broken.**
**Pictures (the user, 2026-12-18):** only PT19-1, PT19-2, PT19-3, PT19-4, PT19-5, PT19-6, PT19-7, PT19-8 and PT19-10 may capture them
(PT19-5 swapped in for PT19-9 by the user, 2026-12-18): one set at the end plus up to two redo rounds each (`PROMPT.md` says which views).
Where a task compares the houses, take the same camera spot in both houses (mirrored), as in PT18-8. Save
each task's final pictures in `autobuild/slice/pt19/<task id>/` (committed) and list every path in
`PROGRESS.md`. Every other PT19 task is checked by tests, numbers and the clip audit. Where a task needs
tests, add the checks to the existing test files and raise their counts in `autobuild/test_baseline.json`.
**Refresh the class list before each commit**, as in PT18: run Godot headless with `--import` on the project
(`"$GODOT_BIN" --headless --path godot --import`), so a new or renamed `class_name` is in
`godot/.godot/global_script_class_cache.cfg` before the commit. Run the full `verify.mjs` once at the end of
each task.

**Assets:** CC0 first; CC-BY 4.0 with credit (the 20 Sketchfab models are CC-BY 4.0, the user's choice;
PT19-11 has the credit lines); log every file in `ASSETS.md`; nothing paid, nothing behind a login (if a
source needs one, write exact steps in `BLOCKED.md` and carry on). Stay inside the P1-1 budgets on the GT
730M, High and Low presets (PT19-12 measures it). The characters stay as they are.

- [x] **PT19-1 Import the 20 new models.** In C:\Users\Jampa\Downloads there are 20 .glb files downloaded on
  18 Dec 2026. Some are named by an ID code instead of a name. If any are missing, tell me which. Otherwise
  copy them (don't move them) into the git-ignored incoming folder and give each a clear name. Use the same
  import rules as PT18-7: textures no bigger than 1024, mipmaps on, compressed, real-world scale, one fitted
  collision box per piece, and Godot auto-LOD on.
  The 20 are: interior wood doors pack, wood front double doors, clothes dryer, laundry basket, modern
    nightstand, table lamp, floor lamp, wall mirror, monstera plant, microwave, toaster, wheelie bin,
    mailbox, piggy bank, gold/silver/copper coins, set of cardboard boxes, folding table, maple tree,
    low-poly realistic tree, silver car.
  Also fetch these from Poly Haven (CC0) at 1k: shrub_03, shrub_sorrel_01,
    garden_hose_wall_mounted_01, planter_pot_clay.
  Poly Haven potted_plant_01 (96k faces) and potted_plant_02 (70k) are too heavy. Swap them for the
    monstera or potted_plant_04, or make sure LOD brings them under 10k faces.
  The car: remove or blank every badge, logo and number plate.
  The mailbox: replace the "US MAIL" text with plain metal or the family's surname.
  Plan notes: all 20 were found at the plan update (2026-12-18, 01:01 to 01:13), and every one is
    named, none by an ID code. They are already copied (the originals in Downloads untouched) into
    `autobuild/Incoming/sketchfab19/` (gitignored) with clear names: `doors_interior_pack.glb`,
    `doors_front_double.glb`, `dryer.glb`, `laundry_basket.glb`, `nightstand.glb`, `table_lamp.glb`,
    `floor_lamp.glb`, `wall_mirror.glb`, `monstera.glb`, `microwave.glb`, `toaster.glb`, `wheelie_bin.glb`,
    `mailbox.glb`, `piggy_bank.glb`, `coins.glb`, `cardboard_boxes.glb`, `folding_table.glb`,
    `tree_maple.glb`, `tree_lowpoly.glb`, `car_silver.glb`. Work from those copies. Triangles as downloaded:
    car 18.4k, piggy bank 11.0k (no textures), maple tree 12.5k, interior doors pack 10.2k (several doors in
    one file: split them), monstera 9.3k, front doors 8.6k, wheelie bin 6.8k, laundry basket 5.8k (12
    textures), folding table 5.6k, toaster 4.3k, the rest under 4k. Pieces seen often (trees, doors, the
    car) need LODs that drop well under that at a distance; the piggy bank is only in the ending. Several
    use glTF material extensions (specular, clearcoat, texture transform) that Godot may not import: check
    each piece's look after import. The pipeline and the collision rule are PT18-7's
    (`autobuild/import_asset.mjs`, `godot/tools/import_asset.gd`; the art never carries collision, the box
    is the blocker in `godot/tools/build_house.gd`'s table). The car's badges and plates and the mailbox's
    text are probably in their textures: paint them out in the texture (these are changes to CC-BY works, so
    PT19-11's credit says so).

- [x] **PT19-2 Use the new models and replace the low-poly leftovers.** In both houses, mirrored:
  - table lamp on the hall console and bedside tables;
  - monstera instead of the low-poly plant;
  - mirror in each bathroom;
  - nightstand on both sides of each double bed;
  - floor lamp in the living room;
  - toaster and microwave on the kitchen counter;
  - wheelie bins and mailbox outside;
  - the trees (mix maple and the other tree, varied scale and rotation) instead of the leaf-card
    trees;
  - the parked car on the street;
  - shrubs and planters in the gardens.
  Yard-sale ending: folding table, cardboard boxes, and the microwave, toaster and floor lamp as the
    items for sale.
  When done, write a "Still low-poly" list in PROGRESS.md of every remaining blocky item (name and
    where it is), so I know what to look for next.
  Plan notes: the outside is built in `game/art/exterior_builder.gd` (the leaf-card trees and the
    Kenney cars are there); the furniture table is `godot/tools/build_house.gd`, drawn by
    `game/art/furniture_dresser.gd`. The yard sale is in `game/match/end_set.gd` (PT17-5, PT18-3; the "DAD -
    OFFERS" sign stays); update `autobuild/ENDING_STORYBOARD.md`. Keep the vaults, jail, climbable props,
    hiding spots and paths as they are, as in PT18-8. Add the "Still low-poly" list to `godot/PLAYTEST.md`
    too.

- [x] **PT19-3 Doors and doorways.**
  (a) No furniture or decor may block any doorway or entry/exit. Keep a clear zone the full width of
    each doorway, 1.0 m deep on both sides. Enforce it in the placement code and add it to the clipping
    audit. Fix every room in both houses: at least one door in nearly every room is currently blocked, e.g.
    the hall console table is covering a door.
  (b) Replace bare openings with real doors: interior doors and frames from the wood doors pack, and
    the double doors at the front. Doors are presentation-only and have no collision. They swing open
    smoothly when anyone is within about 1.5 m and close after, and they must never block movement or change
    the simulation.
  Plan notes: the clipping audit is `autobuild/clip_audit.mjs` with `godot/tools/clip_audit.gd`
    (PT18-2). The doorways come from the level (`build_house.gd`); enforce the clear zone where the
    furniture table is placed, with a test in `tests/match_level_test.gd` that no blocker or prop box enters
    any doorway's zone. The doors read the bodies' drawn positions (presentation, like the rest of
    `game/art`) and never feed the sim; a door must swing away from the person and never clip through them
    or the furniture next to it, and the chase camera must not snap on a door. Check the guest sees the same
    doors (they follow the drawn bodies, so no network traffic is needed).

- [x] **PT19-4 Nothing floats or overlaps.** Add a "resting contact" check to the clipping audit: every
  prop's base must touch the floor or a supporting surface within 1 cm, except wall-mounted items. Fix
  everything it finds, including:
  - the laundry room has 4 washers: make it one washer plus the new dryer, side by side;
  - the laundry basket floats: put it on the floor or on top of the dryer;
  - the bed hovers: give it a plinth/base that touches the floor;
  - in the bedroom, two shelf/drawer units overlap each other: separate them and space them properly.
  Plan notes: in both houses. Mark wall-mounted items (mirrors, clocks, pictures, the hose reel) in
    the furniture table so the check knows them. The clip audit must pass with zero findings at the end, and
    its result goes in `PROGRESS.md`.

- [x] **PT19-5 Losers' scene.**
  - Dad's fingers still go through his face while crying. Keep both hands just in front of the face
    with a visible gap; it should still read as sobbing into his hands.
  - Replace the yellow "egg yolk" coins with the new gold coin model: metallic shine, edge rim,
    spinning and bouncing as they drop from the piggy bank, with a coin clink sound.
  - Use the new piggy bank model, held properly in both hands.
  Plan notes: the scene is in `game/match/end_set.gd` (PT18-3's sob and piggy bank); the clip audit
    samples the ending 10 times a second, so add the hands-to-face gap to it. The clink goes through
    `GameAudio` (CC0 or made; logged). Pictures: one per losers' shot with each family losing, plus close-ups of the dad's hands at his face
  and of the coins falling.

- [x] **PT19-6 Winners' scene.**
  - The son's "make it rain" looks fake. He holds a fat bundle in one hand and flicks bills off it
    with the other in a steady rhythm. Each bill spins, flutters and drifts down with a little randomness,
    and they pile up around his feet.
  - Remove the gold tub sitting in the middle of the garden. Instead, the daughter sits on a throne of
    stacked cash bundles, legs crossed, sunglasses on, fanning herself with a fan of bills.
  - Any held or stacked cash uses the same banknote colour and model as gameplay cash.
  Plan notes: `end_set.gd` (PT18-4's make-it-rain, the gold tub); the bills' randomness comes from the
    match seed, so a replay looks the same. The family photo and the newspaper page (PT17-6) must still show
    the winners properly. Update `autobuild/ENDING_STORYBOARD.md`; PT18-4's test that held cash uses the
    shared material covers the throne and the fan too.

- [x] **PT19-7 HUD bar symmetry.** The red team bar is dashed and the green one isn't. Make both bars the
  same style. Add a setting, "Colour-blind patterns" (off by default). When it's on, BOTH bars get a
  pattern, a different one each: stripes for one, dots for the other. Apply the same rule to the team
  squares on the receipt and anywhere else that uses that hatch.
  Plan notes: this replaces PA-1's rule that the second family is always hatched so the bar never
    relies on hue (`ArtTheme.HATCHED_TEAM` = team_b, `art_theme.gd` about line 491; the bar in
    `match_hud.gd` about lines 88-90, 251-252 and 447-449; `UiTheme.draw_hatch`, `ui_theme.gd` about line
    642, also used about line 687, and `team_tell_overlay.gd` about line 335). Log a `DECISIONS.md` row that
    the user replaced it. Find the existing colour-blind setting (PT14) and decide whether "Colour-blind
    patterns" joins it or sits next to it; there must be one clear switch, saved in the settings file, with
    a test.

- [x] **PT19-8 Receipt clean-up.**
  - Rename "Dropped when busted" to an obvious roast, e.g. "Butterfingers · Mom (bot) · dropped 4
    bundles when busted". The flavour line under it stays a joke.
  - Add how long each raid took on its line, e.g. "Raid 1 · Donga Family · 7-1 · 3:12", and the total
    feud time near the top.
  - Rearrange for calm and clean:
  1. header and date;
  2. raid lines with scores and times;
  3. one small two-column stats table (busts, rescues, time in jail, total bundles);
  4. the winner stamp;
  5. at most two awards (MVP and Butterfingers).
  - Keep the same width, generous spacing and no new boxes or lines. It must not get more crowded than
    now.
  Plan notes: the receipt is `game/match/results_panel.gd` (the dropped row about line 419, words
    `record_dropped` in `content/words.cfg` line 230, the MVP row about line 512); names follow PT18-1's one
    naming rule. Raid times: if the sim does not keep each raid's start and end tick yet, record them there
    (deterministic, ticks not wall clock). Check it fits at 1366x768.

- [x] **PT19-9 Sound dies after switching windows.** *(Done 2026-12-19: not reproduced on the dev laptop; a defensive recovery on every focus-in (`GameAudio.focus_recovery`), and `--audio-focus-cycle` checks it: 31 of 31 heard on the exe. The user's own alt-tab is the real check (BLOCKED.md). See PROGRESS.md.)* After alt-tabbing to another window and back, all music
  and sound effects stop until restart. Find the cause (focus or pause handling, a paused music player, a
  muted bus, or the audio device changing) and fix it so audio always comes back on focus. Test: switch away
  and back 10 times, plus minimise and restore. Everything must play each time.
  Plan notes: no game code handles focus or pause notifications today (no
    `NOTIFICATION_APPLICATION_FOCUS_OUT/IN` or `NOTIFICATION_APPLICATION_PAUSED` handler found); the music
    runs through `GameAudio._step_music` and the pure `music_step` (`game_audio.gd` about lines 215-245),
    and buses are muted only from the volume settings (`player_settings.gd` about line 399). Also check what
    the audio driver does when the output device changes (`AudioServer` device list) and whether the window
    losing focus changes `Engine.max_fps` or the low-processor mode. Make the recovery a pure step with a
    test (in `tests/music_rule_test.gd`), and log the 10-switch test's result in `PROGRESS.md`. No pictures (sound): it is checked by the test and the 10-switch log.

- [x] **PT19-10 Polished boot splash.** The CASH GRAB logo currently sits on plain green. Make an original
  background in the same green: fine banknote-style guilloché engraving (line rosettes and wavy borders), a
  subtle paper texture, a soft vignette, and a faint frame like a bill's border. No real currency images.
  Logo centred with a soft shadow, tagline underneath. Crisp at 1080p and 1440p, under 1 MB. Use the same
  background for any loading screen right after it, so it flows straight into the menu.
  Plan notes: the boot splash is `res://art/icon/splash.png` on `boot_splash/bg_color` Color(0.16,
    0.38, 0.25) in `project.godot` (PT15-17). Draw the engraving in code with a tool (like PT17-2's
    banknote) and commit the PNG; Godot shows the boot image scaled to the window, so check it is not
    blurred or cropped at 1366x768, 1920x1080 and 2560x1440.

- [x] **PT19-11 Credits for the new models.** Add these to ASSETS.md and the in-game credits. Poly Haven
  items are CC0 (credit "Poly Haven"). The 20 Sketchfab models are CC BY 4.0; credit each with title, author
  and link:
  1. "Interior Wood Doors Pack 1" by Hawtor Studio -
    https://sketchfab.com/3d-models/interior-wood-doors-pack-1-32707dcfa6304f49bf99148d0211f5f7
  2. "Wood Front Double Doors" by Adel Belloulhi -
    https://sketchfab.com/3d-models/wood-front-double-doors-8c7d8004ecfe4b26a7adaffc46e32eb2
  3. "Modern Clothes Dryer" by Glowbox 3D -
    https://sketchfab.com/3d-models/modern-clothes-dryer-ea0080f2433b41578145944a3d0b350c
  4. "laundry basket" by chanmagomed -
    https://sketchfab.com/3d-models/laundry-basket-2049ca95ca424b66a8e1948660c68b7e
  5. "Modern Nightstand" by Blaž Mraz -
    https://sketchfab.com/3d-models/modern-nightstand-65bf302726be4dbdb31fc9394cd83746
  6. "Table Lamp 01" by Nick Havas -
    https://sketchfab.com/3d-models/table-lamp-01-6c395859886f405fb065b31b3e41d680
  7. "Floor Lamp" by bilgehan.korkmaz -
    https://sketchfab.com/3d-models/floor-lamp-33eb258d9873435690254cfbb0ea46ec
  8. "Wall Mirror" by rickmaolly -
    https://sketchfab.com/3d-models/wall-mirror-6177cc5abd5746a4b5ff6986b8b81edc
  9. "Monstera Deliciosa Potted Mid-Century plant" by Giora -
    https://sketchfab.com/3d-models/monstera-deliciosa-potted-mid-century-plant-1ab9bf841df04c07b1819be596327629
  10. "Microwave Oven" by MustafaYerebasmaz -
    https://sketchfab.com/3d-models/microwave-oven-3421e492257f40959859104f46128304
  11. "Toaster" by Artem P - https://sketchfab.com/3d-models/toaster-0dd620043178479db6752ab103b1e04e
  12. "wheelie bin game asset" by BLENDERBROCPT -
    https://sketchfab.com/3d-models/wheelie-bin-game-asset-390046444cab4de0b668fe702269b5c1
  13. "Home US Mailbox" by Glowbox 3D -
    https://sketchfab.com/3d-models/home-us-mailbox-132c790ac74c42a0bb1a5fc7e3d43d7e
  14. "Piggy bank" by noitamina_ -
    https://sketchfab.com/3d-models/piggy-bank-07624b0d085540678601b07c36f80de0
  15. "Fantasy Designed Coins - (Gold, Silver, Copper)" by Kigha -
    https://sketchfab.com/3d-models/fantasy-designed-coins-gold-silver-copper-71a3526b3403419f97717865afb27a41
  16. "Set of Cardboard Boxes" by NotAnotherApocalypticCo. -
    https://sketchfab.com/3d-models/set-of-cardboard-boxes-8986ba512f704ac5b253286a0d1ad8bb
  17. "Folding Table" by AK STUDIO -
    https://sketchfab.com/3d-models/folding-table-dba1b4270fee431290c464742f5fd4f5
  18. "Maple tree" by atrodler -
    https://sketchfab.com/3d-models/maple-tree-4b27adcf92f644bdabf8ecc6c5bef399
  19. "Tree low poly lowpoly" by 00amza -
    https://sketchfab.com/3d-models/tree-low-poly-lowpoly-73201f05280d48dcb10ed4ca362d69f8
  20. "Low- Poly Car No. 1" by Arcturus3D -
    https://sketchfab.com/3d-models/low-poly-car-no-1-d77a948b14044894bd24f9ef4ee83c5c
  Plan notes: credit them the same way as PT18-10 (`CREDITS.md`, shown by `main_menu.gd`'s credits
    screen, "Licensed under CC BY 4.0"). CC BY 4.0 asks that changes be indicated: add "(modified)" with a
    few words for every model that was changed beyond scaling and texture size (the car's badges and plates,
    the mailbox's text, the doors pack split into separate doors). Check the credits screen still fits and
    scrolls at 1366x768.

- [x] **PT19-12 Speed check and full audit.** *(Done 2026-12-19: Low within 0.3 ms of PT18-9 everywhere, no cut needed; audit props 0, doors 0, lineup 0, ending 0/0, bodies 36 -> 11 (exact per-box wall nudge), bundles 14; the 25 left are listed for the user in PROGRESS.md.)* Re-measure FPS on the High and Low presets in the busiest room
  and on the street. Low must not drop below the PT18-9 numbers. If it does: use LOD, hide small props on
  Low, and share materials. Then run the full clipping audit (doorway zones, resting contact, characters,
  bundles) and fix everything it finds.
  Plan notes: PT18-9's numbers are in `PROGRESS.md`; measure with `godot/tools/perf_probe.gd` against
    `autobuild/render_budget.json` and `autobuild/metrics_budget.json`. The street view is new: take its
    "before" number at the start of PT19-2 (before the trees and the car change) and write it in
    `PROGRESS.md`. The audit must end with zero findings; anything it cannot fix goes to the user as a list
    in `PROGRESS.md`.

## Playtest 20 (user, 2026-12-19): do these next, in this order

Written from the user's nineteenth playtest. **Order: PT20-1 to PT20-6, in the order they are listed below**
(the loop takes the first open line), **then, as the last step of PT20-6, rerun the full clipping audit and
the FPS check (Low must not drop).** The task text is the user's; the "Plan notes" under a task were added
at the plan update (2026-12-19, quick lookups, file:line as of then) and the planner's brief reads the code
again. Planner and workers are Opus; no task is tagged with a worker model. **Never tick a task the user
would still see broken.**
**Pictures (the user, 2026-12-19):** all six PT20 tasks may capture them: one set at the end plus up to two
redo rounds each (`PROMPT.md` says which views). Where a task compares the houses, take the same camera spot
in both houses (mirrored), as in PT18-8. Save each task's final pictures in
`autobuild/slice/pt20/<task id>/` (committed) and list every path in `PROGRESS.md`. Where a task needs
tests, add the checks to the existing test files and raise their counts in `autobuild/test_baseline.json`.
**Refresh the class list before each commit**, as in PT18 and PT19: run
`"$GODOT_BIN" --headless --path godot --import`, so a new or renamed `class_name` is in
`godot/.godot/global_script_class_cache.cfg` before the commit. Run the full `verify.mjs` once at the end of
each task.

**Assets:** CC0 first; CC-BY 4.0 with credit; log every file in `ASSETS.md` and `CREDITS.md` (and the
in-game credits); nothing paid, nothing behind a login (if a source needs one, write exact steps in
`BLOCKED.md` and carry on). Stay inside the P1-1 budgets on the GT 730M, High and Low presets. Presentation
never writes to the simulation and art never carries collision; the one change to collision here is PT20-4's
patio furniture, as the user asked (level box blockers). The characters stay as they are.

**The "trophy room" (lookup, 2026-12-19):** the user means the Study (SW, upstairs, the cash room with the
trophy shelf). Its "double doors" are the study's escape window U4 (`build_house.gd` about line 878, a
`window` doorway at z `NEAR_MID` on the west wall, a one-way drop). Like every exterior opening it is a
full-height 240 x 240 gap that `shell_builder.gd` (about lines 19-24) draws as a pair of glazed french doors
standing open flat against the INSIDE wall. The study floor is 360 above the lawn (`UPPER` = `GROUND` +
`STOREY`) and the garden hedge is 380 tall (`exterior_builder.gd` `HEDGE_HEIGHT`, about line 70), so from
the room the doors look straight into the hedge (see `autobuild/slice/pt19/PT19-3/room_a_up_study.png`).

- [x] **PT20-1 Door swing areas.** In both houses, the trophy shelf next to the trophy room's double doors
  overlaps a door when it opens. Move it to a clear wall. Extend the PT19-3 doorway rule to also cover (a)
  the area each door sweeps through as it opens, and (b) the wall area the open door rests against, from
  floor to door height. Nothing may sit or hang there: no shelves, frames, mirrors, lamps or plants. Add
  both to the clipping audit and fix everything it finds.
  Plan notes: the trophy shelf hangs on the study's west wall at z 805, 170 wide
  (`_hang(&"shelf/trophies", ...)`, `build_house.gd` about line 608); the window's leaf rests flat on the
  same wall beside the opening. The PT19-3 rule is `_doorways` / `_doorways_clear` (`build_house.gd` about
  lines 213-233); the audit is `autobuild/clip_audit.mjs` with `godot/tools/clip_audit.gd`. Take the sweep
  and rest areas from the doors as drawn: `game/art/door_swinger.gd` (two leaves per door opening, each half
  the opening, hinged at the jambs; a door opens to EITHER side, away from the nearest body, so both sides
  count) and the shell's open french doors at every exterior opening (`shell_builder.gd`; walk-through
  windows have them too, although `door_swinger` skips windows). Door height is `HEAD` (240). Enforce it
  where the furniture table, `_hang` and `_decor` place things, with a test in `tests/match_level_test.gd`.
  The audit's new checks must end with zero findings; the result goes in `PROGRESS.md`. PT20-5 moves the
  window leaves to the outside wall, so write the rule to follow wherever a leaf rests. Pictures: the study
  in both houses from the same spot with the doors open, plus every other room where something moved.

- [x] **PT20-2 No copy-pasted furniture.** Several rooms show the same unit twice, side by side: the steel
  shelf unit and the wardrobe in the bedrooms, and the cube shelves in the trophy room. Use one unit, or
  pair it with a different piece that suits it (e.g. a wardrobe plus a dresser). Add an audit rule: the same
  model may not appear twice within 1 m in one room, except deliberate sets (dining chairs, matching
  nightstands either side of a bed, washer plus dryer). Fix everything it finds.
  Plan notes: the pairs come from `_run([...])` with one model twice in `build_house.gd` `_furnish`
  (about lines 395-490): `shelf_open` x2 (the steel shelf units, PT18-8; they are in the jail's laundry,
  though the user saw them as a bedroom), `wardrobe` x2 and `dresser` x2 (master bedroom), `desk` x2 and
  `bookcase` x2 (study; the "cube shelves" are probably the bookcase pair: check in the picture), and
  `kitchen_drawers` x2 (the kitchen island). A fitted kitchen run (counters, sink, stove, drawers) counts as
  a deliberate set: say so in a `DECISIONS.md` row marked REVIEW. Keep every blocker box as it is (collision
  and routes unchanged); only the drawn pieces change. Check `_decor`, `_hang` and the gardens too. The
  audit rule goes in the clip audit, with the allowed sets listed in one place. Pictures: every changed room
  in both houses (PT18-8's camera spots).

- [x] **PT20-3 Receipt: the simple layout, styled like a real till receipt.** Undo the PT19-8 rearrangement
  and use this layout (monospaced; labels on the left, numbers on the right, like a real receipt):
  ```text
                  CASH GRAB
             NEIGHBOURHOOD BRANCH
    19 DEC 2026  21:09          No. 186879
    SERVED BY: AJ                  TILL 02
    --------------------------------------
    RAID 1   GREEN FAMILY     7-0     1:09
    RAID 2   GREEN FAMILY     7-0     0:58
    --------------------------------------
    FEUD TIME                         2:08
    ======================================
                         ■ GREEN  ■ ORANGE
    BUSTS MADE                20         5
    RESCUES                    5        10
    TIME IN JAIL            0:39      4:30
    --------------------------------------
    TOTAL BUNDLES             14         0
    ======================================
          [ WINNER · GREEN FAMILY ]
    MVP ................. DAUGHTER (BOT)
       14 busts · 2 rescues
    BUTTERFINGERS .............. MOM (BOT)
       dropped 2 bundles when busted
    --------------------------------------
      The Green Family will be expensing
                  the ladder.
      NO REFUNDS · NO RETURNS · NO MERCY
            THANK YOU FOR FEUDING
             ||| |||| || ||| ||||
  ```
  Rules:
  - Black ink only, except the red WINNER stamp (tilted, over the gap after TOTAL) and the two small
    team-colour squares.
  - A free (OFL) monospaced font, and off-white thermal paper with faint grain. Keep the torn zigzag
    top and bottom.
  - SERVED BY shows the local player's name. A third raid adds one line.
  - Long family names shorten with "…" so the columns never break.
  - Same width as now; buttons unchanged.
  Plan notes: the receipt is `game/match/results_panel.gd` (torn edges `_torn_edge` about line 260,
  rules `_dashed` about line 278, `_barcode` about line 287, rows `_add_row` about line 911; the words are
  in `content/words.cfg`). There is no monospaced font yet in `godot/art/ui/fonts/` (Anton, Bowlby One,
  Inter, Lilita One, Titan One): add one OFL monospace from `google/fonts` (for example Courier Prime or IBM
  Plex Mono) with its OFL.txt, logged in `ASSETS.md` and `CREDITS.md`, the .txt in `export_presets.cfg` as
  before. Keep PT19-8's raid times (ticks, not wall clock), PT18-1's naming rule and PT19-7's "Colour-blind
  patterns" on the two team squares. The date and time are the match's end on this machine; the receipt
  number and the till come from the match, so both machines show the same, except SERVED BY, which is each
  machine's own player. The joke line and the MVP and Butterfingers lines keep their sources. Check it fits
  at 1366x768 with a long family name and three raids. Pictures: the receipt at 1366x768 and 1920x1080, and
  once with a long family name, three raids and "Colour-blind patterns" on.

- [x] **PT20-4 Back patio.** The trophy room's double doors open straight onto the hedge. In both houses
  (mirrored), add a small patio outside them:
  - stone or deck floor about 3 m deep, a little wider than the doors, with one step down to the lawn;
  - the Poly Haven outdoor table-and-chairs set, a potted plant, and a wall lantern beside the doors;
  - move the hedge back so there's open lawn beyond. If the hedge is the map edge, move the edge back
    by the patio's depth, or make the patio smaller to fit.
  Keep the doorway clear (doorway rule) and give the furniture collision.
  Plan notes: the trophy room is upstairs (see the note above the tasks), so a patio level with its doors
  cannot be built. Build the patio on the lawn directly under the study's window (the one-way drop lands on
  it; the "one step down" is the patio's own edge to the lawn), put the lantern on the wall beside the
  window, and move the hedge back so the window looks out over the patio and open lawn. Do NOT build a
  balcony: it would block the escape drop. The user approved this placement (2026-12-19). The jump's landing
  spot is a clear zone like a doorway (the user, 2026-12-19): the table, chairs and plants stay out of it;
  enforce it where the patio is placed (with the doorway rule) and add it to the clipping audit. Check the
  drop still works (the routes gate, the bots' plans, `tests/match_level_test.gd`). The furniture's
  collision is level box blockers (art never carries collision); the patio floor is art. The hedge is in
  `exterior_builder.gd` (`_garden_hedge` and `_hedge`, about lines 150 and 511-535; `HEDGE_IN`,
  `HEDGE_DEPTH`); if it is the map edge, move the edge and its blockers with it, in both houses, and check
  the sim's bounds with the tests. The outdoor table-and-chairs set: find its slug on polyhaven.com
  (models), fetch it with `node autobuild/fetch_polyhaven.mjs <slug> --res=1k` and import it with
  `autobuild/import_asset.mjs` into `res://art/props/polyhaven/`; the plant and the lantern also CC0, Poly
  Haven first. Pictures: the patio from the lawn and from the study window, in both houses.

- [x] **PT20-5 Windows.** Some windows are plain holes in the brick. Give every window a frame and a sill.
  If a window is used for climbing in or out, keep the opening fully clear and add an open casement swung
  flat against the outside wall. If it isn't, add glass. Looks only: no change to collision or routes.
  Plan notes: every opening in the blockout is a full-height 240 x 240 gap, and every exterior one is drawn
  as open french doors against the inside wall (`shell_builder.gd` about lines 19-24), on purpose: "a sill
  would show a climb the rules do not have". First find, from outside, which windows the user sees as plain
  holes, and which openings are climbs (`LevelDef.doorway_kinds` `window`: G2 and G6 on the ground floor, U4
  upstairs; `build_house.gd` about lines 779-802 and 878). A sill must match the opening's real bottom
  (`SILL_GROUND` and `SILL_UPPER`, `build_house.gd` about lines 64-65, where they apply) and never show a
  climb the rules do not have. The climb windows' casements move to the outside wall (this also clears the
  study wall for PT20-1). Glass only where a window is not a route; if every window is a route, frames,
  sills and open casements only, no glass (the user approved that, 2026-12-19); say which in `PROGRESS.md`.
  Collision, zones and routes unchanged (the `verify.mjs` routes gate). Pictures: each kind of window from
  outside and from inside, in both houses.

- [x] **PT20-6 Street leftovers.** *(Done 2026-12-20: six copies of the Sketchfab car (silver near, deep blue / dark green / maroon far) painted by `car_paint.gdshader`, which reads the texture raw (the hinted read came in as sRGB numbers, the cause of the flat white); House A's compost bin is the green wheelie bin. Clip audit props 0, doors 0, lineup 0, ending 0, bundles/bodies 14/11 (PT19-12's); Low FPS not lower. See PROGRESS.md.)*
  - The old blocky white van and sedan sit next to the new car. Replace them with copies of the new
    car in 3–4 colours (deep blue, dark green, silver, maroon).
  - Give the car proper glossy, slightly metallic paint; it currently looks flat white.
  - Replace the blocky green bin by the fence with the wheelie bin model, recoloured green.
  - Update the "Still low-poly" list in PROGRESS.md.
  Then, as the last step of Playtest 20: rerun the full clipping audit and the FPS check (Low must not
  drop).
  Plan notes: the far-kerb cars are `STREET_CARS` slots 0 and 1 (the Kenney sedan and van,
  `exterior_builder.gd` about lines 553-600); the near car is `SILVER_CAR`, drawn whole as its own instance
  (`_add_single`; 3,920 triangles, and every cut lost its tyres and glass), so each copy costs that much:
  check `autobuild/render_budget.json` and thin the far copies with Godot's mesh LODs as the near one does.
  If the extra cars push FPS below the limit, use 2 copies instead of 4 and the lowest LOD for the far ones
  (the user, 2026-12-19). The paint: `car_paint` surfaces get a gloss material (about lines 678-704 and
  800-816); find why the silver car reads flat white and give every copy a glossy, slightly metallic paint,
  one shared material per colour. The "blocky green bin by the fence" is probably a garden's Kenney compost
  bin (on the "Still low-poly" list); if so, the green wheelie bin still replaces it (the user: many streets
  use green wheelie bins for garden waste); the wheelie bin is `BIN_MODEL` (`_wheelie_bin`, about line 895).
  The last step: the full clipping audit (doorway zones, swing and rest areas, the jump landing zone,
  copies, resting contact, characters, bundles) and the FPS check on High and Low (the busiest room and the
  street, `godot/tools/perf_probe.gd` against `autobuild/render_budget.json`); Low must not fall below
  PT19-12's numbers in `PROGRESS.md`. Fix what it finds, or list for the user in `PROGRESS.md` what cannot
  be fixed. Pictures: the street from PT19-2's camera spot, plus close-ups of the car paint and the green
  bin.

## Playtest 21 (user, 2026-12-20): do these next, in this order

Written from the user's twentieth playtest. **Order: PT21-1 first (it needs the downloaded files), then
PT21-2 to PT21-10**, which is the order they are listed in below (the loop takes the first open line). The
task text is the user's; the "Plan notes" under a task were added at the plan update (2026-12-20, quick
lookups, file:line as of then) and the planner's brief reads the code again. Planner and workers are Opus;
no task is tagged with a worker model. **Never tick a task the user would still see broken.**
**Pictures (the user, 2026-12-20):** only PT21-2, PT21-3, PT21-4, PT21-5, PT21-6 and PT21-7 may capture
them: one set at the end plus up to two redo rounds each (`PROMPT.md` says which views). Where a task
compares the houses, take the same camera spot in both houses (mirrored), as in PT18-8. Save each task's
final pictures in `autobuild/slice/pt21/<task id>/` (committed) and list every path in `PROGRESS.md`. Every
other PT21 task is checked by tests, numbers and the clip audit. Where a task needs tests, add the checks to
the existing test files and raise their counts in `autobuild/test_baseline.json`. **Refresh the class list
before each commit**, as in PT18 to PT20: run `"$GODOT_BIN" --headless --path godot --import`, so a new or
renamed `class_name` is in `godot/.godot/global_script_class_cache.cfg` before the commit. Run the full
`verify.mjs` once at the end of each task.

**Assets:** CC0 first; CC-BY 4.0 with credit (the 13 new Sketchfab models, the user's choice; PT21-9 has the
credit lines); log every file in `ASSETS.md`; nothing paid, nothing behind a login (if a source needs one,
write exact steps in `BLOCKED.md` and carry on). Stay inside the P1-1 budgets on the GT 730M, High and Low
presets (PT21-10 measures it). Presentation never writes to the simulation and art never carries collision:
a model's "collision box" is the level's box blocker for it (`build_house.gd`'s table, WORLD_AUTHORING §6),
and the only collision changes here are the ones a task names (PT21-2's wardrobe blocker, PT21-4's balcony).
The characters stay as they are.

- [x] **PT21-1 Import 13 new models.** *(Done 2026-12-20: 16 files in `art/props/sketchfab/` (the bookcase pack holds two cases; the sliding door whole, frame and leaf), textures 1k and compressed, the computer shows "THE VAULT" via the new `--blit` import flag; per-model triangles, textures and boxes in PROGRESS.md.)* In C:\Users\Jampa\Downloads there are 13 .glb files downloaded on 20
  Dec 2026; some may be named by an ID code. If any are missing, tell me which. Copy them (don't move) into
  the incoming folder with tidy names. Same import rules as before: textures at most 1024, compressed,
  real-world scale, one fitted collision box, auto-LOD.
  The 13 are: antique iron safe, wooden bookcases with books (a pack: split it into separate
  bookcases), coat stand, desktop computer, reclaimed TV stand, walnut chest of drawers ("Sifonyer"), white
  3-drawer chest ("Dakota"), grey console ("English Console 02"), filing cabinet (a spare; leave it unused),
  plastic storage cabinet, wooden hook rack, welcome mat, sliding glass door.
  The computer's screen shows a Windows desktop: replace it with an original screen, e.g. a family
  budget spreadsheet titled "THE VAULT".
  Plan notes: done at the plan update (2026-12-20): all 13 were in Downloads, none missing, and they
  are copied (the originals left in place) into the git-ignored `autobuild/Incoming/sketchfab21/` as
  `antique_iron_safe.glb`, `bookcases_pack.glb`, `coat_stand.glb`, `desktop_computer.glb`,
  `tv_stand_reclaimed.glb`, `chest_sifonyer_walnut.glb`, `chest_dakota_white.glb`,
  `console_english_grey.glb`, `filing_cabinet_spare.glb`, `storage_cabinet_plastic.glb`,
  `hook_rack_wooden.glb`, `welcome_mat.glb` and `sliding_glass_door.glb` (each checked to start with the
  glTF header). Import each with
  `node autobuild/import_asset.mjs <src> --out=res://art/props/sketchfab/<name>.glb`, as in PT19-1 (1 unit =
  1 cm; triangle caps with `ModelLod`; badges, logos and lettering painted out). "One fitted collision box"
  = the level's box blocker sized to the model; the art itself has no collision. Split the bookcase pack
  into one .glb per bookcase. The new screen is a texture made by a tool (drawn in code, no real software's
  look or logo). Write each model's triangle count, texture sizes and fitted box in `PROGRESS.md`. Import
  the spare filing cabinet but place it nowhere. No pictures for this task (the user's list); PT21-2's
  pictures show the models in place.

- [x] **PT21-2 Furniture plan, room by room.** Keep every collision box as it is unless a line says
  otherwise. Each model goes in ONE room only, except the deliberate sets named here. Afterwards no Kenney
  furniture is left anywhere.
  - Front Hall: console = grey English Console. Coat stand = the new coat stand. Doormat = welcome mat
    (also at the back door; a deliberate pair). The mirror and plant stay.
  - Kitchen: replace the Kenney counters, sink, stove, drawers and island with pieces from the
    Sketchfab kitchen set already imported (kitchen_set.glb, unused so far), fitted to the same boxes. Where
    a box can't take a kitchen-set piece without stretching, give that unit the kitchen set's materials
    (matt doors, stone top, steel handles) so the whole run reads as one kitchen. Put four Poly Haven
    dining_chair_02 (already imported) round the dining table, as decor.
  - Back Hall becomes a snug: the sideboard box = reclaimed TV stand, with the flat TV (moved from the
    study) on top. The tall box keeps the cube display shelves (only here). Coat rack = wooden hook rack.
    The floor lamp stays.
  - Laundry/jail: washer, dryer, worktop and basket stay. The run on the south wall = steel shelving
    plus the grey plastic storage cabinet. The walnut wardrobe leaves this room.
  - Landing A: the tall box = one bookcase from the new bookcase pack.
  - Master Bedroom: bed, nightstands and lamps stay. Wardrobe wall = ONE walnut wardrobe, centred,
    with its blocker shrunk to fit. If the route checks need that wall blocked, stop and tell me rather than
    filling it with something random. Chest box = walnut Sifonyer chest of drawers, with the mirror, books
    and plant on or above it.
  - Both safes (the vaults) = the antique iron safe, with a small family-colour plaque on each so you
    can tell whose it is.
  - Study: the desk run = two metal office desks as one long workstation (a deliberate pair, as it was
    before PT20). The desktop computer and office chair go at the east desk; the Poly Haven arm desk lamp
    and a few papers at the west desk. The bookcase run = two DIFFERENT bookcases from the new pack (a
    bookcase wall). The steel shelving leaves the study.
  - Landing B: the sideboard box = white Dakota chest, with a plant and the table lamp on top.
  - Plants: the same plant model at most twice per floor. Mix the monstera, potted_plant_04, and the
    clay pot with shrub_sorrel_01.
  - Pictures: no picture design twice on the same floor.
  Picture every room in both houses (same camera spots) and list the paths in PROGRESS.md.
  Plan notes: the furniture table is `build_house.gd` `_furnish` (`_piece`, `_run`, `_decor`, `_hang`; the
  PT20-2 changes about lines 547-560); the model behind each furniture id is the theme's map in
  `art/theme/default_theme.tres` (about lines 715-740: `kitchen_counter`, `kitchen_drawers`, `kitchen_sink`,
  `kitchen_stove`, `console`, `coat_stand`, `coat_rack`, `doormat`, `rug` and `sideboard` are still Kenney
  there); `content/levels/house.tres` holds the placements (re-bake it). The kitchen set is
  `res://art/props/sketchfab/kitchen_set.glb` (only `tests/match_level_test.gd` about line 142 names it).
  The other Poly Haven pieces named are in `res://art/props/polyhaven/` (`dining_chair_02`,
  `display_shelves`, `steel_frame_shelves_01`, `metal_office_desk`, `desk_lamp_arm_01`, `potted_plant_04`,
  `planter_pot_clay`, `shrub_sorrel_01`). The PT20-2 duplicate rule and its allowed sets (add the
  welcome-mat pair and the study desks), the PT20-1 swing and rest areas and the PT19-3 doorway zones still
  hold. The wardrobe blocker: shrink it, then run the routes gate and the bots' plans; if they need that
  wall blocked, put the exact numbers in `BLOCKED.md` for the user, leave that wall as it is now, do the
  rest, and say so at the top of `PROGRESS.md`. The plaques follow the family colour (and PT19-7's
  "Colour-blind patterns"). Rugs are furniture too ("no Kenney furniture left"; the user approved,
  2026-12-20): replace the ordinary rugs (the `rug/1` to `rug/4` placed with `_lay`, `build_house.gd` about
  lines 634-674) with CC0 ones or ones made from a CC0 texture, but KEEP the two family-colour vault rugs in
  front of the safes as they are (the user, 2026-12-20). Update the "Still low-poly" list in `PROGRESS.md`.

- [x] **PT21-3 Real doors everywhere, nothing on the outside.** *(Done 2026-12-21: 12 static sliding glass doors on the inside face (2 with a panel each side, 4 with both panels stacked on one side, 6 frame only where both sides are blocked: the ground climb windows and the kitchen side door, per house), 16 inside doors one-way into a room and resting flat on its wall, front doors unchanged, no casements outside; clip audit doors 0; frames in `autobuild/slice/pt21/PT21-3/`.)* Remove all the flat code-built door and
  window panels (the green panels swung against the outside walls).
  - Every full-height climb-through opening, plus the back and side doors, gets the sliding glass
    door. Make its frame wider than the opening, with both panels slid aside over the wall, so the walkable
    gap keeps its full current width. No collision on the panels.
  - The front door keeps the wood double doors.
  - Interior doors use the wood doors pack, opening INTO rooms and resting against the inside walls
    (the PT20-1 swing and rest rules apply).
  - No door or window panel sits on the outside face of any wall.
  Plan notes: the green casements are drawn by `shell_builder.gd` (PT20-5 stood them against the
  OUTSIDE wall, about lines 25 and 494-507); the swinging doors are `game/art/door_swinger.gd` (PT19-3:
  kinds `interior`, `outer`, `front`; `window` skipped). The sliding door model is `sliding_glass_door.glb`
  from PT21-1. "Slid aside over the wall" means on the INSIDE face (nothing on the outside face). The back
  and side doors (`outer`) stop swinging; interior doors swing only into a room, so pick the room side for
  each doorway and keep PT20-1's swing and rest areas clear on that side (the clip audit). Collision, zones
  and routes unchanged (the `verify.mjs` routes gate). Check the guest sees the same doors.

- [x] **PT21-4 A real balcony on the study's escape window** *(Done 2026-12-22: verify healthy after a bot fix (a carrier pacing over a drop waypoint it never dropped to re-plans; 1v1 stall 18 -> 13 s) and the 1v1 winner no longer gated (REVIEW). Built 2026-12-21: a 150-deep stone balcony on steel brackets over a raised planting bed, slim dark railing with the drop gap in front, the table set, a plant and the lantern on it; landing zone moved 150 out; the ground patio's seat is a Poly Haven bench; match_level checks the drop and that nothing climbs back; frames in `autobuild/slice/pt21/PT21-4/`.)* (I misread this last round). In both houses,
  mirrored:
  - a balcony about 150 deep and a little wider than the opening, with a stone or timber floor and a
    slim dark metal railing on both sides and the front;
  - leave an open gap in the front railing where the escape jump goes, so the jump now starts from the
    balcony edge;
  - move the outdoor table and two chairs up from the ground patio to one side of the balcony, clear
    of the jump path, plus a plant and the wall lantern;
  - the ground patio stays as the back-door patio, with a different seat (a Poly Haven bench or picnic
    table) so it doesn't repeat the balcony set;
  - the landing spot below stays a clear zone, and the drop stays one-way (nobody can climb back up
    via the balcony).
  Rerun the route checks.
  Plan notes: this replaces PT20-4's "no balcony" note (the user, 2026-12-20). The patio and the
  landing zone are in `build_house.gd` (about line 163, PT20-4); the study window is U4 (`build_house.gd`
  about line 878). The balcony floor, the railings and the balcony furniture are level box blockers (art
  never carries collision), so this is a level change: the U4 drop starts at the balcony edge, and the
  routes gate, the bots' plans (`BotDirector`) and `tests/match_level_test.gd` must agree; a test that
  nobody can get from the ground onto the balcony (it is the study floor's height, 360 above the lawn). The
  patio's new seat: Poly Haven first (fetch with `node autobuild/fetch_polyhaven.mjs <slug> --res=1k`), CC0.
  PT20-1's swing and rest rules and PT21-3's sliding door apply at the window. Write a `DECISIONS.md` row
  that the user replaced PT20-4's "no balcony".

- [x] **PT21-5 Hedges and shrubs.** *(Done 2026-12-22, session 3: swept bulged hedges (every 160, rounded
  top, darker foot and hollows, ground shadow strip), a 300-card leafy fringe on the street hedges only (the
  garden hedges' read as pom-poms against the sky), every fence-border spot a shrub_03 with a sorrel
  underplant at about half; render budget kept (railing view 276k of 280k); frames in
  `autobuild/slice/pt21/PT21-5/`.)* The tall hedges look like flat green walls. Make them read as real
  clipped hedges:
  - slightly rounded and irregular tops and sides, with a fringe of leafy cards along the top edge and
    corners;
  - darker inside shading and soft shadow at the base, gentle colour variation;
  - collision unchanged.
  Swap the small dark blobs along the fences for a mix of shrub_03 and shrub_sorrel_01 at varied sizes
  and rotations. Keep FPS within the limit; use a few hundred leaf cards at most.
  Plan notes: the hedges are `exterior_builder.gd` `_hedge` (about line 938; `HEDGE_HEIGHT` 380,
  `HEDGE_DEPTH` 160) with the leaf texture from `tools/make_foliage.gd` (`hedge_leaves.png`); the fence
  blobs are probably `_blob` (about lines 239 and 1166). `shrub_03` and `shrub_sorrel_01` are in
  `res://art/props/polyhaven/`. The varied sizes and rotations come from a fixed seed, so both machines and
  every run look the same.

- [x] **PT21-6 Light leaks.** *(Done 2026-12-22: the front door's light patch is its own mesh and fades with the leaves (0 shut); the front leaves cast the sun shadow (the real sun lit the hall through them) and fill the opening (a band of sky showed over them); lamps get soft warm floor and top patches; walls and roof unchanged (no leak found); before/after frames in `autobuild/slice/pt21/PT21-6/`.)* Sunlight shows on floors behind closed doors (e.g. the patch on the mat by the
  closed double doors). Find where the indoor sun patches come from: fake light pools, or the sun not being
  blocked by walls and roof. Rules:
  - daylight comes in only through openings that are actually open;
  - any light pool at a door follows the door and fades as it closes;
  - walls and roof always block the sun indoors (check the shadow distance, and that thin walls cast
    shadows from both sides);
  - lamps give a soft warm glow.
  Before-and-after pictures of the front hall and back hall.
  Plan notes: one likely source: `game/art/room_shading.gd` draws "a faint warm patch of sun on the
  floor inside every exterior opening that faces the sun" (about lines 10-12 and 63), fixed, whatever the
  door is doing; the doors are `door_swinger.gd` (and PT21-3's sliding doors, which stay open). The sun and
  its shadows are set up in `game/match/world_backdrop.gd` and `ArtTheme`. Take the "before" pictures at the
  start of the task. Pictures: the front hall and back hall in both houses, doors shut and open, before and
  after.

- [x] **PT21-7 Receipt, simpler.** *(Done 2026-12-22: the receipt prints the user's layout line for line (BUSTS, no branch, served by, till, sign-off, thank-you or award details; `receipt_lines.cfg` gone); PT21-6's two redos (a lamp lights the wall behind it; inside leaves lap the jambs); frames in `autobuild/slice/pt21/PT21-7/`.)* Same style, less text. Remove NEIGHBOURHOOD BRANCH, SERVED BY, TILL, the
  flavour sentence ("Paid in full... Reluctantly.") and THANK YOU FOR FEUDING. Drop the detail lines under
  MVP and Butterfingers. Layout:
  ```text
                  CASH GRAB
      20 DEC 2026  11:46        No. 613174
      ------------------------------------
      RAID 1   ORANGE FAMILY    0-7   1:42
      RAID 2   ORANGE FAMILY    0-7   2:05
      FEUD TIME                       3:47
      ====================================
                         ■ GREEN  ■ ORANGE
      BUSTS                    9        16
      RESCUES                  8         9
      TIME IN JAIL          5:36      1:50
      ------------------------------------
      TOTAL BUNDLES            0        14
      ====================================
            [ WINNER · ORANGE FAMILY ]
      MVP ...................... SON (BOT)
      BUTTERFINGERS ............ DAD (BOT)
      ------------------------------------
        NO REFUNDS · NO RETURNS · NO MERCY
             ||| |||| || ||| ||||
  ```
  Plan notes: `game/match/results_panel.gd` (PT20-3's receipt) and `content/words.cfg` (the receipt
  words about lines 247-253: `receipt_branch`, `receipt_served`, `receipt_till`; remove the unused words
  too). PT20-3's rules still hold (black ink, the red stamp over the gap after TOTAL, the two team squares,
  the OFL monospace, the torn edges, "…" for long names, the same width, the buttons unchanged). Pictures:
  the receipt at 1366x768 and 1920x1080, and once with a long family name and three raids.

- [x] **PT21-8 Stamp sound.** *(Done 2026-12-22: the sound plays on the frame the stamp lands (`ResultsPanel.cues_between`), with the ink (full strength from that frame) and a 3 px paper jolt over 0.12 s; Kenney impactPunch_heavy_002 at the old level (REVIEW: listen); tested at 30 and 60 FPS in match_status_test.)* The WINNER stamp's sound plays early and sounds odd.
  - Replace it with a firm rubber-stamp thunk with a little paper slap. Use CC0 only, e.g. from
    Kenney's free "Impact Sounds" pack, or layer two CC0 sounds.
  - Play it on the exact frame the stamp hits the paper, not when the stamp starts moving, and show
    the ink and a tiny shake on that same frame.
  - Check the sync is within one frame, at both 30 and 60 FPS.
  Plan notes: the cause, found by the lookup: `ResultsPanel._process` (`results_panel.gd` about line
  1155) emits `sound(&"stamp")` when the stamp STEP STARTS, while the stamp scales down for `STAMP_SECONDS`
  before it lands (the step is added about line 847, the land is read about line 926). Emit it at the land
  instead. Kenney's Impact Sounds are already in the git-ignored `autobuild/Incoming/kenney/impact-sounds/`
  (CC0); log the files used in `ASSETS.md`. The sound is the `stamp` entry in `GameAudio`
  (`game/audio/game_audio.gd`, a `fixed` sound); keep its level matched. Test with the panel's own clock
  (`freeze_at` / `state_at`) at 1/30 s and 1/60 s steps: the sound, the ink and the shake fall on the same
  frame. No pictures (sound): it is checked by the test.

- [x] **PT21-9 Credits.** *(Done 2026-12-22: 12 lines in `CREDITS.md` and `content/credits.md` (the filing cabinet is unused, not credited); safe, bookcases, computer and sliding door marked modified; the coat hanger with its true licence, CC0 1.0.)* Add these to ASSETS.md and the in-game credits (CC BY 4.0, title, author, link):
  1. "Antique Iron Safe" by pixelgrapher -
  https://sketchfab.com/3d-models/antique-iron-safe-196cf0d3d5094b50874dbf51064a7d3e
  2. "Wooden Bookcases with Books" by Matthew Collings -
  https://sketchfab.com/3d-models/wooden-bookcases-with-books-d0618ac16b2a4a87b9b6c7d5e6765626
  3. "CC0 - Coat Hanger" by plaggy -
  https://sketchfab.com/3d-models/cc0-coat-hanger-ac64f37d1ece47f99fe5b50fdba1b1cf
  4. "Desktop Computer" by Tytan -
  https://sketchfab.com/3d-models/desktop-computer-561abc2fc95941609fc7bc6f232895c2
  5. "Reclaimed TV Stand / Furniture" by maxsbond.work -
  https://sketchfab.com/3d-models/reclaimed-tv-stand-furniture-1fd5aaf7ede3441986d193403aa36893
  6. "Sifonyer" by Renend Studio -
  https://sketchfab.com/3d-models/sifonyer-3526287617f649a3ad08ff419d323df4
  7. "Dakota 3-Drawer Chest / Modern Dresser" by uniboxtrade -
  https://sketchfab.com/3d-models/dakota-3-drawer-chest-modern-dresser-4083cde90f6747c0bdae03083e32a4cd
  8. "English Console 02" by Sketch Studio Mex -
  https://sketchfab.com/3d-models/english-console-02-37ea3878454a427cb9aa825fa507c546
  9. "File Cabinets-Freepoly.org" by Freepoly.org -
  https://sketchfab.com/3d-models/file-cabinets-freepolyorg-5baf2ce73afb40dc9d04035f2fbcfa6e (only if used)
  10. "Plastic Storage Cabinet | Crafted by jerovdl" by Jerovdl -
  https://sketchfab.com/3d-models/plastic-storage-cabinet-crafted-by-jerovdl-b52d7639719e4b4ab72ec5261d559e51
  11. "Wooden hook rack" by Sousinho -
  https://sketchfab.com/3d-models/wooden-hook-rack-b7928bccdd1344b79c0b67e7a9878016
  12. "Welcome mat" by Rylae Shylna -
  https://sketchfab.com/3d-models/welcome-mat-3b34ee3787584cb39301384ac45f63a8
  13. "Sliding Door" by ROY -
  https://sketchfab.com/3d-models/sliding-door-c8d08012886f49798a0fb5ffbd5b2feb
  Mark the computer (new screen) and the bookcase pack (split) as "(modified)".
  Plan notes: as PT19-11: `ASSETS.md`, `CREDITS.md`, `content/credits.md` and the in-game credits
  screen. The filing cabinet is imported but unused (PT21-1), so it is not credited unless something places
  it. Any other model a PT21 task changed (for example the safe with its plaque, or the sliding door cut to
  fit) is marked "(modified)" too. Kenney's impact sounds (PT21-8) and any new Poly Haven piece are CC0:
  logged in `ASSETS.md`.

- [x] **PT21-10 Full audit and speed check.** *(Done 2026-12-22: clip audit props 0, doors 0, lineup 0, ending 4v4 0 / 2v2 0; bundles 12 and bodies 11 are PT19-12's leftovers (bundles 14 -> 12), re-listed for the user; Low -0.2 to +0.2 ms from PT20-6 on every view (no cut); High faster everywhere; "Still low-poly" updated in PROGRESS.md and PLAYTEST.md.)* Run the clipping audit (doorways, door swings, landing spot,
  resting contact, duplicates) and fix everything it finds. Low FPS must not drop below the PT20 numbers.
  Update the "Still low-poly" list in PROGRESS.md.
  Plan notes: PT20-6's numbers are at the top of `PROGRESS.md`; measure as there (`render_stats.mjs` /
  `godot/tools/perf_probe.gd` against `autobuild/render_budget.json`, the busiest rooms and the street, High
  and Low). If Low drops: LODs, hide small props on Low, share materials. The audit is
  `autobuild/clip_audit.mjs` with `godot/tools/clip_audit.gd` and must end with zero findings; anything it
  cannot fix goes to the user as a list in `PROGRESS.md`.

## Playtest 22 (user, 2026-12-22): do these next, in this order

Written from the user's twenty-first playtest. **Order: PT22-1 first (it needs the Downloads files), then
PT22-2 to PT22-9**, which is the order they are listed in below (the loop takes the first open line). The
task text is the user's; the "Plan notes" under a task were added at the plan update (2026-12-22, quick
lookups, file:line as of then) and the planner's brief reads the code again. Planner and workers are Opus;
no task is tagged with a worker model. **Never tick a task the user would still see broken.**
**Pictures (the user, 2026-12-22):** only PT22-1, PT22-3, PT22-4, PT22-5, PT22-6, PT22-7 and PT22-8 may
capture them: one set at the end plus up to two redo rounds each (`PROMPT.md` says which views). PT22-2
(sound and timing) and PT22-9 (credits, audit, speed) take none. Where a task compares the houses, take the
same camera spot in both houses (mirrored), as in PT18-8. Save each task's final pictures in
`autobuild/slice/pt22/<task id>/` (committed) and list every path in `PROGRESS.md`. Every other PT22 task is
checked by tests, numbers and the clip audit. Where a task needs tests, add the checks to the existing test
files and raise their counts in `autobuild/test_baseline.json`. **Refresh the class list before each
commit**, as in PT18 to PT21: run `"$GODOT_BIN" --headless --path godot --import`, so a new or renamed
`class_name` is in `godot/.godot/global_script_class_cache.cfg` before the commit. Run the full `verify.mjs`
once at the end of each task.

**Assets:** CC0 first; CC-BY 4.0 with credit (the 2 new Sketchfab models, the user's choice; PT22-9 has the
credit lines); log every file in `ASSETS.md`; nothing paid, nothing behind a login (if a source needs one,
write exact steps in `BLOCKED.md` and carry on). Stay inside the P1-1 budgets on the GT 730M, High and Low
presets (PT22-9 measures it). Presentation never writes to the simulation and art never carries collision.
Files that go out of use stay in the repository (nothing is deleted); say in `ASSETS.md` that they are
unused. The characters stay as they are.

- [x] **PT22-1 Real shoes.** In C:\Users\Jampa\Downloads there are 2 .glb files from 22 Dec 2026: ankle
  boots and house slippers. Copy them (don't move) into the incoming folder and import them with the usual
  rules. Replace the four box "shoes" by the front door with the boots and the ones by the back door with
  the slippers, set neatly side by side on the floor beside each mat.
  Plan notes: done at the plan update (2026-12-22): both files were in Downloads, none missing, and
  they are copied (the originals left in place) into the git-ignored `autobuild/Incoming/sketchfab22/` as
  `ankle_boots.glb` and `house_slippers.glb` (each starts with the glTF header). Import each with
  `node autobuild/import_asset.mjs <src> --out=res://art/props/sketchfab/<name>.glb`, as in PT19-1 and
  PT21-1 (1 unit = 1 cm, textures at most 1024, triangle caps with `ModelLod`, real-world scale; write each
  one's triangle count, texture sizes and fitted box in `PROGRESS.md`). The source may be one shoe or a
  pair: place a left and a right (mirror one if need be), side by side, toes to the same side, resting on
  the floor (PT19-4's resting-contact check). The code-built boxes are `_shoes` in
  `game/art/furniture_dresser.gd` (about line 353), placed with `_lay(&"shoes", ...)` at the Front Hall
  (`build_house.gd` about line 770) and the Back Hall (about line 805); they sit beside the welcome mats
  (PT21-2) and must stay out of the doorway zones and the door swing and rest areas. Pictures: the front
  hall and the back hall in both houses from the same spots, plus a close-up of each pair.

- [x] **PT22-2 Stamp sync, like the newspaper.** The receipt's WINNER stamp sound still feels out of sync;
  the newspaper's "RICH!" stamp is right.
  - Make the receipt stamp work exactly like the newspaper's: the same drop time (STAMP_DROP 0.12 s),
    fully visible almost at once, the same sound file (page_stamp), and the sound on the frame it reaches
    full size.
  - Prepare the stamp when the receipt opens (draw it once invisibly), so its first real frame can't
    stall while the sound has already started.
  - Log frame times around the landing in a normal run on the GT 730M. If any frame near it takes over
    40 ms, find out why and fix it.
  Plan notes: the newspaper is `game/match/front_page.gd` (`STAMP_DROP` 0.12 at line 51; `_animate`,
  about lines 493-506: scale from `STAMP_FROM` to 1 over `STAMP_DROP`, alpha `clampf(u * 3.0, 0.0, 1.0)`,
  and `&"page_stamp"` appended on the frame `u` reaches 1). The receipt is `game/match/results_panel.gd`:
  `STAMP_SECONDS` 0.2 (line 86), `STAMP_FROM_SCALE` 1.6, `STAMP_AIR_ALPHA` 0.45 (PT21-8; the face is
  half-visible while it comes down), the cue `&"stamp"` (`cues_between`) played by `GameAudio` as
  `stamp_thunk` (`game/audio/game_audio.gd` about line 125), whereas the newspaper's `page_stamp` entry is
  at about line 103 (`res://art/audio/music/page_stamp.ogg`, -2 dB). Use the same numbers, the same shape
  and the same sound entry for the receipt (keep PT21-8's rule that the sound, the ink and the shake fall on
  the same frame, and its test at 30 and 60 FPS, updated to the new numbers). Leave `stamp_thunk` in place,
  unused. "Prepare the stamp": the first draw of the large scaled stamp text rasterises its glyphs and the
  first play of a sound loads its stream, so draw the stamp once invisibly (alpha 0, or off-screen) when the
  panel opens, and load the stream then (`GameAudio` preload) so neither happens on the landing frame.
  Measure with the windowed run on the GT 730M (`autobuild/render_stats.mjs` or a pilot that logs `delta`
  each frame from 0.5 s before to 0.5 s after the landing, in a real results screen after a match, not a
  frozen one); write the numbers in `PROGRESS.md`, and for any frame over 40 ms find the cause (font, shader
  or material compile, stream load, a mesh or texture first use, the end-of-match work on the same frame)
  and fix it. No pictures (sound and timing): it is checked by the test and the frame log.

- [x] **PT22-3 Receipt, more room.** It now feels small and cramped. Keep the same lines and wording, but
  make the paper taller and calmer:
  - about 1.5x the line spacing;
  - a blank line between each section;
  - wider side margins and slightly larger type;
  - more space around the stamp.
  It must still fit fully on screen at 1280x720, with the buttons visible.
  Plan notes: `game/match/results_panel.gd` (PT21-7's receipt) and its torn edges, rules and barcode
  (about lines 260-290 as of PT21). PT20-3's and PT21-7's rules still hold (black ink, the red stamp over
  the gap after TOTAL, the two team squares, the OFL monospace, "…" for long names, the same lines and
  wording, the buttons unchanged); the paper is taller, so the width may stay and the height is what grows.
  At 1280x720 the taller paper plus the buttons must fit: if it does not at 1.5x, scale the whole receipt to
  fit the screen (one scale for paper, type and stamp) rather than cut a line, and say what scale it ended
  at. Check 1366x768, 1600x900, 1920x1080 and 2560x1440 and the Retina 2x scale too, with a long family name
  and three raids (the longest case). Pictures: the receipt at 1280x720, 1366x768 and 1920x1080, and once
  with a long family name and three raids.

- [x] **PT22-4 Same world in the menu and on the street.**
  - The menu's passing car and some parked cars are still the old Kenney models (STREET_CARS /
    ALL_CARS in exterior_builder.gd). Every car, parked or driving, becomes the Sketchfab car in the four
    paints. Remove the Kenney cars from use.
  - The menu backdrop must show exactly the same exterior as a match: hedges, shrubs, doors, patio,
    balcony, bins, mailbox.
  - List anything that still differs in PROGRESS.md.
  Plan notes: `ExteriorBuilder.STREET_CARS` and `ALL_CARS` (`exterior_builder.gd` about lines 760-765,
  the Kenney sedan, van, SUV and hatchback) are still read by the parked cars (about lines 865-873: the
  slots, and the near car's mesh) and by `MenuBackdrop._build_car` (`menu_backdrop.gd` about lines 195-220,
  which picks one of `ALL_CARS` at random and paints it with the same function as the parked ones). The
  Sketchfab car is `SILVER_CAR` (about line 773), drawn with `car_paint.gdshader` in silver, deep blue, dark
  green and maroon (PT20-6; `_car_paint`). Make one list of paints and one way to draw a car; the menu's
  driving car picks one of the four paints from the seed and uses the same material. The match builds its
  exterior in `GameMain` (the shell, `ExteriorBuilder`, the dressing, `DoorSwinger`, the patio and balcony
  from PT20-4 and PT21-4, the bins and mailbox) and `MenuBackdrop.build(level, make_figure)` (line 72)
  builds its own: compare the two step by step and make the menu run the same builders with the same inputs
  (one function if it can be), so a change to a match exterior shows in the menu with no second edit; lights
  and sky may differ only if listed. A test that no code under `godot/game` loads
  `res://art/props/kenney/car_*`, and a test that the menu and a match produce the same exterior parts
  (counts and names). The Kenney car files stay in place, unused. Pictures: the menu view and a match view
  of the back garden and of the street, from the same camera spots, and each of the four paints.

- [x] **PT22-5 Hedges and shrubs, take two.** The PT21-5 change is too subtle to notice. The tall hedges
  must clearly read as clipped leafy hedges, not green walls:
  - a visibly bumpy, rounded top line and soft, uneven corners;
  - leaves breaking the outline along the top and edges, using the shrub or tree leaf textures on
    cards;
  - clearly darker shading lower down and deeper inside, a lighter sunlit top, and a dark strip of
    soil or stems at the base;
  - small colour variation along the length.
  Do the same for the low shrubs along the fences (varied size and rotation, no identical blobs).
  Collision unchanged; FPS within the limit. Take before-and-after pictures from the same spots, including
  the menu view and a match view of the back garden.
  Plan notes: PT21-5's work is in `exterior_builder.gd` (`_hedge`, about line 938 as of PT19;
  `HEDGE_HEIGHT` 380, `HEDGE_DEPTH` 160; the leaf texture `hedge_leaves.png` from `tools/make_foliage.gd`;
  the fence shrubs from `shrub_03` and `shrub_sorrel_01` in `res://art/props/polyhaven/`); read what PT21-5
  left and its notes in `PROGRESS.md` before changing it. Take the "before" pictures FIRST, at the start of
  the task, from the spots listed below. Make the change big enough to see from the player's chase camera at
  normal distance (judge from that distance, not from a close-up): the outline should be broken by leaf
  cards, with a clear value range (a light sunlit top, a dark base and inside) rather than a flat tint.
  PT21-5's cap was a few hundred leaf cards; keep within what the P1-1 budgets and PT21-10's FPS numbers
  allow (Low must not drop below PT21-10's) and use fewer or none on Low if need be, with the draw call and
  triangle counts written in `PROGRESS.md`. A fixed seed, so both machines and every run look the same.
  Pictures: before and after, same spots: the back garden in a match and in the menu view, the street side
  hedge and the fence shrubs, in both houses.

- [x] **PT22-6 Doors fit their frames.** There's a visible gap between the wooden doors, their frames and
  the wall openings. Size every frame to its opening exactly and every leaf to its frame, checked from both
  sides. Add an audit check: no gap over 0.5 cm between leaf, frame and wall.
  Plan notes: the frames are the shell's casing (`shell_builder.gd`, drawn round every opening) and
  the leaves are `game/art/door_swinger.gd`, which fits each leaf with its own gaps (`FLOOR_GAP` 1.5,
  `HEAD_GAP` 1.0, `EDGE_GAP` 1.0 cm, `MEET_OVERLAP`, `MEET_OFFSET`, and the front model's `FRONT_JAMB_X`
  cuts, about lines 28-60), so by construction a gap of 1 cm shows at the head and each jamb, and the wall
  opening and the casing are two further sizes. Measure first (from both sides, closed, at every doorway
  kind: interior, front, outer, and the sliding frames), write the gaps found in `PROGRESS.md`, then size
  the casing to the opening and the leaf to the casing so each gap is at most 0.5 cm (the leaf still must
  not clip the casing when it swings, or the floor). The new audit check goes in `autobuild/clip_audit.mjs`
  with `godot/tools/clip_audit.gd` (gap between leaf, frame and wall, closed, every doorway, both houses,
  both sides) and ends at zero findings. Pictures: each kind of door from both sides, shut, with close-ups
  at a jamb, the head and the meeting edge, in both houses.

- [x] **PT22-7 Real outside doors that open as you come.** The back door and the kitchen side door get real
  half-glazed hinged doors that swing INTO the room by themselves when anyone is within about 1.5 m, then
  close again after, like the inside doors (door_swinger).
  - Presentation only, no collision, the opening always passable, and the light patch fades with the
    door as before.
  - Remove the sliding glass panels that were parked over the staircase. Keep sliding glass doors only
    where both panels can park on clear wall.
  - No panel may overlap a stair, the furniture or another opening.
  Plan notes: PT21-3 gave every full-height climb-through opening and the back and side doors the
  sliding glass door (`door_swinger.gd`: `SLIDE_FRAME_MODEL`, `SLIDE_PANEL_MODEL`, about lines 28-44 and
  144-210; the printed line counts "sliding glass doors, n with both panels on one side, n frame only"); the
  back door is at `BACK_DOOR_X` (north wall) and the kitchen side door is G4 (`build_house.gd` about lines
  786-790), kinds `outer`. Find which panels park over a staircase (check every doorway against
  `build_house.gd`'s stair flights) and which sliding doors have a panel on a doorway, a window or
  furniture; the audit finds them (PT22-9 runs it again). A half-glazed hinged door: first look for a CC0
  model (Poly Haven, or Kenney), then the interior door model with its upper panel replaced by a glass
  surface (a window cut in code, with a thin frame round it), made so it shares the interior doors'
  materials and LODs. It swings INTO the room like `door_swinger`'s interior doors, using PT20-1's swing and
  rest areas (the clip audit), the same 1.5 m reach, spring and close timing; one leaf for a single door.
  The light patch follows the door as PT21-6 made it. The opening is never blocked (no collision; the sim is
  untouched). Say in `PROGRESS.md` which sliding doors are left and why each has clear wall for both panels.
  Check the guest sees the same doors. Pictures: the back door and the kitchen side door shut, half open and
  open, from inside and outside, in both houses, and every room where a sliding door was removed or kept.

- [x] **PT22-8 Kitchen colour pass.** *(Done 2026-12-22: the scheme is theme data (charcoal fronts, a darker plinth, `kitchen_handle` brushed bars, white stone `worktop`, an oak top on the island's east unit `kitchen_drawers_oak`), a generated pale grey 80 cm tile with a normal map (`tools/make_floor_tile.gd`), `fridge_steel` with its handles split into the darker `steel`, smooth warm white kitchen walls, oatmeal hessian rugs `rug/6`, Poly Haven `wooden_table_02` scaled evenly in plan (200 x 124.5) and fitted in height to the 120 top. Props audit 0. Two redo rounds (walls, fridge handles). 6 frames in `autobuild/slice/pt22/PT22-8/`. See PROGRESS.md.)* The kitchen's colours fight each other. Use one scheme:
  - charcoal-grey cabinet doors with brushed steel handles;
  - white stone worktops, with the island in the same finish and an oak top on its seating end;
  - pale grey large-format floor tiles instead of the terracotta ones;
  - a stainless-look fridge;
  - warm white walls and a neutral rug.
  Replace the plaid-cloth dining table with a plain wooden table (Poly Haven round_wooden_table_01 or
  wooden_table_02), keeping its blocker box, with the four dining chairs. Pictures of both kitchens from the
  same spots.
  Plan notes: the kitchen run and island are the kitchen-set pieces from PT21-2
  (`res://art/props/sketchfab/kitchen_set.glb`, `build_house.gd` `_furnish` about lines 595-610); their
  materials (matt doors, stone top, steel handles) are the set's own, so recolour them there (a material per
  surface, shared by every unit, one set for both houses). The floor is the theme's `floor_tile`
  (`art/theme/default_theme.tres` about line 691, `&"kitchen"`; the finish per room kind is in
  `art_theme.gd` about line 117): make a pale grey large-format tile (a texture made by a tool or a CC0
  texture from ambientCG or Poly Haven, with its normal map at most 1024, mipmapped) and use it for the
  kitchen only. The fridge is `res://art/props/sketchfab/fridge.glb`: a brushed stainless material
  (metallic, rough, a faint brushed normal) with a darker handle. The wall finish for the kitchen: warm
  white, as the rest of that room's dressing needs. The dining table is `dining_table` (`default_theme.tres`
  about line 720: the Poly Haven `dining_table.glb`, with its cloth) and is placed in `build_house.gd`
  (about line 602, blocker `Rect2(1740, 1180, 200, 140)`): replace it with `round_wooden_table_01` or
  `wooden_table_02` from Poly Haven (CC0: fetch with `node autobuild/fetch_polyhaven.mjs <slug> --res=1k`,
  import with `autobuild/import_asset.mjs` into `res://art/props/polyhaven/`; the cached file list says
  `wooden_table_02` exists; pick whichever fits the box without stretching), keep the blocker box exactly,
  and keep the four `dining_chair_02` round it. The kitchen rug is the one PT21-2 placed: make it neutral (a
  plain pale or oatmeal weave; the vault rugs are not in the kitchen and stay as they are). Keep the PT20-2
  duplicate rule, the PT19-3 doorway zones and the PT20-1 swing areas. Pictures: both kitchens from the same
  camera spots (PT18-8's), and one close-up of the island and the fridge.

- [x] **PT22-9 Credits, audit, speed.** *(Done 2026-12-22: both credits in CREDITS.md, `content/credits.md` (the in-game screen) and ASSETS.md, marked modified (split into single shoes); the doors, kitchen set and fridge credits now say modified too. Clip audit in three runs: props 0, doors/gaps/panels/lineup 0, ending 0; the same 23 old bundle and body lines as PT21-10 are listed for the user. Low within 0.2 ms of PT21-10 on every view. See PROGRESS.md.)* Add to CREDITS.md and the in-game credits (CC BY 4.0):
  1. "Lace Up Ankle Boots (Retopologized)" by billionlioe -
  https://sketchfab.com/3d-models/lace-up-ankle-boots-retopologized-a1e79294805a475695ec08abb626f12f
  2. "house slippers" by headless_christ -
  https://sketchfab.com/3d-models/house-slippers-ac25fc96e7ff4c138d8503b1072b7ea3
  Run the full clipping audit and the FPS check (Low must not drop), and update the "Still low-poly"
  list.
  Plan notes: as PT21-9 and PT19-11: `ASSETS.md`, `CREDITS.md`, `content/credits.md` and the in-game
  credits screen; mark either "(modified)" if the import changed it (mirrored, recoloured or cut). The Poly
  Haven table from PT22-8 and any other new CC0 piece are logged in `ASSETS.md`. The audit is
  `autobuild/clip_audit.mjs` with `godot/tools/clip_audit.gd` and now includes PT22-6's gaps and PT22-7's
  panel overlaps (a panel over a stair, the furniture or another opening); it must end with zero findings,
  and anything it cannot fix goes to the user as a list in `PROGRESS.md`. PT21-10's numbers are at the top
  of `PROGRESS.md`; measure as there (`render_stats.mjs` or `godot/tools/perf_probe.gd` against
  `autobuild/render_budget.json`, the busiest rooms, the kitchens, the back garden and the street, High and
  Low); Low must not fall below PT21-10's. If Low drops: LODs, hide small props or leaf cards on Low, share
  materials. Update the "Still low-poly" list in `PROGRESS.md` (and `godot/PLAYTEST.md`). No pictures.

## Playtest 24 (user, 2026-12-23): one look for the whole world, do these next, in this order

Pictures are allowed for all five (one set plus up to two redo rounds each; the views are listed in
`autobuild/PROMPT.md`). New textures are CC0 only (Poly Haven or ambientCG, 1k), fetched with
`node autobuild/fetch_polyhaven.mjs <slug> --res=1k` or by hand from ambientCG, each with an ASSETS.md row
and a credit line as the earlier textures have. Files that go out of use stay in the repository (nothing is
deleted). Art never carries collision (DECISIONS). PT24-3 is big: it may take several sessions, left `[~]`
with a note of what is done, rather than ticked early.

- [x] **PT24-1 Look Bible.** *(Done 2026-12-23: `LOOK.md` rules L1-L8, palette and density figures; STYLE.md links; swatch sheet `autobuild/slice/pt24/PT24-1/palette_swatches.png`. See PROGRESS.md.)* Write LOOK.md, one page of rules every 3D asset must follow:
  - "believable, not photoreal": real proportions and materials, tidy and simplified;
  - one wear level: lived-in but tidy (no grime, no dirty textures);
  - soft rounded edges on everything;
  - one colour palette: warm whites, oak, walnut, charcoal, brushed steel, sage and muted accents. The
    family greens and oranges are for family items only;
  - texture density: the same grain size everywhere, about 512 px per metre for props and 256 for big
    surfaces;
  - no lighting or shadows painted into textures.
  STYLE.md links to it.
  Plan notes: put LOOK.md at the repository root beside STYLE.md, one page. Give each rule a number a check
  can test (PT24-4 reads them): the palette as named colours with hex values (warm white, oak, walnut,
  charcoal, brushed steel, sage, and three or four muted accents; the family colours are the theme's,
  `godot/art/theme/default_theme.tres`, named but reserved for family items); the density as texels per
  metre with the allowed range (say 512 ± 50 % for props, 256 ± 50 % for big surfaces, and which surfaces
  count as big: walls, floors, ceilings, worktops, fences, paving, roofs, lawn); "soft edges" as a bevel or
  rounded corner of at least about 0.5 cm on any corner a player can see, or smooth shading across it; the
  triangle budgets copied from STYLE.md "Budgets (P1-1)" (furniture and props 2k typical, 6k hero, at most 2
  materials); "not floating" as resting within 0.5 cm of what it stands on or hangs from. STYLE.md gets a
  link at the top of "3. The house" and in "Budgets". Where LOOK.md and STYLE.md disagree, say which wins
  (LOOK.md for 3D assets; STYLE.md keeps the figures, motion and lighting). No code. Picture: one swatch
  sheet of the palette (a frame or a small image made from the hex values), saved with the others.

- [x] **PT24-2 Material library.** *(Done 2026-12-23: 29 materials in `godot/art/materials/` from `MaterialLibrary.SPECS`; the theme's shell, exterior and code-built surfaces point at them; sample board, kitchens and street in `autobuild/slice/pt24/PT24-2/`. See PROGRESS.md.)* Build about 20 shared materials from CC0 textures (Poly Haven or
  ambientCG, 1k): light oak, walnut, charcoal-painted wood, white paint, plaster, brick, pale stone tile,
  white stone worktop, brushed steel, chrome, black metal, grey fabric, green fabric, leather, ceramic,
  glass, rubber, grass, soil, paving.
  - Big surfaces (walls, floors, worktops, fences, paving) use world-projected textures, so the grain is the
    same size everywhere.
  - Each material is used everywhere it fits.
  Plan notes: some of these are already in `godot/art/textures/` (oak_veneer_01, brick_wall_001,
  painted_plaster_wall, concrete_pavement, floor_tiles_06, kitchen_tile, granite_004a, rough_linen,
  poly_wool_herringbone and others): reuse what fits before fetching anything new. Put the library in a new
  folder `godot/art/materials/`, one `.tres` StandardMaterial3D per material with a plain name
  (`light_oak.tres`, `brushed_steel.tres`, ...), plus one small script or list that names them all so the
  style gate (PT24-4) can tell a library material from any other. Plain colours and metals (white paint,
  chrome, black metal, rubber, glass) may be untextured, with roughness and metallic set. Big surfaces use
  world triplanar (`uv1_triplanar` and `uv1_world_triplanar`, as `exterior_builder.gd` about line 1068 and
  parts of `default_theme.tres` already do) with the scale set from LOOK.md's density; it works on the
  Compatibility renderer. Colour-grade each texture to the LOOK.md palette (in the material's albedo colour,
  or a graded copy of the image, never by overwriting the original file). Then point the existing users at
  the library: the theme's surfaces (`default_theme.tres`), `exterior_builder.gd`, `shell_builder.gd` and
  the code-built pieces; the models are PT24-3. Watch texture memory (STYLE.md: at most 256 MB) and the Low
  preset; 1k images, mipmaps on, VRAM-compressed as the existing ones import. Picture: a sample board (each
  material on a sphere and on a 1 m tile, same light, same camera), plus the kitchen and the street.

- [x] **PT24-3 Re-texture every model.** *(Done 2026-12-23: `godot/art/materials/model_materials.cfg` maps 70 placed models (single-finish ones to library materials, mixed atlases kept as graded copies), applied by `MaterialLibrary.for_model` where models load; before/after in `autobuild/slice/pt24/PT24-3/`. See PROGRESS.md.)* Go through every imported model and the code-built pieces.
  - Swap each model's own textures for library materials where the shape allows it.
  - Where a model needs its own texture (books, the computer screen, pictures), keep it, but colour-grade it
    to the palette and remove baked-in shadows and grime.
  - Write a table in PROGRESS.md: model, materials used, what was kept and why.
  Plan notes: there are about 127 `.glb` models under `godot/art/props/` (polyhaven, sketchfab, kenney) plus
  the code-built furniture (`godot/game/art/furniture_*.gd`, `build_house.gd`, `shell_builder.gd`,
  `exterior_builder.gd`). List them first (models actually placed in a match or the menu first; unused ones
  last, and say which are unused). The swap is done where the model is loaded (a material override per
  surface, keyed by surface name or by its old material), not by editing the `.glb` files, so a re-import
  keeps it; one helper for this, used everywhere. A model with several surfaces may map each to a different
  library material. Kept textures: grade a copy (lighter shadows, no grime, palette tint), keep the original
  file. The Kenney low-poly pieces still on STYLE's "Still low-poly" list (`godot/PLAYTEST.md` "Still
  low-poly") get library materials too. The table in PROGRESS.md is the whitelist PT24-4 reads, so give it a
  fixed form (model path, surfaces -> materials, kept textures and why). Watch the draw calls per room
  (STYLE: at most 60 for dressing): sharing materials should lower them. Pictures: every room in both houses
  from PT18-8's camera spots, the back garden and the street, before (taken first, at the start) and after.

- [x] **PT24-4 Style gate.** *(Done 2026-12-23: `godot/tools/style_gate.gd` + `style_predicates.gd`, `== Style gate ==` in verify, 0 problems over the 3v3 match world and the menu car; code boxes bevelled (`SoftBox`), dressing colours and rugs on the palette, waivers in `model_materials.cfg`; after frames in `autobuild/slice/pt24/PT24-4/`; REVIEW: triangles rose ~12k in two gate views, cam_railing_backed capped at the per-view 300k. See PROGRESS.md.)* An automatic check in the audit that flags any asset breaking LOOK.md: texture
  density out of range, material not from the library (unless whitelisted in the table), over its triangle
  budget, missing soft edges, or floating. It reports each problem by name; fix everything it finds.
  Plan notes: the audit tools are `godot/tools/clip_audit.gd` and `godot/tools/audit_predicates.gd` (the
  predicates are pure, so they can be tested); add the gate beside them as its own tool, run from
  `autobuild/verify.mjs` like the others, over a built match world (both houses, the garden, the street) and
  the menu backdrop. Per mesh instance: density = texture size against the surface's UV area to world area
  (triplanar surfaces from their scale), checked against LOOK.md's range for its kind; material from the
  library list or whitelisted in PROGRESS.md's PT24-3 table; triangles against the STYLE.md budget for its
  kind; soft edges, a simple test (for example: code-built boxes must come from a bevelled-box helper, and
  imported meshes are flagged when a large share of their edges are hard 90° corners with split normals);
  floating, the lowest point against the floor or surface below (a ray down, within 0.5 cm), skipping things
  that hang (pictures, lamps, curtains) by a list. Each problem printed with the node's name, the model
  path, the rule number and the measured value; the gate fails when there are any. Tests for the predicates
  in `godot/tests/`. Fix everything it finds (with bevels, materials or placement), or whitelist with a
  reason in the table when the rule cannot apply. Pictures: before and after of every asset it made you
  change.

- [x] **PT24-5 One colour grade.** *(Done 2026-12-23: Filmic, white 6, contrast 1.05, saturation 0.95, set only by `WorldBackdrop.apply_grade` from the theme, so match, menu and ending share one grade; UI colours moved toward the palette; Low frame time unchanged; before/after in `autobuild/slice/pt24/PT24-5/`. See PROGRESS.md.)* A single tonemap and colour grade for the match, the menu and the ending
  scenes, so indoors, outdoors and UI feel like one world. Take before-and-after pictures from the same
  spots: front hall, kitchen, bedroom, study, garden, street, menu. FPS on Low must not drop.
  Plan notes: the match's Environment is built in `godot/game/match/world_backdrop.gd` (about line 155:
  tonemap, exposure and white point from the theme, `art_theme.gd` about line 302; today linear, exposure 1,
  white 1); the menu reuses it through `WorldBackdrop.apply_mood` (`menu_flow.gd` about line 372); find
  whether the ending scenes (`end_set.gd`, `end_flow.gd`, the front page) build their own, and make all
  three use one grade from one place in the theme. Use what the Compatibility renderer supports (tonemap
  mode, exposure, white point, the adjustments: brightness, contrast, saturation, and a colour-correction
  texture if it works there); check each one actually changes the picture there before relying on it. Indoor
  and outdoor lights may need small changes so both sit well under one grade; say what moved. The UI is not
  tonemapped: bring the UI colours (`UiTheme`) toward LOOK.md's palette so the menus match, keeping contrast
  for reading. FPS on Low: measure before and after with the same tool and settings PT22-9 used
  (`render_stats.mjs --args="--quality=low"`, windowed, 3v3, the same views) and say both numbers; it must
  not drop. Pictures: before (taken first) and after from the same spots: front hall, kitchen, bedroom,
  study, garden, street, menu, plus the ending's front page.

## Playtest 26 (user, 2026-12-25): grey suburban map, do these next, in this order

There is no Playtest 25 (the number is skipped). This work lives on the branch `suburban-map` in its own
folder (`C:\Users\Jampa\cashgrab-suburban`), never on `claude/autobuild-v2` unless the user asks (DECISIONS
2026-12-25). The user approved an underground basement jail for this map and a second map (DECISIONS
2026-12-25; the basement was in "Backlog: after the playtest"). Pictures: only PT26-4 takes them (one set);
PT26-1 to PT26-3 are proved by tests and probe numbers. Nothing is deleted.

Rules for all tasks (the user's words):
  - The current house (content/levels/house.tres) stays the default map and must not change in layout,
    looks or play. All existing tests stay green.
  - The new map is a grey test version: plain boxes, flat colours by room purpose (cash yellow, jail
    red, halls blue, kitchen teal, garage grey). Only the few plain furniture boxes needed for cover. No
    models, dressing or texture work.
  - Tune nothing for the new map without reporting it: speeds, jump, jail time and round time stay the
    same.
Plan notes for all four: "must not change" is checked, not assumed: re-running `tools/build_house.gd` must
leave `godot/content/levels/house.tres` byte-identical, and the full verify's house numbers (render
counters, bot_match, clip and style audits) stay inside their budgets. Any number the new map needs that
differs from the house's (a tuning value, a stair size, a margin) goes in PROGRESS.md and DECISIONS.md with
the reason. The grey map is a test map: it is exempt from LOOK.md and the style gate (PT24-4); run the gate
on the house only and say so in DECISIONS. Words the player reads go through `Words.say` as the neighbouring
lines do. Refresh the class list before each commit.

- [x] **PT26-1 Second map in the game.** Make the level a choice instead of the fixed MatchLevel.LEVEL_PATH:
  "House" (default) and "Suburban (grey)". Add a Map picker to Play solo and to the host's lobby, beside the
  bot difficulty. The host's choice reaches every guest before the match loads, and guests see the map name
  in the lobby.
  Plan notes: `MatchLevel.LEVEL_PATH` (`godot/game/match/match_level.gd` line 22) is read by
  `game_main.gd` (about line 404), `menu_flow.gd` (about line 340), several tools and tests. Keep the
  constant as the house's path (the tests and tools use it) and add one small list of maps in `MatchLevel`
  (id, the name shown, level path), with House first and the default; the match and the menu backdrop load
  the chosen one. The suburban entry's file is `res://content/levels/suburban.tres`, which PT26-2 makes:
  until it exists the picker leaves that entry out, so test the plumbing with the list itself (a choice by
  id gives its path; an unknown id falls back to House). The lobby: `godot/net/lobby_state.gd` is at wire
  version 14; add the map as one byte after the bot difficulty (as PT14-8 did, version 15), clamped, House
  when missing, and a guest that reads it shows the map's name in the lobby (`lobby_panel.gd` builds the
  difficulty picker about line 217; the map picker goes beside it, host only, a plain label for guests). The
  guest must load the host's map, not its own default: the match start that guests receive carries it. Play
  solo gets the same picker beside its difficulty. Remember the last pick the way the difficulty is
  remembered, if it is. `tools/bot_match.gd` already takes `--level=<path>`. Tests in `godot/tests/`: the
  lobby round trip with the map byte (and an old version-14 message giving House), the list's default and
  fallback, and that a host's pick reaches a guest's match start.

- [x] **PT26-2 Build the suburban level** with its own generator and its own level file; do not edit
  build_house.gd's output. Allow floors below the ground (basement floor is 360 under the ground). Units are
  cm. x and z are in the same frame as house.tres; y below is relative to the ground, so add the level's
  ground height (300 today). House B is this house turned half round about x=3640, z=1860, like today. Keep
  today's lot, fence, gate and crossings. Walls are 30 thick, centred on the room edges below. Storey 360,
  ceilings 320, slabs 40.
  - Rooms as x, z, width, depth (wall centre lines):
  - Ground (y 0): Garage 1045,440,690,1090. Front hall 1735,680,690,850. Kitchen 1735,1530,690,850.
    Back hall 1045,1530,690,850.
  - Upstairs (y 360): Study (cash) 1045,680,690,850. Landing 1735,680,690,850. Bedroom (cash)
    1735,1530,690,850. Back landing 1045,1530,690,850.
  - Basement (y -360): Jail 1045,1530,1000,850. One room, no other basement rooms.
  - Doorways 240 wide, 240 high, centred at x,z:
  - Ground: garage front 1390,440 (480 wide, 260 high, always open). Front door 1950,680. Garage/front
    hall 1735,1150. Garage/back hall 1480,1530. Front hall/kitchen 1950,1530. Back hall/kitchen 1735,1900.
    Kitchen side door 2425,1900. Back door 1180,2380.
  - Upstairs: landing/study 1735,1150. Study/back landing 1480,1530. Landing/bedroom 1950,1530.
    Bedroom/back landing 1735,1900. Outside stairs door 1180,2380. Study window 1390,680: passable, sill 60
    above the floor, opening 220 high.
  - Basement: cellar door 1570,2380.
  - Stairs: 12 steps of 30 up and 48 along (48 deep, as in the current house), 240 wide. Footprint x,
    z range, and the direction they climb:
  - Front stairs, ground to landing: x 2170-2410, z 815-1391, climbing +z.
  - Back stairs, ground to back landing: x 1060-1300, z 1665-2241, climbing -z.
  - Jail stairs, basement to back hall: same footprint and direction, directly under the back stairs,
    with 300 headroom, walled along their open side.
  - Outside stairs: x 464-1040, z 2395-2635, climbing +x to a platform x 1040-1320, z 2395-2635 at y
    360.
  - Cellar steps, basement to back yard: open pit x 1450-1690, z 2395-3071. Flat at the bottom to z
    2495, then climbing +z to the ground.
  - Low rails, 100 high, round the stair holes upstairs.
  - Garage climb: bin x 892-1012, z 320-440, 120 high. Shed x 867-1017, z 450-690, 240 high. Flat
    garage roof with its top at y 360, from z 422 to the study wall.
  - Simple pitched roof, decoration only. Today's balcony and patio are not on this map.
  - Keep at least 120 clear at the top and bottom of every indoor stair.
  (Numbers updated by the user 2026-12-25: 48-deep steps and the rooms, openings, stairs and garage
  climb above replace the first draft's 40-deep steps.)
  Before ticking, prove by a test that a body can walk or climb: front door to each cash room by both
  inner stairs, the outside stairs, the garage climb into the study, and the jail by both ways, in both
  houses. If a size above cannot work with the game's own rules, make the smallest change that does and list
  it in PROGRESS.md.
  Plan notes: read the room numbers as the room's corner on its low-x and low-z wall centre lines,
  then its width (x) and depth (z): the garage spans x 1045-1735, z 440-1530, the back rooms z 1530-2380,
  and the doorways sit on those lines (the front door at z 680, the back door at z 2380, the side door at x
  2425). The 120 clear: the front stairs leave 120 between the front hall's inside wall face (z 695) and
  their foot (z 815), and 124 between their top (z 1391) and the landing's back wall face (z 1515); the back
  stairs 120 (z 1545 to 1665) and 124 (z 2241 to 2365); check the jail stairs the same way in the basement.
  The house fits inside House A's 2090 square at (350, 350) (`tools/build_house.gd`: `HOUSE_A_X`/`HOUSE_A_Z`
  350, outer face 2440), so the lot (7280 x 3720, a whole number of 40-unit cells, WORLD_AUTHORING §11), the
  fence, the gate and the crossings can come from the same code as today. World heights: ground floor at y
  300, upstairs 660, basement floor -60. Write the generator as `godot/tools/build_suburban.gd` writing
  `godot/content/levels/suburban.tres` (the same `LevelDef`: zones, teams, collision, walkable surface,
  doorways, furniture boxes); reuse build_house.gd's pieces by calling them or by moving shared code into a
  helper both use, as long as the house's output stays byte-identical. House B stamped by the same turn as
  the house (`LOT - (A + local) - size`, build_house.gd about line 1366), so both copies sample the grid at
  the same phase; check with `tools/symmetry_probe.gd` (pointed at the new file) that both houses give the
  same stance count. Things to check first, because the house never needed them: the ground today is one
  flat slab at y 300 everywhere (`_ground()`), so the basement and the cellar pit need holes in it; the
  walkable fill, the zones and the camera must accept floors below the ground and below y 0; the house's
  indoor flights are solid to the floor below, but the back stairs here have the jail stairs under them, so
  their underside is open with 300 headroom over every jail tread. The stair run is 48, the house's own
  (`RUN`, build_house.gd line 26), so each flight is 576 long; WORLD_AUTHORING §11 asks for a standable
  tread depth of `run - 20` of at least one cell (40), which 48 meets as it does in the house. If anything
  still does not fit (a doorway, a headroom, a clearance the body of radius 20 and height 180 cannot pass),
  make the smallest change that works and list it in PROGRESS.md with the number before and after. The look:
  plain boxes in flat colours by room purpose (cash rooms yellow, jail red, halls and landings blue, kitchen
  teal, garage grey; walls, floors and the roof plain), no models and no dressing; the house's builders
  (`shell_builder.gd`, `exterior_builder.gd`, `furniture_dresser.gd`, `minimap_outline.gd`,
  `world_backdrop.gd` all know the house) must not dress this map, so the world for this level is drawn by
  one small plain-box builder. The few cover boxes are furniture boxes in the level file. The pitched roof
  and the rails are drawn; the rails block, the roof has no collision. The proof: a test in `godot/tests/`
  that walks the level's own walkable surface (the routes bots and the validator use, with the step, jump
  and vault the game allows) from each front door to the study and the bedroom by the front stairs and the
  back stairs, by the outside stairs, by the garage climb through the study window, and into the jail by the
  jail stairs and by the cellar steps, for House A and House B; and the content validator passes on the new
  file (escapability: the jail has a way out both ways).

- [x] **PT26-3 Rules and bots on the new map.** Cash, spawns, home, jail, capture and rescue all work there,
  1v1 to 4v4. A jailed player is held in the basement and can be rescued by either way in. Bots raid,
  defend, carry home, jail and rescue using the inner stairs, outside stairs and both jail entrances. Bots
  do not need to use the garage climb yet. The camera must not go through the ground or get stuck in the
  basement or on the stairs. Run bot matches on both maps and report in PROGRESS.md: wins per house, how
  long raids last, how long rescues take, any stuck bots, and how often one guard covers both jail
  entrances.
  Plan notes: the rules read the level's zones and teams (`MatchLevel.new(variant, path, team_size)`),
  so first list what the house hard-codes that this map lacks (safe variants, cash placement per team size,
  spawns, the jail's door and pen, the home zone) and give the new level file its own; nothing in the
  house's numbers moves. Jail: held in the basement room, released by a rescuer reaching it by the jail
  stairs or the cellar door (both in the same test). Bots: the nav graph is built from the walkable surface
  (`sim/ai/nav_graph.gd`), so the inner stairs, the outside stairs and both jail entrances should appear as
  routes; if the bot director has house-specific picks (named rooms, a single jail door, the balcony), make
  them read the level instead, and give the jail guard both entrances to choose from. Leaving the garage
  climb out of bot routes is allowed. Camera: check the rig against the basement ceiling, the cellar pit and
  the stair under-sides (the house's camera checks, `--capture-chase`, give the views; add the basement, the
  jail stairs, the cellar steps and the outside stairs). Bot matches: `tools/bot_match.gd` headless as
  `autobuild/verify.mjs` runs it (about line 135), with `--team-size=N` and
  `--level=res://content/levels/suburban.tres`, for 1v1 to 4v4 on the new map and the same seeds on the
  house, and report the five numbers per size and map in a table in PROGRESS.md; "one guard covers both jail
  entrances" means one defender is the nearest to both doors at once, counted as a share of the time someone
  is jailed; add the counters to bot_match if they are missing. Tests in `godot/tests/`: jail and rescue
  both ways, capture in the basement, and a 1v1 and a 4v4 bot match on the new map that finish without a
  stuck bot.

- [x] **PT26-4 Playable build.** Run the full verify on both maps, a host-and-guest network check on the new
  map, and Low and High frame cost against the current house. Take one set of pictures of the grey map
  (street, each room, basement, back yard), allow them in autobuild/PROMPT.md, look at them and fix anything
  broken. Update PLAYTEST.md with how to pick the new map and what to look for.
  Plan notes: planner: the user allows this task pictures (playtest 26) although the lists in
  `autobuild/PROMPT.md`, `autobuild/PLANNER_PROMPT.md` (two places) and DECISIONS.md's testing-diet line
  still name the PT24 tasks; name the views in the brief, and the worker's first step is to switch those
  lists to PT26-4 only, folder `autobuild/slice/pt26/PT26-4/`. One set: the street, each room in House A
  (and the same rooms in House B where the two could differ: at least the basement and the cash rooms), the
  basement with the jail stairs and the cellar door, the back yard with the outside stairs, the cellar pit
  and the garage climb; retake only a picture whose fix changed what it shows. Verify on both maps:
  `node autobuild/verify.mjs` as today (the house), and the map-dependent parts again on the new map (a
  level option for verify or for the steps it runs: bot_match, the content validator, net_smoke, the clip
  audit); budgets for the new map are new entries, the house's stay as they are. Network: net_smoke or the
  two-instance case with the host picking "Suburban (grey)", the guest loading it and reaching the match.
  Frame cost: `render_stats.mjs` with `--args="--quality=low"` and with High, windowed, 3v3, the same
  settings PT22-9 used, on the house and on the new map, both numbers in PROGRESS.md. PLAYTEST.md: the
  players' handout `godot/PLAYTEST.md` gets a short section on picking the map in Play solo and in the
  host's lobby, and what to look for (getting stuck, the stairs, the jail both ways, the garage climb, the
  camera underground); say that `play-suburban.cmd` in the suburban folder starts this copy of the game.

## Playtest 27 (user, 2026-12-25): suburban map, simpler stairs, do these next, in this order

Branch `suburban-map` only, in `C:\Users\Jampa\cashgrab-suburban`; never `claude/autobuild-v2` (DECISIONS
2026-12-25). Pictures: only PT27-2 takes them (one set plus one redo; the views are listed in
`autobuild/PROMPT.md`); PT27-1 is proved by tests. Nothing is deleted from the repository (the old layout's
pieces are taken out of the generator, not files removed).

The user's feedback: the stairs stand in the middle and leave dead gaps, the way into the basement is a
narrow squeeze, too many stairs share one corner, there should be only one way upstairs from outside, nobody
in the jail should be able to see people in the house above, and rooms with stairs should have a use. All
the Playtest 26 rules still apply: House stays the default and unchanged, the map stays plain and grey, and
nothing is tuned without reporting it.

- [x] **PT27-1 Rebuild the suburban layout.** Same frame and units as PT26-2: cm, y relative to the ground,
  walls 30 thick on the room lines, House B turned half round. The room lines stay as built, except the
  jail. Anything not listed stays as it is.
  - Room names and uses: Garage. Living room (was front hall). Kitchen. Laundry room (was back hall).
    Upstairs: Study (cash), Playroom (was landing), Bedroom (cash), Kids' room (was back landing).
  - Jail: 1045,1530,1100,850 (x, z, width, depth). Still one room.
  - Remove: the outside stairs, their platform and door, the old straight inner stairs, the old jail
    stairs and the old cellar pit.
  - Doorways, 240 wide unless noted (x,z). This is the full list:
  - Ground: garage front 1390,440 (480 wide). Front door 1910,680. Garage/living 1735,1150.
    Garage/laundry 1480,1530. Living/kitchen 1950,1530. Laundry/kitchen 1735,1900. Kitchen side door
    2425,1900. Laundry back door 1565,2380.
  - Upstairs: study/playroom 1735,1150. Study/kids 1200,1530. Playroom/bedroom 2270,1530. Bedroom/kids
    1735,1900. Study window 1390,680, as built. It is the only way upstairs from outside.
  - Basement: cellar door 2000,2380.
  - Front stairs, L-shaped, in the living room corner. Steps are 48 deep and 30 high:
  - 3 steps climbing +x: x 2046-2190, z 695-895, tops 30, 60, 90.
  - Corner platform: x 2190-2410, z 695-895, top 120.
  - 8 steps climbing +z: x 2190-2410, z 895-1279, tops 150 to 360.
  - Solid to the floor. The space behind, x 2190-2410, z 1279-1515, is a closed box up to the ceiling.
  - Hole upstairs: x 2190-2410, z 835-1279.
  - Back stairs, the same shape turned half round, in the laundry corner:
  - 3 steps climbing -x: x 1424 down to 1280, z 2165-2365.
  - Corner platform: x 1060-1280, z 2165-2365, top 120.
  - 8 steps climbing -z: x 1060-1280, z 2165 down to 1781, tops 150 to 360. Open underneath, 60 thick,
    with a 20 thick side wall x 1260-1280 from the floor up to the treads.
  - Hole upstairs: x 1060-1280, z 1781-2225.
  - Basement stairs, directly under the back stairs, closed in by walls:
  - Doorway in the side wall, facing +x: x 1260-1280, z 1563-1763, 200 wide, 240 high. The rest of
    that wall, z 1545-1781, goes up to the ceiling.
  - Behind it a flat floor at y 0: x 1060-1260, z 1545-1781.
  - 8 steps going down +z: x 1060-1260, z 1781-2165, tops -30 to -240.
  - Corner platform: x 1060-1260, z 2165-2365, top -270.
  - 2 steps down +x into the jail: x 1260-1356, z 2165-2365, tops -300 and -330.
  - In the jail, a wall x 1260-1280, z 1545-2165, floor to ceiling, hides the stairs. The space under
    the flat floor is solid.
  - Hole in the laundry floor: x 1060-1260, z 1781-2165.
  - Rails upstairs: 100 high on the open side and the low end of each hole, stopping 96 before the
    top.
  - Cellar steps: pit x 1880-2120, z 2395-3071. Flat at the bottom to z 2495, then climbing +z to the
    ground.
  - Garage climb: as built.
  - Plain furniture boxes, clear of all routes: car in the garage x 1300-1480, z 600-1020. Sofa in the
    living room against the garage wall. Island, fridge in the kitchen. Two washers in the laundry against
    the kitchen wall, z 1610-1770. Shelf in the playroom. Bed in the kids' room. Desk in the study and bed
    in the bedroom, as built if they still fit. Keep 200 clear in front of every door and stair.
  - Appearance: no slivers, stray edges or see-through gaps where stairs, rails, walls and floors
    meet. Stair sides and closed boxes are flush with the walls.
  - Proof: update the route tests. In both houses a body walks, without jumping, front door to each
    cash room by both stairs, and in and out of the jail both ways, and it gets into the study by the garage
    climb. Also test that there is no other way upstairs from outside, and that no standing place in the
    jail has a clear line to a body in the garage or laundry room. If a size cannot work with the game's
    rules, make the smallest change that does and list it in PROGRESS.md.
  Plan notes: the generator is `godot/tools/build_suburban.gd` (it writes
  `game/blockout/suburban.tscn`; `node autobuild/build_levels.mjs suburban` rebuilds and bakes
  `content/levels/suburban.tres`); `house.tres` must come out byte-identical, as PT26-2 checked. The proof
  tests are `godot/tests/suburban_level_test.gd` (routes on the baked surface and a driven body) and
  `suburban_match_test.gd`; replace the outside-stairs and old-stairs routes in them, do not just add. The
  room names are the suburban level's zones and labels only (the house's names stay). "No other way upstairs
  from outside": on the baked surface, with the study window closed, no upstairs stance is reachable from a
  yard stance without passing through a ground-floor doorway; with it open, the garage climb is the only
  route that does not pass through the front stairs or the back stairs. The jail sight test: from every
  standing place in the jail at eye height, a ray to the head and chest of a body standing anywhere in the
  garage and the laundry room is blocked (by the level's collision; drawn-only pieces do not count). The
  outside stairs' zone (`outside_stairs_<side>`, a raid way, `build_suburban.gd` about line 324) goes with
  them, as does the PT26-2 20-thick wall beside the old jail stairs. Read the numbers as written and check
  these first, before building, because they are tight (say what was found in PROGRESS.md):
  - the car (z 600) is 145 from the garage front's inside face (z 455), inside the 200 that must stay
    clear in front of a door; if the garage front counts as a door, the smallest change is to move the car
    back to start at z 655;
  - the upstairs floor still covers the front stairs' corner platform from z 695 to 835 and the back
    stairs' from z 2225 to 2365: headroom there is 200 over the 120 platform (the floor's underside at 320),
    enough for the body (180) but check the camera there;
  - the basement corner platform (top -270) and the two steps into the jail (tops -300 and -330) sit
    under the laundry floor (underside -40) and the back stairs' first steps: headroom 230 to 260;
  - the hole in the laundry floor is the space under the back stairs' flight, closed from the laundry
    by the 20-thick side wall, so it must not show as a gap from the laundry or from above;
  - the old pit's place (x 1450-1690) becomes lawn again, and the laundry back door (x 1445-1685)
    opens onto it;
  - the stair widths are 200 (the short flights and platforms, z 695-895 and 2165-2365) and 220 (the
    long flights), not PT26's 240.
  "Without jumping": the driven body uses walk and the step allowance only (the garage climb is the
  one place a jump or vault is allowed, as built). Appearance: since there are no pictures in this task,
  check the joins by numbers in the generator (each stair side, closed box and rail ends on a wall face or a
  tread, no gap or overlap over 1 cm), and PT27-2's pictures look at them.

- [x] **PT27-2 Bots, camera and pictures.** *(Done 2026-12-25: no stuck bots on the new map at 2v2-4v4, the house's matches unchanged; 28 pictures in `autobuild/slice/pt27/PT27-2/`. See PROGRESS.md.)* Fix the bots for the new routes, including any that pace on the
  cellar steps. Remove the outside stairs raid way. The camera must stay out of walls and the ground on
  every stair, under the back stairs and in the jail. Repeat the PT26-3 match comparison at 2v2, 3v3 and 4v4
  and show it beside the PT26 numbers: raid time, rescue time, how many prisoners are freed, stuck bots, one
  guard nearest to both jail entrances, and how often each cash room is robbed. Run the full verify on both
  maps and a host-and-guest check. Pictures are allowed for this task only, one set plus one redo: each
  stair from its foot and its top, the basement doorway, the jail towards both ways in, every room, and the
  back yard. Look at them and fix anything that looks broken. Update PLAYTEST.md.
  Plan notes: the PT26-3 comparison is `node autobuild/map_compare.mjs` (4 seeds per size and map)
  with its table in PROGRESS.md (PT26-3 entry): rerun it at 2v2, 3v3 and 4v4 with the same seeds and put the
  new rows beside the PT26-3 ones, adding a column for how often each cash room (study, bedroom) is robbed
  (add the counter to bot_match if it is missing), on both maps; the house's rows should not change, and if
  they do, say why. The cellar-steps pacing is PT26-3's "known, not fixed" (the top step's waypoint counted
  as reached early, the pit's edge hiding the next one); PT26-3 tried two wider fixes that changed the
  house's matches, so a fix here must leave the house's bot matches as they are (the full verify's bot_match
  numbers). The raid way: `ZoneDef.raid_way` on the outside stairs zone, read by `sim/ai/bot_director.gd`
  about line 665; with that zone gone, check no bot code still names it. The camera:
  `node autobuild/run_tool.mjs camera_probe` as PT26-3 ran it (the real chase rig over the standing places),
  with the new stairs, the space under the back stairs and the basement stairs, and the jail; zero views
  inside a wall or under the ground there. Full verify on both maps: `node autobuild/verify.mjs` and
  `node autobuild/verify.mjs --map=suburban`. Host and guest: as PT26-4 ran it, on the new map. Pictures:
  one set, then one redo round at most, saved in `autobuild/slice/pt27/PT27-2/`; each stair (front, back,
  basement) from its foot and from its top, the basement doorway from the laundry, the jail looking towards
  the basement stairs and towards the cellar door, every room in House A (and the same rooms in House B
  where the two could differ), and the back yard with the cellar steps; look at the joins PT27-1 asks about.
  PLAYTEST.md: the handout's section on the suburban map (`godot/PLAYTEST.md`, from PT26-4) gets the new
  room names, the two stairs, the way into the basement, and that the study window is the only way up from
  outside.

## Playtest 28 (user, 2026-12-26): suburban map, final layout, do these next, in this order

Branch `suburban-map` only, in `C:\Users\Jampa\cashgrab-suburban`; never `claude/autobuild-v2` (DECISIONS
2026-12-25). Pictures: only PT28-3 takes them (one set plus one redo; the views are listed in
`autobuild/PROMPT.md`); PT28-1 and PT28-2 are proved by tests and numbers. Nothing is deleted from the
repository.

The user's feedback: the houses open towards each other through their kitchens, which looks odd. Players
start at the far end of the house, looking somewhere else. There is no real living room, and the two floors
are identical splits. The user likes the basement and the rest. All the Playtest 26 rules still apply: House
stays the default and unchanged, the map stays plain and grey, and nothing is tuned without reporting it.

- [x] **PT28-1 Change the rooms and entrances.** The houses stay turned as they are now: fronts to the
  streets, House B an exact half-turned copy, not a mirror. Same frame and units as PT27-1. Anything not
  listed stays as PT27 built it, including both inner stairs, the basement stairs, the floor holes and the
  jail room.
  - Rooms (x, z, width, depth):
  - Ground: Garage 1045,440,610,1090. Living room 1655,680,770,850. Kitchen 1655,1530,770,850. Laundry
    1045,1530,610,850.
  - Upstairs: Study (cash) 1045,680,770,850. Playroom 1815,680,610,850. Bedroom (cash)
    1655,1530,770,850. Kids' room 1045,1530,610,850. The study and the bedroom share a short wall with no
    door in it.
  - Doorways, 240 wide unless noted (x,z). This is the full list:
  - Ground: garage front 1350,440 (480 wide). Front door 1860,680. Garage/living 1655,1150.
    Garage/laundry 1500,1530. Living/kitchen 1930,1530 (400 wide). Laundry/kitchen 1655,1900. Kitchen back
    door 2280,2380.
  - The kitchen side door at 2425,1900 and the laundry back door go. The wall facing the other family
    has windows only, and none of them can be climbed through.
  - Upstairs: study/playroom 1815,1150. Study/kids 1200,1530. Playroom/bedroom 2270,1530. Bedroom/kids
    1655,1900. Study window 1350,680, still the only way upstairs from outside.
  - Basement: cellar door 2000,2380, as built.
  - Cellar steps: replace the old pit. New pit x 1304-2120, z 2395-2635. Flat at the bottom x
    1880-2120, y -360. Then 12 steps of 30 up and 48 along, climbing -x, reaching the ground at x 1304. The
    part over the flat bottom and the lowest steps, x 1740-2120, is covered at ground level by a slab 40
    thick, so nobody can drop in there and the kitchen back door opens onto solid ground. Move the edge of
    the cover if the headroom rule needs it, and keep it a clear step away from the back door.
  - Garage climb: bin and shed as built. Garage roof x 1018-1672, from z 422 to the study wall.
  - Furniture boxes, clear of all routes: car in the garage x 1260-1440, z 660-1080. Living room: sofa
    against the garage wall, low table, TV box against the closed stair box. Kitchen: small island, fridge
    and a counter on the outer wall. Laundry: washers against the kitchen wall. Playroom shelf, kids' bed,
    study desk and bedroom bed where they fit. Keep 200 clear in front of every door and stair.
  - No dead gaps, nooks or openings that lead nowhere in any room.
  - Give each room its own floor colour, so the living room, laundry, playroom and kids' room no
    longer all look like blue halls.
  - Proof: update the route tests as in PT27-1 (each cash room by both stairs, the jail both ways, the
    climb, no other way upstairs from outside, nobody in the jail can see into the garage or laundry). Also
    test that no doorway faces the fence. If a size cannot work with the game's rules, make the smallest
    change that does and list it in PROGRESS.md.
  Plan notes: the generator is `godot/tools/build_suburban.gd`
  (`node autobuild/build_levels.mjs suburban` rebuilds and bakes `content/levels/suburban.tres`); it already
  refuses to write the level on an overlap, a slit under 25 (`SLIVER`) or furniture inside the 200 clear
  (`STAND_CLEAR`), so keep those checks and add the new ones there. `house.tres` must come out
  byte-identical. Tests: `godot/tests/suburban_level_test.gd` and `suburban_match_test.gd`; replace the
  routes and doors that changed, do not just add. Read the room numbers as PT26-2 did (corner on the low-x
  and low-z wall lines, then width and depth): the garage and laundry are now x 1045-1655, the living room
  and kitchen x 1655-2425, the study x 1045-1815, the playroom x 1815-2425; the study and the bedroom share
  the wall z 1530 from x 1655 to 1815. "The wall facing the other family" is House A's x 2425 wall (House
  B's turned copy), on both floors; "no doorway faces the fence" read as: every outside doorway opens
  towards the street or the back yard, none towards the fence between the two families. Check these first,
  because they are tight (say what was found in PROGRESS.md):
  - the sofa against the garage wall (x 1670): between the front door's 200 clear (to z 895) and the
    garage/living door's (from z 1030) there are about 135, and between that door's (to z 1270) and the
    living/kitchen door's (from z 1330) about 60; a full sofa may not fit there, so find the place nearest
    to the user's words and list it;
  - the laundry is 580 inside (x 1060-1640): the washers against the kitchen wall must keep the 200
    clear of the garage/laundry door, the laundry/kitchen door, the back stairs' foot (x 1424) and the
    basement doorway; if only one washer fits, say so;
  - the TV box against the closed stair box (its face at x 2190) has about 60 between the
    living/kitchen door's 200 clear (to x 2130) and the box;
  - the cover over the cellar steps: under it the steps' tops are -270 to -330 near its edge (x 1740)
    and the slab's underside is at -40, so the headroom is about 230 at the edge; check the camera there;
    the kitchen back door (x 2160-2400) is 40 from the pit's end (x 2120);
  - the rest of the old pit (x 1880-2120, z 2635-3071, beyond the new pit) becomes lawn again;
  - the garage roof now spans x 1018-1672: check it still meets the study wall without a slit and that
    the climb still works.
  "No dead gaps, nooks or openings that lead nowhere": add a check in the generator that every opening
  has a room or the yard on both sides and that no standing area inside a room is narrower than a body plus
  a margin and leads nowhere (a nook); list any that the layout cannot avoid. Floor colours:
  `game/art/plain_box_builder.gd` colours by purpose; give every room its own flat floor colour (cash
  yellow, jail red, kitchen teal and garage grey stay; the living room, laundry, playroom and kids' room
  each a distinct plain colour), still plain and grey-map, House B the same as House A.

- [x] **PT28-2 Starting positions.** On the suburban map each family starts in a row on its own lawn between
  its house and the main gate, facing the other house: House A spawns at x 3000, z 1485, 1735, 1985, 2235;
  House B is the half-turned copy. In every raid and at every team size the bodies and the player's camera
  face the other house from the first frame, and the camera is not inside a wall or a body. Teams smaller
  than 4 stay centred on the gate. Check everything that reads the spawn row or assumes the street is in
  front of it: the raid 1 line-up at the gate, the later countdowns, the menu backdrop, the losers' kerb and
  the winners' back yard scene. Fix them for this map. House keeps its own starts and scenes exactly as they
  are.
  Plan notes: the suburban spawns are `SPAWNS` in `build_suburban.gd` (about line 59, in the
  generator's own house-local frame, placed by `_place_point` with House B turned); turn the user's world
  numbers into that frame and check them by reading the baked `spawn_<team>_<i>` markers back (House A at x
  3000; House B at x 4280, z 2235, 1985, 1735, 1485, the turn about x 3640, z 1860). "Centred on the gate":
  the row's centre is z 1860; 3 players stand at z 1610, 1860, 2110, 2 at 1735 and 1985, 1 at 1860 (check
  the gate's centre on the build is z 1860, and say if it is not). The facing: `game_main.gd` about line 921
  says the bodies face out of their houses through every countdown, and the chase camera is snapped once per
  countdown (about line 933); on this map both must face the other house (House A towards +x) from the first
  frame. The scenes: the raid 1 line-up is `game/match/family_lineup.gd` (its `STAGE_OUT`, `WIDE_BACK` and
  camera distances), the menu backdrop `game/match/menu_backdrop.gd` (`CAMERA_BACK`), the ending
  `game/match/end_flow.gd` (`END_YARD_BACK` for the winners' back yard, `END_KERB_SIDE`/`END_KERB_OUT` for
  the losers' kerb) with `end_set.gd`; each assumes the house's street and lawn. Make each read what it
  needs from the level (or a per-map value next to the house's), so the house's numbers are not touched: the
  house's spawns, line-up, backdrop and end scenes must come out exactly as today (the existing tests and
  verify, and the house's spawn markers unchanged in `house.tres`). Tests in `godot/tests/`: for team sizes
  1 to 4 and for raid 1 and a later raid, on the suburban map, each body's facing points at the other house
  (within a few degrees), the chase camera's first frame is not inside a blocker or a body, and the row is
  centred on z 1860; and the house's spawns and facings unchanged. No pictures in this task; PT28-3 shoots
  raid 1 and raid 2's first frames and both end scenes.

- [x] **PT28-3 Bots, camera and pictures.** Fix the bots for the new routes. The camera must stay out of
  walls and the ground everywhere a body can stand, including the covered part of the cellar steps. Repeat
  the match comparison at 2v2, 3v3 and 4v4 beside the PT27-2 numbers: raid time, rescue time, prisoners
  freed, stuck bots, one guard nearest to both jail entrances, and how often each cash room is robbed. Run
  the full verify on both maps and a host-and-guest check. Pictures are allowed for this task only, one set
  plus one redo: the lot from above, the first frame of raid 1 and raid 2, every room, the back yard with
  the cellar steps, and both end scenes. Look at them and fix anything that looks broken. Update
  PLAYTEST.md.
  Plan notes: the comparison is `node autobuild/map_compare.mjs` with the same seeds as PT26-3 and
  PT27-2, at 2v2, 3v3 and 4v4, the new rows beside PT27-2's table in PROGRESS.md (the robbed-per-cash-room
  counter exists since PT27-2); the house's rows must not change, and if they do, say why. Bot fixes must
  leave the house's bot matches as they are (the full verify's bot_match numbers); the new routes are the
  moved doors (no kitchen side door, no laundry back door, the kitchen back door) and the new cellar steps.
  Camera: `node autobuild/run_tool.mjs camera_probe` as PT26-3 and PT27-2 ran it, over every standing place,
  with the covered part of the cellar steps, the stair corners and the jail; zero views inside a wall or
  under the ground. Full verify: `node autobuild/verify.mjs` and `node autobuild/verify.mjs --map=suburban`.
  Host and guest: as PT26-4 and PT27-2 ran it, on the new map. Pictures: one set, then one redo round at
  most, saved in `autobuild/slice/pt28/PT28-3/`: the lot from above (both houses, the lawns, the gate), the
  first frame of raid 1 and of raid 2 (the player's own view, facing the other house), every room in House A
  (and House B where the two could differ), the back yard with the cellar steps and their cover, the
  winners' back yard scene and the losers' kerb. PLAYTEST.md: the handout's suburban section
  (`godot/PLAYTEST.md`) gets the new rooms and doors, the start on the lawn, and the covered cellar steps.

## Playtests 3 and 4 (user, 2026-11-18): do these first, in this order

Written after the user's third and fourth playtests. Order: PT4-1, PT3-1, PT3-2, PT3-3, PT4-2, PT4-3,
PT4-4, PT4-5, PT4-6, PT4-7, then the two open Playtest 2 tasks (PT2-7, PT2-8) further down, then
PT4-8 (last, below PT2-8). Planner and workers are Opus; no task is tagged with a worker model.
**Each task is checked as written: never tick a task the user would still see broken** (PT2-1 was
ticked and the user still sees the gap: PT4-1 is the redo). Frames: only PT4-1, PT4-6 and PT4-7
(and PT2-7, PT2-8) may capture them, one set at the end and at most one redo (`PROMPT.md`); every
other task here is checked by tests and numbers, with the full `verify.mjs` once at the end. PT3-3
changes the rule from P5-0 that the family display names come only from
`godot/content/family_names.cfg`: the file now holds only the defaults, and the names a match shows
are typed by the players (see PT3-3).

- [x] **PT4-1 Stair gap, for real.** *(Done 2026-11-18: PT2-1's fix never reached the baked `content/levels/house.tres` the game loads; re-baked. The open-flank slot beside each top tread is drawn closed (`ShellBuilder._top_cap`). Measured drawn gap 0 on all six flights; six frames from the landings in `autobuild/frames/pt4_1_*.png` show no gap. See PROGRESS.md.)* PT2-1 was ticked, but the user still sees a gap between the top
  tread and the upper floor, with the green lawn visible through it. Fix **every flight in both
  houses**, including the outside back stairs (list them first: the inside flights, the back stairs,
  anything else that reaches the upper floor). Find why PT2-1's fix did not reach what the user sees
  (the visible shell mesh, the floor slab, the stair mesh, the merged mesh, the string board or tread
  nosing may each end at a different place from the collision and nav it measured) and fix what is
  DRAWN as well as what is collided with. Collision and nav must still agree with the drawing, and the
  symmetry probe passes. **Done only when one frame per flight, taken from the top looking down at
  the top tread (a camera that stands on the landing), shows no gap and no light through it.** Open
  each frame with the Read tool and say in `PROGRESS.md` what it actually shows; if any shows a gap,
  fix it and redo once. **Frames allowed: one set (every flight in both houses), at most one redo.**

- [x] **PT3-1 Music only outside matches, and a quirky track.** *(Done 2026-11-18: `GameAudio.music_wanted` (menu, lobby, results) read each frame from what is open, 1 s fades, paused under a match; menu track "Trouble in the Garden" (HaelDB, CC0) in `content/music/menu.ogg`, two more CC0 candidates and the old jazz in `content/music/candidates/` (not exported). Unheard: REVIEW. See PROGRESS.md.)* Background music plays in the main
  menu, the lobby and the results panel only. It fades out (about 1 s) when a match starts and fades
  back in when the results panel appears (after PT2-7's end sequence and jingle, once that exists; the
  win or lose jingle stays and plays over the fade). Nothing plays under the match itself (the
  Music slider from PT2-3 still controls the volume). Replace the current jazz loop (Alex McCulloch,
  OpenGameArt; the user says it sounds like phone hold music and irritates them). Pick quirky,
  sneaky, cartoon-heist music (pizzicato, light percussion, playful), free to use commercially:
  **CC0 first; CC-BY only if credited in `CREDITS.md`**; no other licence, no meme clips. Download
  three candidates into `godot/content/music/candidates/` (each short or trimmed; if one is big,
  keep it out of git with a `.gitignore` line, and the export must not include the `candidates`
  folder), listen is not possible, so choose by title, description, tempo, loop length and how the
  source describes it, and say in `PROGRESS.md` which you picked and why. Use the best as
  `godot/content/music/menu.ogg` (loops cleanly, not annoyingly short or fast). Write in
  `HOW_TO_PLAY.md` how to swap one in by renaming (which file, which format, rebuild the exe). Log
  all three candidates in `ASSETS.md` (the unused ones marked "candidate, not shipped") and the one
  used in `CREDITS.md`, each with author, licence, URL and the licence proof. Remove the old jazz
  file and its credits row only if nothing else uses them (the user said never delete: move it
  to `godot/content/music/candidates/` instead). Test: table-driven check of when music is wanted
  (menu, lobby, results yes; match no) so the rule cannot drift. No frames.
- [x] **PT3-2 Cash sounds are paper.** *(Done 2026-11-18: Kenney RPG Audio (CC0) page flutters for grab, book thuds for banked cash, `drop` (leather bag) and `bundle_land` (book thud) events from the confirmed world; old coin/cloth files in `art/audio/sfx/retired/`. Unheard: REVIEW. See PROGRESS.md.)* Grabbing and dropping a bundle currently sounds like a gun
  being loaded. Replace the **grab** with a paper rustle or a quick banknote flutter, and the
  **drop and the landing** with a soft paper-bundle thud. CC0 only (Kenney, OpenGameArt CC0,
  freesound CC0 downloadable without an account, or similar); logged in `ASSETS.md` and `CREDITS.md`
  with proof of the licence. **Nothing metallic or click-like**: reject any candidate whose title or
  description says click, latch, snap, cock, reload or metal; prefer "paper", "page turn", "flutter",
  "cloth", "thud", "bag drop". Short (under about 0.6 s), trimmed, normalised to match the other
  effects; they play on the Effects bus (PT2-3). Keep the event names and the one file per event the
  audio table already uses, so swapping is a file change. Say in `HOW_TO_PLAY.md` which files they
  are. Move the replaced files to a `retired` folder next to them rather than deleting. No frames.
- [x] **PT3-3 Players name their families.** *(Done 2026-11-18: `FamilyNames` typed store + `clean` (one rule, in `LobbyState.clean_name`), shown as "<Name> Family", defaults "Green Family" / "Orange Family" in the cfg; lobby name boxes for host and (new) guest lobby panel, solo boxes on the menu; `MatchChannel.TAG_LOBBY` (host is the truth). Old names gone from tracked files. Not tried by two people. See PROGRESS.md.)* Remove the two old fixed family names everywhere (code,
  scenes, tests, docs, `family_names.cfg`, `HOW_TO_PLAY.md`, `PLAYTEST.md`, credits): nothing may
  contain them as text any more. Instead:
  1. **Lobby.** Each family has a name box. Any player seated on that family can type its surname;
     the host sees both boxes and can clear either with a Clear button. Rules, enforced where the
     text is entered AND where it is received: at most 16 characters, only letters, spaces, hyphens
     and apostrophes (strip anything else, trim ends, collapse runs of spaces). One small shared
     function does the cleaning (`FamilyNames.clean`, table-driven test: empty, 16 vs 17 characters,
     digits, symbols, emoji, accents, only spaces, hyphen and apostrophe kept).
  2. **Network.** The names travel in the lobby / session state to all players, as part of the
     existing lobby message (not the sim snapshot, not the match input stream); a joining or
     reconnecting player receives the current names; a change by a team-mate or the host reaches
     everyone within a second. A late or malformed message is cleaned and ignored if invalid; the
     host's copy is the truth (last typed wins). Keep the net smoke test green and add a table case
     for the new message.
  3. **Shown everywhere**: the cash bar, results, status line, the match-end titles from PT2-7
     (PT2-7 must use these names), round messages, minimap and team-tell labels, the debug HUD.
  4. **Solo games.** A name box for each family on the solo setup screen (above Play solo, next to
     the team-size picker).
  5. **Defaults when a name is empty**: "Green Family" and "Orange Family" (after the family
     colours; the first family is the green one, the second the rust orange one). The defaults live
     in `godot/content/family_names.cfg`, which keeps its two lines (`team_a_name=`, `team_b_name=`)
     and now holds ONLY these two defaults; the loader's own fallback if the file is missing is the
     same two words. Internal ids stay `team_a` / `team_b`.
  6. Update `HOW_TO_PLAY.md` (the "Changing the family names" section now explains the lobby boxes
     and the defaults file) and `PLAYTEST.md`. Delete the "custom family names" item from the
     backlog if it exists (none is listed at the moment: say so in `PROGRESS.md`). Log the changed
     rule against P5-0 in `DECISIONS.md`.
  *Verify:* the table-driven tests above, a search showing neither old name appears anywhere in the
  repo's tracked files, then the full `verify.mjs`. No frames.
- [x] **PT4-2 Family spawn.** *(Done 2026-11-18: one row per family on its own front lawn, house-local x 300..1050 at z -150, re-baked; 3 s countdown in every mode (REVIEW); `FamilyLineup` camera 600 out from the row during COUNTDOWN, bodies drawn facing it, family name above and role / "You" / "Bot" / player under each body. Spawn table in `greybox_level_test`. Not looked at (no frames, per the diet). See PROGRESS.md.)* At round start each family spawns **together in a lineup in front of
  its own house** (or in its ground-floor hall if that plays better: pick one, say why in
  `DECISIONS.md`), facing the camera for about 3 s while its member names show, then play starts.
  Deterministic in the sim and mirrored for both houses (the symmetry probe still passes). If the
  round start already has a frozen countdown, reuse it; no new rule beyond "everyone holds still and
  faces the lineup camera until play starts". The names shown are each member's role (Dad, Mom, Son,
  Daughter, with elder / younger where that applies) and who plays it: the player's name or "Bot"
  (PT3-3's family names above the lineup). The 3 s lineup is a presentation phase on top of the
  sim's own start, so snapshot and network changes are only what the spawn positions need. Table-
  driven test: spawn positions per team size (2v2, 3v3, 4v4), mirrored, no overlap with walls or
  each other, same result on every run. No frames.
- [x] **PT4-3 Choose your family member.** *(Done 2026-11-18: a member is a lobby seat slot; `Lobby.choose` / `resolve_random` (host's own RNG at Start) / `begin`; `LobbyState` version 2 carries seats, requests and a refusal notice; a moved player gets a fresh TAG_SEAT; "Play as" on the main menu (solo) and in the lobby under the own family's name box; lineup labels read player names on guests. `lobby_test` 57 -> 99. Headless host + two guests checked; not tried by two people. See PROGRESS.md.)* The solo setup screen lets the player pick Dad, Mom, Son,
  Daughter or "Random" (default Random); today the user always gets the dad. Online, each player
  picks in the lobby, next to their family's name box (PT3-3); no duplicates within a family; the
  host's copy of the choices is the truth (a second player picking a taken member is refused and sees
  why); bots take what is left; Random by default and Random never takes a member another player has
  picked. Offer only the members that exist at the chosen team size. The choice travels in the lobby
  message (as PT3-3's names do), not in the match input stream, and a rejoining player keeps their
  member (as the playtest guide already promises). Table-driven test: duplicates, Random, every
  team size, rejoin. No frames.
- [x] **PT4-4 HUD fixes.** *(Done 2026-11-18: the bar's code was right; at 0 v 6 it is all terracotta and "0 / 6" is banked-of-target, which read as broken. Colours only via `MatchHud.bar_layout` (theme), names in family colours, banked counts + "FIRST TO N"; minimap = `MinimapOutline` (lot, yards, houses, fence with gates), drawn only in a match; F1 hint only in debug builds. No frames. See PROGRESS.md.)* From the user's screenshots: (1) the cash bar shows the same terracotta
  on both sides and stays centred at 0 against 6. It must be the **first family's colour from the
  left** and the **second family's colour from the right**, and the split must follow each family's
  share of banked cash (0 against 0 is centred; 0 against 6 is all one side). Check with a
  table-driven test of the split and of the two colours (read from the theme, not typed in). (2) The
  minimap is an empty dark box with grey squares, and it also shows on the main menu behind the
  panel. Make it a readable top-down outline of both lots and both houses (walls, the fence line,
  the gate), drawn from the level data, shown **only in a match** (never on the menu, lobby or
  results). (3) Hide the "[F1] debug HUD" label unless the game is a debug/dev build
  (`OS.is_debug_build()`); the exe is a release build, so friends do not see it. No frames: check by
  tests and by what the code draws.
- [x] **PT4-5 Minimap pointers per member.** *(Done 2026-11-18: `TeamTellOverlay.pointer` (square / diamond / triangle / circle, notch or apex the drawn facing, own 6.5 px with a cream outline), both families drawn (`MAP_SHOWS_ENEMIES`, REVIEW); member from `member_for` with kid swap, heading from the drawn yaw; `match_status_test` 15 -> 63. No frames. See PROGRESS.md.)* Each figure on the minimap is a shape in its family
  colour: **dad square, mom diamond, son triangle, daughter circle** (elder and younger boys / girls
  keep the son and daughter shapes), each pointing the way it faces (a short pointer or notch;
  triangle points itself). The player's own one is outlined and slightly bigger. Bots and players
  alike. Presentation only. Table-driven test of the shape and size per member and that facing is
  read from the figure's heading. No frames.
- [x] **PT4-6 Hands and arms.** *(Done 2026-11-18: shorter forearms (along their length) and smaller hands per member through theme `bone_scales`; fingertips now end at mid-thigh, hands 0.105–0.114 of height; the carried bundle stays above the head for adults and elder kids. Lineup and dad-carry frames in `autobuild/frames/pt4_6/`. Measured with `tools/arm_probe.gd`. See PROGRESS.md.)* The dad's palms look too big and his arms too long; check all six
  members (both families' figures, elder and younger variants where they exist). Scale hands and
  forearms so they look normal next to the bodies, keeping the carry and throw poses working (the
  IK arm poses from P2-2 must still reach and hold a bundle overhead; check by the numbers the
  anim tests already give). Presentation only; no collision or sim change. **Frames allowed: one
  lineup of all members (plus one close shot of dad carrying) at the end, at most one redo.**
- [x] **PT4-7 Menu and HUD polish.** *(Done 2026-11-18: REDO first, carry hands tipped back at the wrist, fingertips 0.6–1.7 cm over the bundle bottom (were 3.0–6.4). Team tell in Settings; Host + "Advanced" (address and note behind it); menu backdrop with no wash and haze only in the last 2000 before the far plane; one soft shadow / press finish in `UiTheme`; results card one title line + aligned rows per family. Frames in `autobuild/frames/pt4_7/`. See PROGRESS.md.)* Move the team-tell checkboxes from the main menu to Settings.
  Hide the host address behind a small "Advanced" toggle (Host just works; the address and the
  Tailscale note appear only when Advanced is open). Clear the fog / wash from the menu backdrop so
  the houses look crisp. Give buttons and cards one consistent finish (shadow, hover, press) through
  the shared `UiTheme`, not per screen. Tidy the results card. Keep the deadpan tone and the
  P5-0 / PT3-3 name rules. **Frames allowed: one set of every screen (menu, settings, pause, lobby,
  HUD, results) at the end, at most one redo.**

## Playtest 2 (user, 2026-11-17): do these eight first, in this order

Written after the user's second playtest of the exe. They come before everything else, so the loop
takes them first. Planner and workers are Opus (Fable needs paid usage credits): no task here is
tagged with a worker model. Milestone is still a friends playtest: a working, simple version beats a
polished one, except where the task is about looks (PT2-5, PT2-6, PT2-8). Frames: only PT2-5, PT2-6,
PT2-7 and PT2-8 may capture frames (one set at the end, at most one redo; see `PROMPT.md`). Every
other task here is verified by tests and numbers. The family display names come only from
`godot/content/family_names.cfg` (never write them as fixed text).

- [x] **PT2-1 Stair gap.** *(Done 2026-11-17: the stairwell hole was grown 20 past the top tread; now it ends at the tread. Back stair measured, no gap. See PROGRESS.md.)* In both houses the upper floor stops short of the top stair tread (user's
  screenshot: a visible gap between the last step and the upstairs floor). The staircase position is
  right; extend the upper floor / landing (shell, collision and nav) so it meets the top tread. Check
  every flight, including the new outside back stairs. The symmetry probe passes; the full
  `verify.mjs` is the gate. No frames.
- [x] **PT2-2 Remove the panic run; add a "spotted" startle.** *(Done 2026-11-17: panic run gone from sim, wire, snapshot (format 5), clips and tests; spotted jolt + pitched sting in `GreyBoxMain._spot_carriers`, 6 m, 8 s cooldown (REVIEW). Unseen. See PROGRESS.md.)* Delete the arms-up panic run: the sim
  state (`is_panicking`, the forward-held tracking if nothing else uses it), the animation, the bot
  code that deals with it, and the tests that pinned it. Replace it with a "spotted" moment: the first
  time a defender comes within the old panic distance of a player who is carrying that defender's
  family's cash, the carrier plays a one-shot stiff startle jolt (about 0.5 s; presentation only, no
  speed change, never in the sim's decisions) and an alarm sting plays for both players. Add a
  cooldown so it does not repeat constantly (log the value in `DECISIONS.md` as REVIEW). Keep the 1.08x
  home-side defender speed boost. Update D9 (the panic run row becomes the spotted startle; keep the
  home-side speed row). If the removal changes the snapshot, bump the format and keep the net smoke
  test green. No frames. (The alarm sting needs a sound: use a placeholder from the PT2-4 pool or a
  short generated tone, and log it in `ASSETS.md`.)
- [x] **PT2-3 Audio settings.** *(Done 2026-11-17: `Footsteps` bus + slider (default 0.4, 0 = off), Music / Effects / Footsteps saved under `[audio]`, per-event bus in `GameAudio.EVENTS`; `player_settings_test` 35 checks. See PROGRESS.md.)* Separate **Music**, **Effects** and **Footsteps** volume sliders in
  Settings, saved with the other settings. Footsteps default to 40 percent and can be turned off
  (slider at 0). Route each kind of sound to its own audio bus so the sliders work for every sound
  that exists now and for the ones PT2-4 adds. Table-driven test for the saved values. No frames.
- [x] **PT2-4 Music and stings.** *(Done 2026-11-17: CC0 jazz loop (Alex McCulloch, OpenGameArt), Kenney pizzicato win/lose jingles at MATCH_END for the local family, a CC0 boing in `content/sfx/jailed.ogg` at the seize; HOW_TO_PLAY, ASSETS, CREDITS. Nothing heard (headless). See PROGRESS.md.)* One CC0 background music loop (Kenney, OpenGameArt CC0 or similar;
  calm, slightly silly, not looping annoyingly fast), a short win jingle, a short lose jingle and a
  jail sound. The jail sound is a CC0 cartoon "boink" for now, loaded from the one file
  `godot/content/sfx/jailed.ogg` so the user can replace it with their own recording later; say in
  `HOW_TO_PLAY.md` how to swap it (which file, which format, rebuild the exe). Do not use any meme
  clip. Log every file in `ASSETS.md` and `CREDITS.md` (name, author, licence, URL), with the CC0
  proof next to it as for the other assets. The export must include the sfx folder. No frames.
- [x] **PT2-5 Bring back the realistic house.** *(Done 2026-11-18: nothing had been lost; what looked flat was never textured. Carpets, rugs, upholstery, ceiling, jail concrete and path now textured; furniture wood and worktops world-triplanar; walls shade darker toward the floor. Frames in `autobuild/frames/pt2_5/`. See PROGRESS.md.)* The user says the house looked more realistic and
  polished before; now it looks as flat and cartoony as the figures. The intended contrast is a
  realistic house with silly figures (D2). Compare an older commit's frames (around P3-2 / P3-3) with
  today's (a git worktree at the old commit is fine; do not touch the working tree). Find what
  flattened it (texture loss in the P3-6 mesh merge, lighting and shadow changes in P3-5, material or
  quality-preset changes, the P7-2 presets) and restore textures, materials and lighting on the
  **High** preset while staying inside the P1-1 budgets (the draws, triangles and GPU numbers the
  full verify gates). Log what you found in `DECISIONS.md`. **Frames allowed: one before/after set at
  the end, at most one redo.**
- [x] **PT2-6 UI art pass.** *(Done 2026-11-18: `UiTheme` (Anton + Inter, cream cards, charcoal buttons, mustard hover); menu with a tilted sign title over a camera circling the two houses; restyled settings, pause, lobby, results, HUD (framed tug-of-war bar, names, counts, banknotes, clock plate, icons); "<NAME> WIN". Frames in `autobuild/frames/pt2_6/`. See PROGRESS.md.)* The main menu, settings, pause, lobby, HUD and results screens look
  bland, like a web page or an .io game. Make them look like a polished commercial game: one shared
  Godot Theme; a real display font plus a readable body font (OFL or CC0, logged in `ASSETS.md` and
  `CREDITS.md`); styled panels and buttons with hover and press states and small animations; a title
  logo on the main menu over a live or rendered view of the two houses; icons in the HUD; a proper
  tug-of-war cash bar with the family colours, names and counts; a clear round timer. Keep the
  deadpan tone, no confetti. Fix "<OLD DEFAULT NAME> WINS": the result line is plural, so "WIN" (the family
  display names come from `family_names.cfg`; build the line so it never says "WINS" after a family
  name). Keeps the P5-0 rules (names only from the `.cfg`). **Frames allowed: one set of every screen
  at the end, at most one redo.**
- [x] **PT2-7 Match end sequence.** *(Done 2026-11-18: `EndSequence`, 5 s, skippable after 0.5 s: winners in a row on their lawn holding drawn bundles in `carry_idle`, losers in `idle` behind, a 150 deg camera arc, "THE <NAME> GOT RICH." / "THE <NAME> GOT ROBBED." from `content/end_titles.cfg`, jingle at its start, silent music, results after. Frames in `autobuild/frames/pt2_7/`. See PROGRESS.md.)* An end-of-match sequence of about 4 to 6 s before the results
  panel: the camera circles the winning family doing a stiff deadpan victory pose holding cash, the
  losers stand blank; a big original title such as "THE <WINNERS> GOT RICH." in the winners' view and
  "THE <LOSERS> GOT ROBBED." in the losers' view (the exact lines live in ONE content file, with the
  family name filled in at run time: **the names the players typed in the lobby (PT3-3)**, or the
  defaults from `family_names.cfg` when a box was left empty; build the line so a name ending in "s"
  or not still reads right); the win or lose jingle from PT2-4. Skippable with any key. Presentation
  only: the sim and the network messages do not change (PT3-3's names are already on every
  machine). The results panel follows the sequence, and PT3-1's music comes back in then.
  **Frames allowed: one set at the end, at most one redo.**
- [x] **PT2-8 Funnier hair.** *(Done 2026-11-18: mohawks 16 / 13 cm on a wider ridge, mom's beehive a 34 cm tower leaning 12°, both girls' pigtails uneven (two offset blobs each, different length, tilt and size per side); five bodies re-rigged, dad byte-identical. Lineup in `autobuild/frames/pt2_8/`. See PROGRESS.md.)* The son's mohawk is clearly bigger. The daughter gets two shabby, uneven
  pigtails. Mom gets a tall stiff beehive or a curly perm (the planner picks the funnier one and says
  which in the brief). Dad is unchanged. Same in both families, elder and younger variants following
  the same idea (P2-6 rules: plain painted solid shapes in the figure material, colours in the
  theme). **Frames allowed: one lineup at the end, at most one redo.**
- [x] **PT4-8 Bots catch thieves (last).** *(Done 2026-11-19: a thief with the bot's family's cash outranks a rescue (`thief_bonus`), an intruder within `alert_radius` is dealt with even while carrying (a carrier may seize, so no drop), pursuit aims at a lead point and runs straight inside `close_in_radius`, re-aimed every 0.3 s; all in `BotProfileDef` (REVIEW). Staged `bot_match --chase`: A 4 → 8 of 8, B 4 → 8, C 0 → 8, R 7. The 3v3 tick cost it added (one 20-26 ms route search on most ticks) is fixed by one route search per tick for the crew and chase routes retargeted instead of re-searched (`chase_retarget_radius`): perf_probe 11 → 2 of 600 over, verify 3v3 2 of 600. `bot_director_test` 46 → 54. See PROGRESS.md.)* The user easily catches bots running off with cash, but
  bot defenders cannot catch the user, and bots carrying cash home ignore an opponent who runs into
  them on their own side. Fix: defenders prioritise (1) any opponent carrying their family's cash and
  (2) any opponent close by on their side, **including while the bot itself is carrying** (it drops
  the cash to seize if that is better), with a pursuit that **cuts the thief off** (aims at where the
  thief will be, toward the thief's way home or the nearest gate) rather than trailing behind. Goal:
  a bot defender catches a fleeing human about as often as the human catches a bot. Check with two or
  three short **staged chase scenarios** (a bot defender against a human-like runner with cash; a
  carrying bot meeting an intruder on its own side) in `bot_match` or one table-driven test, with the
  catch counts written in `PROGRESS.md`, plus the full `verify.mjs`. **No sweeps, no seed sweeps, no
  balance tuning beyond this**: this is the only bot task the user wants now (the exception to
  "Finish the game, not the bots" in `PROMPT.md`); the rest of "Backlog: bots" stays deferred. Keep
  the sim deterministic and the bot tick inside its time budget. No frames.

## Playtest 5 (user, 2026-11-19): after PT4-8, in this order

Planner and workers are Opus; no task here is tagged. Written after the user's next playtest. PT5-2 may
capture frames (one set at the end, at most one redo; `PROMPT.md`); PT5-1 is checked by tests and numbers.

- [x] **PT5-1 Player names.** *(Done 2026-11-19: `LobbyState.clean_player` (16, letters/digits/space/hyphen/apostrophe), "Your name" on the main menu saved under `[player]`, sent in the lobby request (LobbyState v3), host renames and numbers duplicates (`Lobby.rename`), "<Role> - <name> (you)" / "- Bot" in lineup, lobby, results, end sequence, debug HUD. Full verify: all green except the 3v3 tick budget, which is PT4-8's bot cost (PT5-1 touches no sim); see PROGRESS.md.)* Each player types their own name once (one "Your name" box on the main
  menu, saved with the settings; at most 16 characters, letters, digits, spaces, hyphens and
  apostrophes, cleaned by one shared function with a table-driven test like `FamilyNames.clean` in
  PT3-3; an empty name falls back to "Player"). It is used for Play solo, Host and Join. Online the
  name travels in the lobby message with the member pick (PT4-3) and the family names (PT3-3), not in
  the sim; the host's copy is the truth and a rejoining player keeps their name. Two players with the
  same name get " 2" added by the host. Show the typed names everywhere a player is named: **the round
  start lineup (PT4-2) shows each body as "<ROLE> - <name>" (for example the dad is player 1, the mom
  player 2, in seat order), with the local player's own name too (today the lineup says "You" for them
  and "Player" for other humans; a bot says "Bot")**, the lobby seats, the results card, the end
  sequence (PT2-7) and the debug HUD. The local player's own entry is marked (for example "(you)").
  Bots keep "Bot". Table-driven test: cleaning, duplicates, the lineup text for solo (you + bots),
  3v3 online (guests with names) and a rejoin. No frames.
- [x] **PT5-2 Minimap that is easy to read.** *(Done 2026-11-19: map card in every match (D3 (b) now "teammates only"), north-up, own floor only with "Ground" / "Upstairs", family-coloured footprints, names on the lots, vault / jail icons, loose cash, other-floor bodies faded, ring round your own pointer, Tab big map (rebindable). Frames in `autobuild/frames/pt5_2/`, one redo used. Full verify green except the 3v3 tick budget (PT4-8's cost). See PROGRESS.md.)* The user finds the current minimap confusing. Before
  changing anything, look at it as it is (the code in `game/greybox/`: `minimap_outline.gd` and the
  drawing in `greybox_main.gd`) and say in `PROGRESS.md` in one or two lines what makes it confusing
  (two floors drawn on top of each other? no labels? too small? figures too similar to the walls?).
  Then redesign it as a clean, north-up top-down map in the `UiTheme` look (cream card, family colours):
  both lots with the fence line and the gate, the houses as simple filled footprints tinted by family,
  the family names (PT3-3) on their lots, a clear icon for each vault and each jail, loose cash as small
  green marks, and **only the floor the player is on** (with a small "Ground" / "Upstairs" label that
  switches when they climb, so floors never overlap). The figure shapes from PT4-5 stay (own one
  outlined and bigger, pointing the way it faces). Big enough to read at 1080p (about a fifth of the
  screen height), not in the way of the cash bar, shown only in a match, optional bigger map while a key
  is held (`Tab`, rebindable, in HOW_TO_PLAY.md). Presentation only: the sim does not change. Table-driven
  test for the floor choice and the icon placement. **Frames allowed: one set at the end (ground floor,
  upstairs, carrying cash, near the gate), at most one redo.**

## Where the project actually stands (measured at the start of the autobuild)

Measured on branch `claude/godot-port` at merge commit `5ac27d6` (the user's 29 local commits from
Aug 16–Oct 10 are in; an earlier version of this plan was written against the stale Aug-15 state).

- Rules/simulation/netcode: **healthy.** 16 suites, 16 pinned in `test_baseline.json`, all green; bot
  match deterministic, ends with a winner, **42 s** of stalls (was 474 s on the stale branch).
- Verbs built in the sim: **crouch, jump, throw** (vault was built and removed on purpose — jump
  does the job). Controls: move WASD, jump SPACE, crouch SHIFT, seize/free E, grab-drop LMB/X, throw RMB,
  F10 leave to menu. Only crouch is *drawn*; jump and throw have no presentation. **Slide and
  drop-from-height are not built, and are not in v1 (DECISIONS.md D9).**
- Multiplayer sits behind a **main menu** (`game/greybox/main_menu.gd`) — never played by two people over a real network.
- Art: a Blender pipeline exists (`godot/art/`): `cash.glb`, `character_a.glb`, `character_b.glb`,
  procedurally built, blocky/voxel look. The house is still the grey blockout. Black void around the
  level, debug HUD baked into every frame, no lighting/sky to speak of.
- Known engine issue (documented in `PROJECT_MEMORY.md` §6): bot decisions + routing exceed the 33 ms
  tick (p99 ≈ 57–73 ms, 43–47 of 600 ticks over budget) → hitching. Fix is scheduling, not a faster search.
- Art rules already in force (`godot/art/README.md`): **1 unit = 1 cm** (models authored at that scale,
  Y-up, export scale 1 — a metre-scale asset imports 100× too small); art is optional via
  `ResourceLoader.exists` + primitive fallback; art never feeds collision or the sim.

## Phase 0 — Make the engine playable (before any art)

- [x] **P0-1 Baseline.** `node autobuild/verify.mjs` is green on this machine (set `GODOT_BIN`).
  Record Godot path and machine notes in PROGRESS.md. *Verify:* output ends `VERIFY: healthy`.
- [x] **P0-2 Tick budget (hitching).** *(Done for the shipped 1v1; 3v3 still 38–46 of 600 over — see PROGRESS.md.)* Bot decision + routing exceed the 33 ms tick (see "Known engine
  issue" above and `PROJECT_MEMORY.md` §6 3c). Spread a bot decision across several ticks in
  `BotDirector` (scheduling change, not an algorithm change; do not retry route variety). Use the
  existing timing instrument (find it in `godot/tools/`; build the measuring step first if it does not
  report p99 and over-budget tick counts). Target: p99 < 33 ms, over-budget ticks < 5 in 600, bot_match
  still deterministic with a winner. *Verify:* before/after numbers in PROGRESS.md; budget ratcheted.
- [x] **P0-2b Tick budget in 3v3 and 4v4.** *(Done: 3v3 0–1 of 600 over, gated in verify.mjs; 4v4 0 in 8 of 10 runs, 2 and 5 in the others, printed but not gated. See PROGRESS.md.)* The game ships 2v2 to 4v4. Make perf_probe --team-size=3 and --team-size=4 stay under 5 of 600 ticks over 33 ms, using the ideas listed under 'Left' in the P0-2 PROGRESS entry (walk only the cells a segment crosses, nearest-first look-ahead, fewer checks per tick). bot_match must stay deterministic, with stalls no higher than 42 s. Add the 3v3 check to verify.mjs once it holds.
- [x] **P0-2c Tuning per team size.** *(Done: `content/modes/house_NvN.tres`; 24 of 24 sweep matches at 2v2–4v4 decided; verify gates 3v3 + 1v1. Strong team_a side bias found — see PROGRESS.md.)* Make round length, jail time, cash per team and any other per-match numbers scale with team size (data in content/, not code), so a bot match at 2v2, 3v3 and 4v4 each ends with a winner inside the round timer. Measure first: run bot_match at each size, record rounds, captures, rescues, deposits and time to win. Keep the 1v1 numbers unchanged. When all sizes produce a winner, change verify.mjs to run the bot match at 3v3 as the main gate (deterministic, a winner, stalls budget re-measured for 3v3) and keep 1v1 as a second quick check. Log the chosen numbers in DECISIONS.md as REVIEW: they are tuned against bots, and a human playtest may change them.
- [x] **P0-3 Bot stalls and a finishing match.** Already true at the start of the autobuild (stalls 42 s,
  winner `team_a`). `metrics_budget.json` pins it: stalls ≤ 42, a winner is required. Do not regress.
- [x] **P0-4 Clean frames.** Add a capture option that hides the debug HUD (e.g. `--capture-clean`),
  and make the debug HUD hidden by default behind an F-key. Update `verify.mjs --frames` to use it.
  *Verify:* a frame with no text.
- [x] **P0-5 Visible world.** Replace the black void: sky/background, ground plane beyond the lots,
  basic environment lighting and exposure. *Verify:* frames from `views.json` show horizon, no black voids.
- [x] **P0-5b Team A bias.** *(Done: team_a 13, team_b 9, 2 undecided over 24 (was 20–4). Cause: ties broken in world scan order in five places; see PROGRESS.md and PROJECT_MEMORY §6c-ii.)* In bot matches at 2v2-4v4 team_a won 20 of 24 (see PROGRESS P0-2c). Measure first: swap which team is seated first and which house each team gets, compare raiding % and wins over 8 seeds per size, find the cause (seating, spawn order, bot director, layout) and fix it. Target: no side wins more than 15 of 24. Log the cause in PROJECT_MEMORY.md.
- [x] **P0-5c Four spawn points per team.** *(Done: fourth marker off the front face, 500 along from the third; 4v4 bot match deterministic with a winner.)* 4v4 seats 4 per team but the level has 3 spawn markers, so two bodies start on one point. Add a fourth marker per house in build_house.gd and re-bake. Validator, tests and bot match must stay green.
- [x] **P0-5d Default to a team game.** *(Done: 3v3 default, Team size on the menu for solo/host, `--team-size=N`; a guest rejoins at the host's size. Two-process 4v4 host + default guest checked.)* The game still seats 1v1 by default (DEFAULT_TEAM_SIZE). Make the local and hosted default 3v3 with bots filling empty seats, with team size selectable in the lobby/menu. 1v1 remains available for testing.
- [x] **P0-6 Camera everywhere.** *(Done: `--capture-chase` shoots through the real rig; 16 `cam_*` views, all readable; the own body fades when the arm is pushed in. No basement exists — the jail is the ground-floor SW room. See PROGRESS.md.)* Third-person camera must give a usable view in every space:
  basement/jail, upstairs, stairwells, vault, garden, doorways. Walls between camera and player
  must not blind the player (fade or cut away). Add one `views.json` entry per space.
  *Verify:* ≥12 frames, each judged readable; camera_controls_test still green.
- [x] **P0-7 "Patchy graphics" sweep.** *(Done: 16 `room_*` + 6 exterior views; fill light for unlit faces, floor tint resolved by zone priority with straight edges. See PROGRESS.md.)* Capture every room, both houses, both floors. Log every
  defect (z-fighting, floor tint over stairwell, gaps, flipped normals, wrong colour, clipping),
  fix them, re-capture. *Verify:* before/after frame names in PROGRESS.md; validator still green.
- [x] **P0-8 Playable local session.** *(Done: `--pilot` plays a whole 3v3 solo session and the host/join path through injected input; always-on status line + round/match headline, Enter rematch, carried cash drawn overhead. See PROGRESS.md.)* One human + bots: start from the main scene, move, grab,
  drop, seize, free, score, win a round and a match, return to start. Fix whatever breaks.
  Use the capture tool's injected-input options and `bot_match --lone` to exercise it. Include the
  main menu → host/join → lobby → match → F10 back-to-menu path, and test jump, crouch and throw by eye.
  *Verify:* written walkthrough in PROGRESS.md with frames at each step.
- [x] **P0-9 Network smoke.** *(Done: `autobuild/net_smoke.mjs` runs a headless host + guest of the real game over ENet and compares every tick's world hash; 5 of 5 runs clean incl. two whole matches to MATCH_END; gated in full verify with net_loopback/net_lobby. Snapshot format 2 fixed a mid-throw divergence. See PROGRESS.md.)* `tools/net_loopback.gd` and `tools/net_lobby.gd` pass; two local
  Godot processes (host + join on localhost) complete a lobby and a short match. Add the
  headless variant to `verify.mjs` if it is stable. *Verify:* log excerpt in PROGRESS.md.
- [x] **P0-10 Housekeeping.** *(Done: root CLAUDE.md points at `godot/` and the autobuild files; Three.js rules scoped to legacy `client/`/`server/`.)* Root `CLAUDE.md` still says the Three.js branch is the source of
  truth: point it at the Godot project, mark `client/` and `server/` legacy. Do not delete them.
- [x] **P0-11 Faster movement.** *(Done: `move_speed` 440 → 540 (+23 %); crouch 297 and carry 459 follow through their scales. Sweep at 2v2–4v4: 47 of 48 matches decided with the round and jail times unchanged; a shorter jail was tried and was worse at 2v2, so the mode files stay. See PROGRESS.md.)* The user found movement too slow and boring. Raise walking and jogging speed by about 20-25 % and crouch speed by the same ratio; carriers keep their 0.85 factor. Speeds stay in content data. Re-check that jumps, ledges, crouch gaps and seize/free reach still work (validator, tests, bot match). Re-run the per-team-size tuning sweep from P0-2c, since faster movement ends rounds sooner, and adjust round and jail times so every size still ends with a winner. Log the new numbers in DECISIONS.md as REVIEW. Note for P4-1: the panic run boost is added on top of the new speed.

## Phase 1 — Art foundation (style, shader, asset pipeline)

- [x] **P1-1 Render stats tool.** *(Done: `RenderStats` via `--capture-stats`/`--capture-timing=N` + `autobuild/render_stats.mjs` over every view; budgets in STYLE.md and `autobuild/render_budget.json`; baseline max 526 draws, 27k tris, GPU 5.4 ms on the GT 730M. See PROGRESS.md.)* `godot/tools/render_stats.gd`: print draw calls, triangles,
  objects in view for a given view. Propose budgets for the Compatibility renderer on a GT 730M-class
  GPU, record them in `STYLE.md`. Frame time is measured only when running windowed on the
  dev machine; software-rendered frame time is meaningless.
- [x] **P1-2 Asset ledger.** *(Done: ASSETS.md + CREDITS.md; both Quaternius zips checked CC0. The free character pack has only Superhero male/female bodies, no Regular/Teen: substitute logged REVIEW, note in BLOCKED.md.)* Create `ASSETS.md` (name · source URL · license · date · modified?) and
  `CREDITS.md`. Free sources only (DECISIONS.md D10): CC0 first, CC-BY if credited. No paid AI
  tools or credits, nothing bought. Never: NC/ND licences, ripped game assets, anything unclear.
  Add the two Quaternius packs the user downloaded (Universal Base Characters, Universal Animation
  Library, both CC0, zips in `autobuild/incoming/`).
- [x] **P1-3 STYLE.md.** *(Done: STYLE.md §1–6 above the budgets: figures (blank, putty-grey satin, heights 180/176/160/145, one nudge each), team identity and family colours, house scale to the thresholds, rooms, palette, lighting, the 9-point "polished" checklist. No references were supplied. See PROGRESS.md.)* Art direction per DECISIONS.md D2 (deadpan): identical, blank-faced,
  slightly off-proportioned, silly figures with no facial features and no expressive acting (not
  literal crash-test dummies); the house is the realistic side — believable suburban furniture,
  materials and warm lighting, as realistic as the Compatibility renderer allows. No toon outlines,
  no cartoon VFX or confetti. Comedy comes from plain bodies doing absurd things straight-faced.
  If the user left images in `autobuild/references/`, derive from them and cite which. Define the
  figures' proportions and material, the house's materials and palette, the lighting, the budgets
  from P1-1, and what "polished" means.
- [x] **P1-4 ArtTheme: one shared material and lighting setup.** *(Done: `ArtTheme` + `art/theme/default_theme.tres`; figures, cash and blockout re-materialed from it; sun shadow on, lamps built but off on cost, warm sky fill + ambient, linear tonemap. See PROGRESS.md.)* One `ArtTheme` Resource holding the
  character material, realistic-leaning house materials and warm interior lighting, working in the
  Compatibility renderer. No outline shader. Every imported mesh gets its material replaced from
  the theme so mixed sources look like one game. Changing the look later = editing the theme.
  *Verify:* frames.
- [x] **P1-5 Style slice.** *(Done: `autobuild/style_slice.mjs` shoots A putty / B painted clothes / C vinyl big-head (+ the pick) in the study from 4 views into `autobuild/slice/`; figures baked blank by `autobuild/figure_bake.mjs`; STYLE-PICK = painted clothes + halved nudge + P1-4 lighting, adopted in `default_theme.tres`. See PROGRESS.md.)* Build **three** variants (A/B/C) of the same room (use the vault room),
  all following D2. They differ in how the Quaternius figures (D10) are made deadpan — three
  different blank, silly treatments — and in the house lighting. Capture each from 4 views into
  `autobuild/slice/`. Pick the recommended variant, write the reasoning in DECISIONS.md under
  `STYLE-PICK` (REVIEW). **Do not wait for the user** — adopt your pick and continue; the user may
  override and the theme makes that cheap.
- [x] **P1-6 Asset import pipeline.** *(Done: `fetch_polyhaven.mjs` → `import_asset.mjs` / `tools/import_asset.gd` (scale, pivot, no collision, one mesh, theme material names, budget, decimation) → `ArtTheme.prop_instance` with null fallback; `--capture-prop` to see one; documented in `godot/art/README.md`; two Poly Haven samples in `godot/art/props/`. See PROGRESS.md.)* A documented, repeatable path from a downloaded `.glb`/`.fbx`
  to `godot/art/…`: **scale to world units (1 unit = 1 cm, so most downloaded assets, authored in
  metres, need ×100)**, Y-up, pivot, theme material, LOD/poly check against the budget. Keep the
  `ResourceLoader.exists` + primitive fallback convention from `godot/art/README.md`.
  Art meshes never carry collision; the blockout/collision data stays the source of truth.

## Phase 2 — Characters and animation

- [x] **P2-1 The family of four** *(Done: both bodies decimated to 5,000 triangles in `figure_bake.mjs`; six `FamilyMember`s (dad, mom, elder girl/boy, younger girl/boy) in the theme, drawn per roster slot; `autobuild/family_lineup.mjs` shoots them. See PROGRESS.md.)* from the Quaternius Universal Base Characters per DECISIONS.md D10:
  dad, mom, elder child, younger child (Regular male/female = dad/mom, Teen male/female = the kids).
  They differ in size and shape only, and all have blank faces per D2: remove eyes, hair and facial
  detail, smooth plastic-like material, slightly off proportions; decimate to the `STYLE.md` budget.
  Make both children available as a girl and a boy so D3 option (d) (kid swap) works. Unzip from
  `autobuild/incoming/` (keep the zips out of git), record in ASSETS.md. The old blocky
  `character_a/b.glb` stay in place until the new figures load (art stays optional via fallback).
- [x] **P2-1b Distinct family members in family outfits (DECISIONS.md D3, updated 2026-11-14).**
  *(Done 2026-11-15: six bodies, one per member (dad Male_Shirt, mom Female_Dress, elder girl/boy
  Female_Alternative/Male_LongSleeve, younger girl/boy Female_TankTop/Male_Casual), each with an
  `outfit`; `family_palettes` in the theme (A green + denim, B rust + mustard); frames in
  `autobuild/frames/p2_1b/teams_*.png`. At 40 m the teams read; members only as dad / mom / a child.
  See PROGRESS.md.)*
  *(First pass done 2026-11-14: all four packs in `autobuild/Incoming/` checked CC0; pick =
  Quaternius Animated low poly men/women (REVIEW), re-rigged onto the figure skeleton by
  `tools/rerig_character.gd` (`autobuild/rerig_family.mjs`) with a clean egg head; the whole family
  and `figure_anims.res` use them. See PROGRESS.md.)*
  **Reopened after the user's playtest: identical figures made the game confusing.** Build the
  family to the new D3 default: dad, mom, elder child and younger child each have a clearly
  different body shape and outfit, readable at a distance, and each family wears matching outfits
  in its own colour scheme (like a family in matching sweaters), so teams are obvious. Figures stay
  blank-faced and deadpan per D2: only clothes, colours and body shapes differ. Use the bodies and
  outfits in the four packs already checked (any of their bodies, not only the two picked); stay
  within the poly budget and keep the existing animations working. Keep a girl and a boy at each
  child size so the kid swap option still works. Outfits and colour schemes are data in the theme.
  Log the result in DECISIONS.md as REVIEW. *Verify:* lineup and turnaround frames re-shot; both
  families side by side from 20 m and 40 m, each member and each team told apart in the frame.
- [x] **P2-2 One skeleton, one animation set** *(Done: `art/characters/figure_anims.res`, 24 clips built by `tools/build_figure_anims.gd`; deadpan picks and IK arm poses (carry overhead, panic arms, throw); stride speeds per loop; `anim_sheet.mjs` contact sheets. See PROGRESS.md.)* from the Quaternius Universal Animation Library per
  D10 (same rig as the base characters). Needed: walk, panic-run with arms up, idle (completely
  still), jump and land, crouch-walk, carry-overhead walk and run, throw, jail run-in-place, free
  ally. Procedural wobble allowed but subtle. No ragdoll, stumble or get-up (D9).
- [x] **P2-3 Animation driver.** *(Done: `FigureAnimator` (AnimationTree: base Transition, stride-matched rate, arms-only one-shots) from sim state; one-shots from confirmed-state changes; contact sheets of live bodies for jog/walk, jump, crouch, grab/carry, throw, seize, free in `autobuild/frames/p2_3/`. Panic run waits for P4-1's speed boost, jail run-in-place for P4-3. See PROGRESS.md.)* AnimationTree/state machine driven from simulation state
  (read-only; presentation never mutates the sim). *Verify:* frames/gif-like contact sheets per state.
- [x] **P2-4 Team tell (DECISIONS.md D3, updated 2026-11-14).** *(Done 2026-11-15: default = family
  outfits with all four options off; (c) switches the outfits back to identical plain clothes plus
  the wristband; choices saved under the old default are not read. Frames of the default and each
  option in `autobuild/frames/p2_4/`. See PROGRESS.md.)* *(First pass done 2026-11-13:
  `TeamTell` setting, all four options combinable; menu checkboxes, F5-F8, `--team-tell=`; default
  minimap + wristband; frames of every set close/20 m/40 m in `autobuild/frames/p2_4/`. See PROGRESS.md.)*
  **Reopened after the user's playtest; do it after P2-1b.** The shipped default becomes the new D3
  default: distinct family members in matching family outfits (from P2-1b), so teams are obvious
  with no other tell. Keep the earlier ideas as switchable options for later playtests, data-driven,
  combinable, from the settings and a debug key with no code change: (a) marker over your own
  teammates only, never over enemies; (b) minimap showing only your teammates; (c) identical
  families except one detail (this option switches the family outfits back to identical, plus the
  wristband); (d) kid swap. They are off by default. Log the new default in DECISIONS.md as REVIEW.
  *Verify:* frames of the default and of each option, from 20 m and 40 m.
- [x] **P2-5 Turnaround sheet.** *(Done: `node autobuild/turnaround.mjs` → `autobuild/slice/turnaround_<member>.png`, the six family members, each one frame of four copies turned front/right/back/left against their own line of sight. See PROGRESS.md.)* One capture per character from 4 angles in `autobuild/slice/`.

## Phase 3 — The house and the lot

- [x] **P3-1 Kit selection.** *(Done: Kenney Furniture Kit for furniture and appliances; Poly Haven textures plus ambientCG for carpet/wallpaper; the shell generated from the blockout; safe, jail pen and cash our own. `autobuild/fetch_kenney.mjs`; 8 trial pieces in `art/props/kenney/`, seen in kitchen A and bedroom A. REVIEW. See PROGRESS.md.)* Choose wall/door/window/floor/roof/stair/furniture packs (Kenney,
  Quaternius, KayKit, others CC0). Log in ASSETS.md. Prefer one or two coherent packs over many.
- [x] **P3-2 Shell dressing.** *(Done: `ShellBuilder` generates the textured shell from the blockers at load: plaster/block/brick walls, tiled/oak/carpet floors, ceilings, oak treads with painted risers, casings, open family-colour french doors, skirting, a hipped roof; one mesh per house. Collision and zones untouched. Frames of all 16 rooms, 6 exteriors, 16 camera views. See PROGRESS.md.)* Visual shell from the existing blockout data (`godot/game/blockout`,
  `HOUSE_LAYOUT`/`WORLD_AUTHORING`): walls, floors, doors, windows, stairs, roof with reveal. Collision
  and zones unchanged. *Verify:* content validator + all tests green; frames of every room.
- [x] **P3-3 Interiors.** *(Closed 2026-11-15 by the user's re-plan: its bot items are in "Backlog: bots"; GPU timing was done in P3-3b. Banisters were not built.)* *(Partly done: every room furnished with real collision at the 120/≥210 thresholds from one table in `build_house.gd`; Kenney pieces fitted to their boxes; procedural safe and jail pen. Left: a 4v4 bot stall in the upstairs study corner, a team_a lean in the sweep, GPU timing, banisters. See PROGRESS.md.)* Furnish every room. Obey `WORLD_AUTHORING.md` §12 thresholds: anything the
  rules let you climb must *look* climbable, anything that blocks must *look* tall. Distinct
  silhouettes for vault, cash bundle, jail/basement door, safe room.
- [x] **P3-3b Furniture follow-ups.** *(Done: the "study corner" stall was bots patrolling a zone's box centre (the yard's is inside the house wall, the lot's nearest stance is House A's bedroom, jail/kitchen centres are nearest furniture tops); `NavGraph.zone_point` now gives an on-foot stance in the zone. 4v4 seed 8 stalls 626 → 169 s; sweep side lean team_a 10 / team_b 13, house A 22 / B 20; kitchen GPU 8.7 ms; cash on a top is out of floor reach (pickup 70), so bots ignore it. 4v4 stairwell congestion left as P3-3c. See PROGRESS.md.)* With furniture in (P3-3): (1) 4v4 bot_match seeds 3 and 8
  stall 600+ s, 88 % of it in five spots, the worst being the upstairs study NE corner in both houses, bots at leg 0
  of a PATROL route. Find what the leg aims at and fix it (measure first; `bot_match --team-size=4 --seed=8 --once`).
  (2) Re-run `autobuild/side_sweep.mjs`: the decided matches leaned team_a 16 to 6. (3) GPU timing of the kitchen and
  bedroom views against the 9 ms budget (`render_stats.mjs`). (4) Check that bots can fetch cash lying on a
  120 top. *Verify:* 4v4 sweep stalls back near the 3v3 range, and side lean within P0-5b's target.
- [x] **P3-3c 4v4 stairwell congestion.** *(Done 2026-11-15: not congestion. One bot at a time failed to step off a landing onto the flight below: the route's drop waypoints were ticked off from the lip, and re-aiming at the landing spot turned the body back. Fixed in `BotDirector` (`_has_reached`, `_drop_pending`). 4v4 sweep stalls 16–69 s, median 56 (3v3: 14–88, median 42). Undecided matches went up; see P3-3d and PROGRESS.md.)* After P3-3b, 4 of 16 4v4 sweep matches still stall 228–374 s
  (median 125; 3v3 range 24–132), all with `--swap-houses`. `bot_match --team-size=4 --seed=4 --once --swap-houses`:
  63 % of 374 s in five spots at the two stairwells (House A local ~(250–370, 1450) by stair B, ~(1570–1690, 490)
  by stair A), DEPOSIT routes at legs 3–5, many bodies at once. Measure first (who is pressed against whom, which
  leg); the give-way rule in `BotDirector._steer` is the likely place. *Verify:* 4v4 sweep stalls within the 3v3 range.
- [-] **P3-3d Matches that end level after the drop fix.** *(Deferred by the user, bot balance, 2026-11-15; see "Backlog: bots".)* *(Partly done 2026-11-15: the patrol-post idling was a bot standoff; `risk_weight` 1400 → 800 in the bot profile ended it (idle median 10–24 s a match) and the house lean (A 13, B 14), drawn rounds 11 → 6, but 5 of 32 matches still end level (target 2). Mode files unchanged. Left: P3-3e. See PROGRESS.md.)* With bots no longer stuck on landings (P3-3c), the
  3v3 + 4v4 sweep (seeds 1–8, as-is and swapped) left 6 of 32 matches undecided, against 1 of 32 at P0-11: 28 of
  85 rounds ended on the clock and 11 were drawn, and 91 % of seizures were rescued (85 % before). 3v3 also leaned
  to House B, 10 to 3 (4v4: A 8, B 5). Measure first (`node autobuild/side_sweep.mjs --sizes=3,4`, and
  `--mode.capture_seconds=` / `--mode.round_seconds=` as arguments): is it the rescue rate, the 1117 s of
  patrol-post idling at 4v4 (`bot_match --why-idle`: STEAL scores about −3400 with 4 threats), or the clock?
  Change mode data, not rules; tuned against bots, so REVIEW. *Verify:* at most 2 of 32 undecided, and neither
  house above P0-5b's 15-of-24 rate; stalls stay within the P3-3c range.
- [-] **P3-3e Level matches, second attempt (the clock).** *(Deferred by the user, bot balance, 2026-11-15; see "Backlog: bots".)* *(Partly done 2026-11-15: 3v3 and 4v4 rounds are 240 s (REVIEW); level matches 5 → 1 of 32. The one stall outlier was a movement fault (a body flush against a stair's side wall never got the step-up), fixed in `MovementSystem`. Not met: House A 20 of 32 (at the limit, not under it), stalls 13–125 s against 14–88, and a new lean by seat name, team_a 23 to 8. Left: P3-3f. See PROGRESS.md.)* After P3-3d's bot fix, 5 of 32 sweep matches (3v3 + 4v4,
  seeds 1–8, as-is and swapped) still end level in regulation: 35 of 88 rounds run to the clock and 6 of those are
  drawn, with 91 % of seizures rescued. A half-sweep at `--mode.round_seconds=240` with the OLD bots gave 1 of 16
  level (reference 4 of 16) but matches up to 735 s. Run the full sweep at 240 (and 210) with the new bots:
  `node autobuild/side_sweep.mjs --sizes=3,4 --mode.round_seconds=240` (about 30 min). If it reaches at most 2 of 32
  without the match median going far past 400 s, put it in `house_3v3.tres` / `house_4v4.tres` (REVIEW); if not, log
  that level rounds are a rules question (a drawn round is replayed; the target is 7 of 8) for the user, and leave
  the numbers. *Verify:* at most 2 of 32 undecided, neither house above 15 of 24, stalls within the P3-3c range.
- [-] **P3-3f team_a wins by seat name.** *(Deferred by the user, bot balance, 2026-11-15; see "Backlog: bots".)* The sweep after P3-3e (`node autobuild/side_sweep.mjs --sizes=3,4`, 240 s rounds,
  with the step-up fix) gave team_a 23, team_b 8 by NAME (as-is 14 to 2, swapped 9 to 6) and House A 20, B 11. The same
  sweep before the step-up fix, at `--mode.round_seconds=240`, gave 17 to 15 by name and A 19, B 13; at 210, 13 to 18. So
  either the fix (`_apply_displacement`: a single-axis slide now tries `_try_step_up`) favours the lower entity ids, or it
  is one unlucky sample (about 2.7 standard deviations). Measure first: run seeds 9–16 (`--first-seed=9`) to see whether
  the lean repeats. If it does, PROJECT_MEMORY §6c-ii says where to look (seat-ordered loops: movement order, sidestep
  side, capture loop) and `tools/twin_probe.gd` finds the first tick a match and its swapped twin part. Also re-measure
  stalls per minute of match rather than per match (matches are a third longer at 240 s, and the range is 13–125 s
  against P3-3c's 14–88). *Verify:* over 32 fresh matches neither name nor house above 15 of 24; at most 2 level.
- [x] **P3-4 Exterior.** *(Done 2026-11-15: `ExteriorBuilder` (railings, timber fence, streets, neighbours, hedges, trees, gravel, paths); own sky shader with clouds that fade before the horizon, haze curve in the theme, outdoor textures mipmapped, tints and a softened brick at the right size. 22 exterior views opened. Exterior views measure 10.1–10.9 ms GPU and 255–383k triangles, over budget since the exterior went in: left to P3-6. See PROGRESS.md.)* Lot, fences, garden, trees, path, neutral strip, street, sky, sun.
- [x] **P3-5 Lighting and readability pass.** *(Done 2026-11-16: contact shadows under figures and loose bundles; emerald cash; jail cold and dim through materials; ceiling fittings drawn but room lamps OFF (+4.2 ms GPU in every indoor view because the shell is one mesh per house); oak handrails on every flight's walled side, string boards on the open sides, which have no collision and stay open. Views are over the 9 ms GPU budget as before this task (kitchen 11.5): P3-6. See PROGRESS.md.)* Lighting per room, shadow settings the Compatibility
  renderer can afford, contrast between floor/wall/characters/cash. Stair banisters (railings) on
  every flight, with collision matching the existing stair walls, checked from the stair cameras.
  *Verify:* frames at day-like exposure; cash readable at 30 m.
- [x] **P3-6 Performance pass** against the budgets from P1-1. Merge meshes/instances where needed. *(Done 2026-11-16: furniture, cash bundles and trees merged at load by `MeshMerge`; sun shadow map 2048 (REVIEW). All 61 views within draws/triangles (worst `approach_from_south` 404 / 233k, was 654 / 384k); 8 timed views at 4v4 all within GPU 9 ms and frame 12 ms (worst kitchen 8.3 / 10.7, was 11.6 / 14.0). Draws and triangles of three views gated in the full verify. See PROGRESS.md.)*

## Milestone — playtest feedback (user, 2026-11-16): do these five first, in this order

Written after the user's playtests. They come before the open Phase 4 and 5 tasks below, so the
loop takes them first. The order matters: names first (small, visible), then the figures' look,
then the fence rule and layout (which defines "own side"), then the isolation of the two houses
(which encloses whatever layout P3-8 leaves), then the home-side speed that depends on the
territory line. The parts of these tasks that were first missing (the gap, the back staircase,
P3-7) were filled in on 2026-11-16. Milestone: a friends playtest, so a working, simple version
beats a polished one. A task line tagged with a worker model (the tag is the word "worker", a colon
and a model name, in round brackets) runs on that model (see `loop.mjs`). No open task is tagged now:
Fable needs paid usage credits (2026-11-17), so the tags were removed from the open tasks.

- [x] **P5-0 Family display names.** *(Done 2026-11-16: `FamilyNames` in `game/greybox/family_names.gd` reads the `.cfg` once; status line, headlines and debug HUD use it; `family_names_test` 26 checks; the names are found only in the `.cfg`; export preset includes it. See PROGRESS.md.)* Each family gets a display name ("the family display names"),
  kept in ONE small text file, `godot/content/family_names.cfg`, two lines: `team_a_name=` and
  `team_b_name=` (plain text after the `=`, no quotes needed; blank lines and lines starting with `#`
  are ignored). The file already exists with the first two names, and `HOW_TO_PLAY.md` has a section
  "Changing the family names" that tells the user which file and lines to edit.
  Make the game read the file ONCE at start (one small loader class: trim spaces, strip optional
  quotes; a missing file or an empty value falls back to "Family A" / "Family B", never "Team A/B")
  and use the names everywhere a player sees a team: the HUD bar and status line, the menus and
  lobby, round and match results, the minimap and team-tell labels, any text a player can see.
  Internal ids stay `team_a` / `team_b` (sim, network, content, tests). No "Team A/B" text left on
  screen: search the UI code and scenes for it. **Nothing else in the project may contain the names
  as fixed text**: code, scenes, tests and docs say "the family display names"; tests compare with
  what the loader returns, never with a literal name. The names are presentation only: never in the
  sim, a snapshot or a network message (each machine shows what its own file says). The export
  (P7-1) must include the file. When done, delete the "until P5-0 is finished" caveat in
  `HOW_TO_PLAY.md`. *Verify:* one table-driven test of the loader (both lines, spaces, quotes, empty
  value, missing file, comment lines) and a search showing the names appear in no file but the
  `.cfg`; then the full `verify.mjs`. No frame captures.
- [x] **P2-6 Hair and builds: make each family member recognisable** *(Done 2026-11-17: hair shapes and dad's belly generated in `tools/rerig_character.gd` (`--hair=`, `--belly=`); hair colours and mom's / dad's builds in the theme; a member's drawn height is its body's, hair not counted. Frames in `autobuild/frames/p2_6/`; the lineup's 20 m and 40 m shots are blocked by the P3-4 exterior and show nothing. See PROGRESS.md.)* (the user's design notes from
  playtest; keep their spirit, refine as needed). Dad has a belly (dad bod) and a comb-over. Mom is a
  little jacked (broad shoulders, strong arms) with a tall stiff hairdo. The son has a small mohawk.
  The daughter has two pigtails. The elder and younger variants follow the same idea (the elder and
  younger boy each get the mohawk, the elder and younger girl each get the pigtails, told apart by
  size and shape). Hair is plain painted solid shapes in the figure material (no strands, no
  texture), built into the figure the way P2-1b's clothes are, following the Head bone; hair colours
  are data in the theme (REVIEW). Builds (belly, shoulders, arms) are bone scales and body shape in
  the theme data, as in P2-1. Faces stay blank and deadpan (D2): no eyes, mouth or nose; drawn faces
  are in the Backlog. Update STYLE.md §2.1 and §2.2 (hair is now allowed as plain shapes; faces are
  not) and note it on D2; log the choices in DECISIONS.md as REVIEW. Art stays optional via fallback;
  the poly budget and the animations still hold. *Verify:* the full `verify.mjs`; ONE lineup and
  turnaround capture set at the end, opened and judged against this text, and at most one redo.
- [x] **P3-8 Territory line, gate and house layout.** (The user's rules.) *(Done 2026-11-17: no neutral ground, the fence on x 3640 is the line; seize needs both bodies on the captor's side and no blocker between them; 400 gate + two 160 crossings; houses 2400 apart (was 520, 4.4 s at 540); an outside back staircase to Landing B per house; three yard props per house, same boxes, drawn per family. Frames in `autobuild/frames/` (`lot_overview`, `ext_gate_mid`, `ext_cross_*`, `ext_backstair_*`, `cam_backstair_top`, `cam_fence_gate`). See PROGRESS.md.)*
  1. **The boundary fence is the territory line: no neutral strip.** A defender can seize an
     opponent anywhere on the defender's side of the fence (house and yard); an opponent on their own
     side is safe. Check what the sim does today (zones, `ZoneDef.Role.NEUTRAL`, the seize rule, the
     validator) and change it to exactly this; update D9 and the docs (`HOUSE_LAYOUT.md`,
     `WORLD_AUTHORING.md`, `PROJECT_MEMORY.md`). Table-driven test for the seize decision on each
     side of the line.
  2. **One shared gate in the middle plus one smaller crossing at the back**, so the gate cannot be
     camped by one defender.
  3. **The gap between the two houses is double today's distance**, and a walk across should take
     4 to 6 seconds at walking speed (`move_speed` 540 a second, so about 2,200 to 3,200 units; measure
     today's distance first and check the result against both numbers). The planner may re-orient the
     houses (for example front doors facing each other across the fence) if that plays better. Both
     lots stay exact mirrors (the level-symmetry check in `verify.mjs` must stay exact).
  4. **Same layout in both houses, but each one visibly its own:** the family colours on trim, door
     and roof, plus two or three different yard props per house.
  5. **An outside back staircase: one per house, mirrored,** from the back yard up to the upstairs
     landing, never directly into the master bedroom. Real collision (matching how it is drawn), the
     bots' routes rebuilt, and the symmetry probe passes. If round times clearly break because of the
     longer walk, lengthen the rounds once in the mode files (REVIEW); no sweeps.
  Bots only have to keep working (the gate is `verify.mjs`); no bot tuning or sweeps. *Verify:* the
  full `verify.mjs`; ONE set of exterior, gate and staircase views at the end, opened and judged, and
  at most one redo.
- [x] **P3-7 Isolation: the two houses stand alone.** *(Done 2026-11-17: no other house anywhere; a 380 hedge behind both garden fences (cut away like the fence) and across both streets' far sides, tree belts beyond; each street a short dead end that leaves down a hedged lane into the trees; roof tiles and fascias in the family colours (theme `family_roof_colours`). All 25 exterior views opened, no third house. See PROGRESS.md.)* Remove every other house from the exterior
  (the neighbours' houses and the row of houses across the street that `ExteriorBuilder` draws since
  P3-4). Enclose the two lots with tall hedges and trees; the street is a short dead end. From every
  exterior camera only the two houses are visible. Each house gets its family's colours on trim, door
  and roof (colours are data in the theme; this overlaps P3-8's "visibly its own": P3-7 does the
  colours, P3-8 does the yard props). Do it after P3-8, so the hedges and trees enclose the final
  layout. Presentation only: no collision or zone change, and the bounds stay the real walls. The
  camera can stand outside the bounds (see `fence_cutaway.gdshader`), so a tall hedge near the
  bounds needs the same camera care as the fence. Update STYLE.md (the suburb is gone) and ASSETS.md
  for any new texture. *Verify:* the full `verify.mjs`; ONE set of every exterior view in
  `views.json` at the end, opened and judged (no third house in any of them), and at most one redo.
- [x] **P4-8 Panic run is animation only; defenders are faster at home.** *(Done 2026-11-17: `panic_speed_scale` removed, `home_speed_scale` 1.08 in `MovementSystem._speed_for`; the animator reads `is_panicking`; hedge REDO. See PROGRESS.md.)*
  1. **The chased player's panic run is animation only (arms up), with no speed boost.** Remove the
     speed multiplier (`panic_speed_scale`, 1.2, in `content/tuning/tuning_def.gd` and the `.tres`
     files, and where `MovementSystem` applies it). Keep what drives the arms-up pose (the forward
     count after about 2 s) because the animation uses it. The carrier's 0.85 factor is unchanged.
  2. **New: a player standing on their own side of the fence (a defender) moves at 1.08x**, a value
     in content data (REVIEW). Deterministic, decided in the sim from the territory line of P3-8,
     never from the presentation. Unspecified: it multiplies with the carrier's 0.85 (a carrier at
     home is 0.85 × 1.08); say so in the log.
  3. Update D9 (the panic run row, and the new home-side speed). Update the tests (the panic cases
     become "no speed change", plus table rows for the home-side factor on each side of the line)
     and the snapshot if a field is added or removed.
  4. Bot behaviour only has to keep working; no tuning, no sweeps. *Verify:* the full `verify.mjs`;
     ONE contact sheet of the panic run (arms up, same pace) and of a defender at home, at the end,
     and at most one redo.

## Phase 4 — Verbs (DECISIONS.md D9; see `DESIGN_DIRECTION.md` §5)

The v1 verb set is fixed by D9. Each new verb: a sim command + system (general, never
location-gated) + tuning in `.tres` + a table-driven test for its *decisions* only + presentation +
frames + bot_match still deterministic. Crouch, jump and throw already exist in the sim; vault was
removed on purpose (do not rebuild it). No ragdoll, knockback, slide, shove or drop-from-height in v1.

- [x] **P4-1 Panic run per D9:** sim tracks how long forward is held; speed boost from content data; deterministic; bot_match still green (this means verify.mjs passes, nothing more) *(Done 2026-11-16: `forward` flag on Move, `forward_ticks` count, ×1.2 after 2 s (REVIEW); snapshot format 3; 21 table cases; contact sheet `autobuild/frames/p4_1/panic_sheet.png`. See PROGRESS.md.)*
- [x] **P4-2 Presentation for jump, crouch, carry and throw per D9** *(Done 2026-11-16: audit sheets in `autobuild/frames/p4_2/` (own body via `--pilot=carry`); landing settle dip 6 / 0.2 s (REVIEW), grab without fade-in, released bundle eased from the hands onto its arc, bodies face their drawn travel (no face in the wall on a slide); crouch-walk kept at ×4.07 (REVIEW); MeshMerge fallback fix. See PROGRESS.md.)*
- [x] **P4-3 Jail run-in-place per D9:** the jailed player's inputs drive animation and camera only, never position *(Done 2026-11-16: jailed jumps counted in the sim (`held_jumps`, snapshot format 4), never kept for release; jog / crouch / crouch-walk / a 60-high drawn hop in place from the intent, facing the keys (REVIEW); mouse still turns the camera. `autobuild/frames/p4_3/jail_sheet.png`, `jail_chase.png`. See PROGRESS.md.)*
- [x] **P4-4 Players block each other like walls** (check what the sim does now; make bodies block if they pass through) *(Done 2026-11-16: measured with table rows at the game's numbers; head-on panic runners never passed through, but a running jump went through a standing body's chest. Sideways moves now meet a body as a cylinder of its drawn height, vertical moves keep the sphere; the sidestep round a body stays; nobody is moved by a bump. A fall onto a body still rests inside it (REVIEW lead). REDO: a jailed own body is not faded. See PROGRESS.md.)*
- [x] **P4-5 Cash tumble and bounce after a throw or drop** (cosmetic; snaps to the sim's position) *(Done 2026-11-16: `BundleTumble`: end-over-end spin in flight (540°/s thrown, 135°/s dropped), two hops on landing (first clamp(speed × 0.02, 4, 14), a drop ×0.4) while the spin eases to the nearest flat pose; drawn only, at the sim's x/z, exactly on the sim at rest. `--pilot=carry_out`, follow views `bundle` / `bundle_r`. Sheets in `autobuild/frames/p4_5/`. See PROGRESS.md.)*
- [x] **P4-6 Bots and panic run.** *(Done 2026-11-17: nothing to do. P4-8 removed the panic speed boost and its verify is healthy; bots never set forward.)* Bots may use panic run, but only so they do not break or get stuck. No tuning, no sweeps; verify.mjs is the gate. *(2026-11-16: P4-8 runs first and removes the panic speed boost, so there is no panic speed for bots to use. This task then shrinks to "bots do not break or get stuck with the new rules"; if verify is healthy, there is nothing to do: tick it with that note.)*
- [x] **P4-7 Verb readability audit by frames** *(Done 2026-11-17: audit table in PROGRESS.md, no code changed; seize and free not seen in current art.)* *(2026-11-16, testing diet: audit the frames the earlier verb tasks already made, `autobuild/frames/p4_*`; no new captures.)*

## Phase 5 — Game feel, UI, audio

- [x] **P5-1 Menus.** *(Lobby done 2026-11-17: `LobbyPanel`; see PROGRESS.md.)* *(2026-11-17: settings (sensitivity, volumes, rebindable keys), SFX/Music buses, pause, results panel done. Left: the lobby screen (seats/mode/bots/Start before a menu-hosted match); the menu host still starts at once. See PROGRESS.md.)* A basic main menu already exists (`main_menu.gd`): audit it, then build it out —
  host/join (code field, later Steam invite), lobby screen with
  seats/teams/mode/bundles/bots, pause, settings (sensitivity, volume, keybinds), results screen.
- [x] **P5-2 HUD: a fighting-game style top bar** *(Done 2026-11-17: `MatchHud` bar, `MatchStatus.cash_split` + 9-row test. See PROGRESS.md.)* (the tug-of-war cash bar). ONE bar across the top:
  the first family's colour fills from the left, the second family's from the right, and the split
  follows each family's share of the banked cash (equal at 0 and 0; the whole bar to one side only
  when the other has nothing). Each family's display name (from P5-0's loader, never typed into the
  UI) and its cash count sit at its own end of the bar; the round timer is in the middle. The family
  colours are the theme's. Also on the HUD: the carry state and the jail timer (and the rescue prompt
  and the teammates-only minimap that were already part of this task; D3 option b). Replace the
  debug text with it; the debug HUD stays behind its F-key. The split is a pure function of the two
  cash counts: give it a small table-driven test (0/0, 1/0, 3/1, equal, one side only). *Verify:*
  that test and the full `verify.mjs`; no frame captures.
- [x] **P5-3 Audio.** CC0 SFX and a music loop (Kenney, freesound CC0, OpenGameArt CC0): ordinary
  household sounds — footsteps, doors, grab, caught, free, cash, alarm-ish sting, UI. No cartoon
  sounds (D2). Audio buses, volume settings.
- [x] **P5-4 Deadpan feedback: plain, physical, short. No confetti or cartoon effects.** *(Done 2026-11-17: `GameFeedback`: event line, vanish puff, seized/freed cut, camera nudge, HUD cash bump. Unseen. See PROGRESS.md.)* (D2.)
  Cheap in the Compatibility renderer.
- [x] **P5-5 First-run clarity.** *(Done 2026-11-17: FirstRunGuide step line, controls strip, How to play panel, F9 skip. Unseen. See PROGRESS.md.)* Controls hints and a 60-second guided first match so a friend can
  join without a lecture.

## Phase 6 — Networking and Steam

- [x] **P6-1 Loss and lag.** *(Done 2026-11-17: `LinkConditions` on the loopback; net_loopback IN LOCKSTEP at 100 ms + 5% loss; net_prediction CONSISTENT at 3 and 6 ticks + 5% loss. See PROGRESS.md.)* Add latency/packet-loss options to the loopback transport; confirm
  prediction/rollback/snapshots hold at 100 ms + 5% loss; fix defects.
- [x] **P6-2 Host modes.** *(Done 2026-11-17: listen host documented in ARCHITECTURE.md; `--headless --dedicated` built as a thin flag in greybox_main.gd. See PROGRESS.md.)* Confirm what exists (player-hosted listen mode vs dedicated headless) and
  document in `godot/ARCHITECTURE.md`. Implement a headless dedicated host only if it is small.
- [x] **P6-3 Steam transport** *(Done 2026-11-17: `SteamTransport` + fake-Steam contract rows, 50 checks; live two-instance test waits on BLOCKED.md.)* behind the existing session/transport interface using GodotSteam
  (dev with Steam test app id 480). Works with two local instances where possible.
  Needs the user's Steamworks app for the real id → write BLOCKED.md for that part only.
- [x] **P6-4 Invite/join flow** *(Done 2026-11-17: Host on Steam, overlay invite, `+connect_lobby`, join_requested; live test waits on BLOCKED.md.)* through Steam lobbies, keeping the room-code path for Tailscale/LAN.

## Phase 7 — Release candidate

- [x] **P7-1 Export.** *(Done 2026-11-17: `node autobuild/build.mjs` -> `build/CashGrab.exe` 118.5 MB, smoke run clean. See PROGRESS.md.)* Windows export preset, a `autobuild/build.mjs` that produces `build/CashGrab.exe`;
  needs export templates installed (write BLOCKED.md if missing; do not download 800 MB unprompted — ask in the report).
- [x] **P7-2 Quality settings and performance** on the dev machine (windowed, real GPU): record FPS in `PLAYTEST.md`.
- [x] **P7-3 Docs.** *(Done 2026-11-17: README rewritten for the Godot game, PLAYTEST.md brought up to date, Credits button + `content/credits.md` copy, STORE_CHECKLIST.md. See PROGRESS.md.)* Update `README.md`, `PLAYTEST.md`, credits screen from `CREDITS.md`, a store-page asset checklist.
- [x] **P7-4 Release sweep.** *(Done 2026-11-17: build.mjs + full verify, no frames per the testing diet; tag v0.1.0-rc1 local.)* Full `verify.mjs --frames` over every room, final PROGRESS entry, tag `v0.1.0-rc1`.

## Backlog — do NOT start unless every task above is done

Proximity voice chat · clip export (seed + input log) · lag compensation · defender prep phase
(traps/locks) · loot variety (TV needing two people, piggy bank) · more maps · cosmetics/progression ·
decoy mannequins/figures placed in the house (must be subtle, not obvious; try after v1) ·
drawn faces on the figures (eyes, mouth: kept blank for v1, D2; hair is allowed from P2-6).

## Backlog: bots — revisit only when the user reports a problem

Paused by the user on 2026-11-15 (DECISIONS.md log): finish Phases 3 to 5 first. Open items, with
the measurements and leads in P3-3d, P3-3e and P3-3f above and in PROGRESS.md:

- **Level matches.** Matches that end level in regulation: 1 of 32 at 240 s rounds after P3-3e
  (5 of 32 before), with many rounds running to the clock.
- **team_a winning by seat name**: 23 of 32 (team_b 8) in the sweep after P3-3e.
- **House A winning 20 of 32** (House B 11) in the same sweep.

A stash on this machine holds session 7's unfinished P3-3f sweep statistics (`git stash list`:
"session 7 leftovers").

PT4-8 (bots catching thieves, the user's one exception) is done (2026-11-19). The items above stay
deferred.

## Backlog: after the playtest — do NOT start before the user has played

- Trial of simple hand-drawn faces (our own dot eyes and line mouth) as a switchable setting; it
  would change D2.
- Underground basement jail (the user's idea from playtest 5; later, not v1). Approved by the user 2026-12-25
  for the grey suburban map only (PT26, branch `suburban-map`); the house keeps its jail as it is.
- Family-typed end-sequence mottos (players type a motto shown in the end sequence; PT6-11 uses captions from a file instead).
- The user may supply their own recorded "fahhh" for the jail sound: it replaces
  `godot/content/sfx/jailed.ogg` (PT2-4) and is logged in `ASSETS.md` as the user's own recording.
- A swear-word filter for family names before strangers can play together on Steam (PT3-3: today
  only friends play, so names are only length- and character-limited).

## Backlog: decisions for the user — never start without the user's say-so

- **Steam relay for real online play** (no Tailscale needed): needs GodotSteam and a Steamworks partner
  account with its app fee ($100). See `BLOCKED.md` (2026-11-17, GodotSteam).
- **Code signing for Windows and Mac** (no "unknown publisher" / "can't be opened" warnings): costs money
  (a Windows code-signing certificate; an Apple Developer account for notarization).
- **Translations** of the game's words (`words.cfg` and the other content text).

## Backlog: ideas the user did not pick (playtest 15) — do NOT start

Offered after the user's fourteenth playtest (2026-12-12) and not picked. Never start one without the
user's say-so.

- Name tags in the ending.
- More sound variants.
- A freeze-and-stamp bust moment.
- Labelled raid dots.
- Extra settings: field of view, invert camera, window size, visual sound cues.
- Steam (a decision for the user: see "Backlog: decisions for the user").
- A store-page kit.
