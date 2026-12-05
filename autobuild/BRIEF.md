# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT8-4 — Standard menu flow

REDO (from PT7-6):
REDO: the end caption (`end_caption.png`) has the outline and the shadow but no tilt, and at ~30 px it reads as ordinary outlined text rather than word art. Give it the same `UiTheme.word_art` tilt as the HUD headline (−2° to −3°) and raise it to ~40 px if it still fits on one line at 1600 (it measured ~740 px wide at 30 px, so ~990 px at 40). Check it in this task's end-of-task frames only if you already shoot the end screen; otherwise measure the width with `Font.get_string_size` and say the number in PROGRESS.md.
REDO: PT7-6 never looked at the Settings card or the pause card titles, which are in Lilita now (wider than Anton). Measure each card title's width against its card with `Font.get_string_size` (no extra frames) and shrink or shorten any that would wrap. Say the numbers in PROGRESS.md.

**Approach**
1. Read `main_menu.gd` (title buttons, `_build_setup`, `_build_join`), `lobby_panel.gd`, `net/lobby.gd` (`choose`, bot fill), `net/lobby_state.gd`, and how `greybox_main.gd` opens the menu / lobby and handles `start_pressed` / `member_chosen`.
2. Title: replace Start a raid / Start a feud / Join a feud with **Single player** (primary, cash green), **Multiplayer**, **Settings**; How to play, Credits, Quit stay as the small link row.
3. Single player card: your name, both family name boxes, **four clickable member cards** (one per member at the chosen team size; each shows the member's PT7-5 head icon from `MatchHud.HEAD_SHAPES` and its role word; the picked one outlined in mustard; a small "Random" link under them), team size picker, and a big **Start feud** button. This replaces the old Setup card for solo.
4. Multiplayer card: your name, team size (used when hosting), the Steam host / host address behind the existing "Advanced", then two big buttons **Host** and **Join**. Host starts hosting and opens the lobby; Join opens the join card (one code box + Join, as today).
5. Host lobby (rebuild `lobby_panel.gd`): code on the charcoal plate at the top with a **Copy** button; two family columns side by side, each with its name box over one seat card per member (head icon, role, who: player name / "Bot" / "Empty", "(you)" on your own); click a card to take it; a **Fill empty seats with bots** switch (host only; the old bots checkbox); **Start feud** (host only). A guest sees the same panel without Copy/switch/Start and with "Waiting for the host to start".
6. Seat taking goes through `Lobby.choose`. Extend it to take a seat in the OTHER family while GATHERING when that seat is empty or bot-held (never a cross-family swap with a human). Carry the family in the guest's request: `LobbyState` version 5 → 6 with one `wanted_team` byte; everything else in the layout unchanged.
7. **Nothing of the match behind menus:** one check (`_menu_or_lobby_open()` or similar) in `greybox_main.gd` that hides MatchHud (score bar, strips), the headline, the guide, the minimap/tell overlay, the hint line and the banner while the title, any card, or the lobby is open.
8. Update `playtest_pilot.gd`'s button names (it finds `StartRaid`, `StartFeud`, `JoinFeud`, `Go`, `JoinGo` by node name) to the new ones, so the pilot still clicks through.
9. Add the seat-taking table to `lobby_test.gd`, ratchet `autobuild/test_baseline.json` (`lobby_test` is 154 now), run verify once, shoot the frames, commit.

**Already decided**
- Button and node names: `SinglePlayer`, `Multiplayer`, `Settings`; cards `StartFeud`, `Host`, `Join`, `JoinGo`, seat cards `Seat_<team>_<slot>`. Words in `content/words.cfg`: `menu_single = Single player`, `menu_multi = Multiplayer`, `multi_host = Host`, `multi_join = Join`, `setup_start = Start feud`, `lobby_copy = Copy`, `lobby_copied = Copied`, `lobby_fill_bots = Fill empty seats with bots`, `lobby_start = Start feud`, `lobby_wait = Waiting for the host to start`, `seat_empty = Empty`, `seat_bot = Bot`, `seat_you = (you)`, `setup_random = Random`. Delete `menu_raid*`, `menu_feud*`, `menu_join`, `setup_go`, `setup_families_host` once nothing reads them (grep).
- Team size choices stay as today (the 1v1 test entry included); it lives on the Single player card and on the Multiplayer card. The lobby does not change team size.
- Cross-family seat taking is allowed (REVIEW): empty or bot-held seats only, while GATHERING. Cut rule: if a guest changing family needs more than re-reading its seat (e.g. a world rebuild) or breaks net_smoke after two tries, keep same-family taking only, show the other family's cards greyed with the occupant's name, and log that in DECISIONS.md.
- Each lobby column gets a 6 px family-colour stripe under its name box (REVIEW: STYLE §5.1 keeps family colours to the HUD bar and results card; the lobby columns must read as families). Everything else cream / charcoal / mustard, `UiTheme` only, Lilita for titles and big buttons, Inter for small text.
- Log in DECISIONS.md as REVIEW: the title's three buttons, the Single player card layout, the Multiplayer card holding name + team size + Host/Join, the lobby layout, cross-family seats, the stripe.

**Files likely touched**
- `godot/game/greybox/main_menu.gd`, `godot/game/greybox/lobby_panel.gd`, `godot/game/greybox/greybox_main.gd` (menu/lobby wiring, HUD hiding, `_pose_screen` names), `godot/game/greybox/ui_theme.gd` (a seat-card style if needed), `godot/game/greybox/match_hud.gd` (only to expose the head-icon drawing for reuse)
- `godot/net/lobby.gd`, `godot/net/lobby_state.gd`, `godot/net/match_link.gd` (if the request path needs the team)
- `godot/content/words.cfg`, `godot/game/debug/playtest_pilot.gd`, `godot/game/debug/frame_capture.gd` (only if a screen name changes)
- `godot/tests/lobby_test.gd`, `autobuild/test_baseline.json`, `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`

**Done means**
- `lobby_test` gains one table covering: take an empty seat; take a bot-held seat (bot released, refill puts a bot back elsewhere when the switch is on, nowhere when off); a picked seat refused with the holder's name; a swap with a Random holder; a cross-family take of an empty seat (or, under the cut rule, its refusal); a `LobbyState` v6 encode → decode round trip with `wanted_team`, and a v5 body refused. Pin ratcheted.
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing: healthy; net_smoke ticks agree; bot match and symmetry unchanged (this is UI + lobby only).
- **Frames: ONE set at the end, at most one redo**, 1600x900, into `autobuild/frames/pt8_4/`: `--capture-screen=menu` (title: logo, Single player / Multiplayer / Settings, link row; no "Start a raid"), `--capture-screen=setup` (Single player card: name, two family boxes, four member cards with head icons, team size, big Start feud), `--capture-screen=lobby` (code + Copy at the top, two columns of seat cards, the bots switch, Start feud; **no score bar, strip, headline or hint behind it**), `--capture-screen=join` (one code box and Join). Open each with Read and write in PROGRESS.md what it actually shows. A view showing any match HUD behind a menu is a fail.

**Do NOT**
- Touch `sim/`, bots, collision, the bot-balance numbers, or anything in the match HUD's look.
- Build a 3D render per seat card (the 2D head icons are the picture).
- Change join codes, the transport, or the reconnect path beyond the one `wanted_team` byte.
- Add a new test file, sweeps, or extra frame sets; no copying another game's menu art.

## PT8-5 — Debug text

**Approach**
1. In `greybox_main.gd` around the hint (`_hud_hint`, ~line 3476) the line shows the network line (HOSTING code … tick …) for host/guest and "[F1] debug HUD" outside exports. Move that decision into one pure static function, e.g. `MatchStatus.hint_text(debug_on: bool, role: int, link_ready: bool, network: String) -> String`.
2. Rule: with F1 off the hint is "" in every build, except a guest whose link is not ready yet, which sees the plain "Connecting to the host...   [F10] cancel" (no match exists yet, so nothing overlaps). With F1 on, the hint is hidden as today and the network line is already the first line of the debug HUD.
3. The banner (`_banner`): the F5–F8 "Team tell: …" line and the "Code copied …" line (~line 520) are debug/dev text: show them only while the debug HUD is on (or drop "Code copied" if PT8-4's lobby Copy button already replaces it). Error banners stay always visible: NO BAKED LEVEL, CONTENT REJECTED, NETWORK failure with [F10].
4. Remove the `OS.has_feature("template")` branch: the rule is the same in every build.
5. Table test in `match_status_test.gd`, ratchet `test_baseline.json` (`match_status_test` is 188 now), verify once, commit.

**Already decided**
- Debug text = the hint line, the network status line, the team-tell banner, the code-copied banner. Player-facing = guest connecting before the match, error banners. Log this split in DECISIONS.md (plain log line, not REVIEW); it supersedes PT6-14's "hint shows outside template builds" row.
- F1 still toggles the debug HUD in every build, including exports.

**Files likely touched**
- `godot/game/greybox/greybox_main.gd`, `godot/game/greybox/match_status.gd`, `godot/tests/match_status_test.gd`, `autobuild/test_baseline.json`, `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`

**Done means**
- One table in `match_status_test`: F1 off × {local, host, guest ready, guest not ready} → "" except guest-not-ready; F1 on × each role → "" (the hint hides; the HUD carries the line); no case returns text containing "tick", "HOSTING" or "[F1]" with F1 off. Pin ratcheted.
- Full `node autobuild/verify.mjs` ONCE at the end, before the commit: healthy, everything else unchanged. No frames.

**Do NOT**
- Capture frames, change the debug HUD's contents, or touch the match HUD layout.
- Hide error banners or the guest's connecting line.
- Touch `sim/` or net code.

## PT9-4 — Lineup gestures and son's hair

**Approach**
1. Why only dad shows: in `family_lineup.gd` `pose_gesture`, dad plays part of the "interact" clip (a visible reach) while mom / son / daughter only turn the head bone 15–20° — invisible on a blank egg head (PT7-4's frames already said the gestures "cannot be told apart in a still"). And `greybox_main.gd` ~line 1674 gives the other family `into_shot = -1`, so it never gestures (PT7-4).
2. Give every member a visible whole-arm gesture, built like the head turn (bone rotations on `UpperArm.L/R`, `LowerArm.L/R`, `Shoulder.L/R`, from `rig_for`'s skeleton, weighted by `gesture_weight`), still stiff and deadpan (D2): dad keeps the interact reach; mom puts both hands on her hips; a son gives one stiff raised-hand wave (right arm up, no waggle); a daughter shrugs (shoulders up, forearms out, palms up). Keep the existing head turn on top if it helps; it may also go.
3. Timing: both families gesture in raid 1's wide shot (from elapsed 0, the other family half a step later), and the local family again in its close shot (from `elapsed - wide`). Later raids' single row shot: the local family from elapsed 0. Lengthen and spread so a still catches them: `GESTURE_TIME` 1.3 → 1.6 s, `GESTURE_STEP` 0.25 → 0.45 s.
4. Put the "who gestures when" decision in a pure static (e.g. `FamilyLineup.gesture_into(team, own, other, elapsed, wide, staged) -> float`) and test it.
5. Son's hair: the mohawk is baked by `godot/tools/rerig_character.gd` (`"mohawk"` case, `_crest_at` = height·sqrt(sin πt): that sqrt-sine profile is the blade). Make it a short, chunky, slightly messy strip: a flat-topped profile (e.g. height·min(1, 2.2·sin πt)), a deterministic per-segment jitter of ±15 % in height from a fixed table (no RNG), wider base. Rebake with `node autobuild/rerig_family.mjs --only=male,casual` (the FBX sources are in `autobuild/Incoming/x/`), new args in `rerig_family.mjs`.
6. Head icon: update `MatchHud.HEAD_SHAPES[&"boy"]` (match_hud.gd ~line 72, "a tall mohawk") to the new low, wide, jagged strip, and fix its comment.
7. Test, ratchet, verify once, frames, commit.

**Already decided**
- Mohawk: elder boy height 16 → 8 cm, base half-width 0.32 → 0.42; younger boy 13 → 6 cm, 0.16 → 0.30. Colour stays the member's `hair_colour` in content data (near-black per STYLE §2). Plain shapes in the figure material, no cards/strands. Update STYLE.md's boy hair row to match. Log the new hair and the four gestures in DECISIONS.md as REVIEW.
- Gestures are presentation only (drawn stand-ins); exactly the held pose at progress 0 and 1, no overshoot.
- The menu backdrop (`menu_backdrop.gd`) also calls `pose_gesture`; it gets the new gestures for free; do not change its timing.

**Files likely touched**
- `godot/game/greybox/family_lineup.gd`, `godot/game/greybox/greybox_main.gd` (~1670–1692), `godot/game/greybox/match_hud.gd`
- `godot/tools/rerig_character.gd`, `autobuild/rerig_family.mjs`, the rebaked `godot/art/characters/figure_lp_male.gltf` / `figure_lp_casual.gltf` (+ their .bin / import files)
- `godot/tests/match_status_test.gd` (or `family_names_test.gd`, where the lineup title tests already live), `autobuild/test_baseline.json`, `STYLE.md`, `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`

**Done means**
- Table test: for a 4v4 raid 1 (staged) and a later raid, for every member of both families, sampled every 0.05 s through the lineup, progress passes strictly between 0 and 1 during the wide shot (both families) and during the own close shot (own family only); members of a family start at different times; every group (dad, mom, son, daughter) maps to a non-empty gesture. Pin ratcheted.
- The rebake prints a mohawk line for both boys; the game loads the new gltfs (no import errors).
- Full `node autobuild/verify.mjs` ONCE at the end, before committing: healthy; bot match, symmetry and net_smoke unchanged (presentation + art only).
- **Frames: ONE set at the end, at most one redo**, into `autobuild/frames/pt9_4/`: solo 4v4 (`--team-size=4`) `--capture-lineup=1.0,2.8,3.6,4.4` (if the timing change moves the starts, pick times that land mid-gesture for different members). Must show: in the wide shot members of BOTH families mid-gesture, not only dads; in the close shots each of dad, mom, son and daughter caught in its own gesture across the set; both boys' hair as a low chunky uneven strip, not a fin; the boy head icon in the HUD strip matching. Open each with Read and say in PROGRESS.md what it actually shows.

**Do NOT**
- Touch the sim, the lineup camera positions, staging or timing of the shots (`lineup_wide_seconds`, `first_pre_round_seconds`).
- Add faces, expressive or bouncy acting, new animation imports, or any outline (D2).
- Rebake the other members' bodies or change any other hairstyle.
- Sweeps, a new test file, or extra capture sets.
