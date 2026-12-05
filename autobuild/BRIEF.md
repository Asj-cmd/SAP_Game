# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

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
