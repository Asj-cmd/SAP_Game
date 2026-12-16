# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-11: PA-1's frames (autobuild/frames/pa_1/) judged: lineup_1/2, hud_map and
results show the blue/orange pair, the team_b hatch on the HUD bar, Tab map house and receipt chip,
nothing clipped; no REDO. -->
<!-- Planner 2026-12-12: top PROGRESS entry is PA-7 (no frames task): no REDO step. -->
<!-- Planner 2026-12-13: top PROGRESS entry is PT15-3 (no frames task): no REDO step. -->
<!-- Planner 2026-12-13 (2): top PROGRESS entry is PT15-6 (no frames task): no REDO step. -->
<!-- Planner 2026-12-13 (3): top PROGRESS entry is PT15-9. Judged autobuild/frames/pt15_9/closeup_redo.png
and turnaround_dad.png: the bundle reads as a stack of notes with rounded corners, small uneven ledges and a
cream band; the middle and far bundles sit on the carpet with a soft shadow; dad holds it flat above his head
in all four views, band facing front/back, no hand through it. The fanned top notes are barely visible at
this distance, which is fine. No REDO. -->

<!-- Planner 2026-12-13 (4): top PROGRESS entry is PT16-1 (no frames task): no REDO step. Briefed PT16-2..4,
the first three open tasks in file order (PT16-* sit above PT15-11/12 in PLAN.md). -->
<!-- Planner 2026-12-14: top PROGRESS entry is PT16-4. Judged autobuild/frames/pt16_4/connecting.png and
unreachable.png: the backdrop yard (orange family on the path, green dad on the right, fence, van) with the logo
top left; the cream card on the right reads "CONNECTING TO THE HOST...", "Code from the host", the code large,
three dots and a full-width dark Cancel; no under-ground view, no debug text. The unreachable shot is the JOIN A
FEUD card with the code still in the box, the red two-part message over three lines, green Join and Back;
nothing clipped. No REDO. Briefed PT16-5..7. -->
<!-- Planner 2026-12-14 (2): top PROGRESS entry is PT15-12. Judged autobuild/frames/pt15_12/after/room_a_gf_kitchen,
after/room_a_gf_backhall, redo/room_a_up_landing_se, redo/room_a_up_bedroom. Kitchen: Kenney units now in a fine oak
grain, but the worktops are flat navy, the fridge / microwave / hob flat white boxes, the rug a flat sage card with a
cream border. Back hall: oak sideboard fine; the runner rug a flat red card. Landing SE: the display shelves read as
real open oak cubbies with grey baskets (good); two flat-colour rug cards; the Kenney floor plant is a few flat green
blades in a white pot. Bedroom: oak wardrobes and bed frame fine; the duvet and pillows are one flat grey, no weave
visible. Walls, carpet, floors unchanged. Shapes are still Kenney boxes (the worker said no CC0 fit; accepted), but
the flat fabric and worktop surfaces are cheap to fix: REDO items at the top of PT15-13. Briefed PT15-13..15. -->
<!-- Planner 2026-12-14 (3): top PROGRESS entry is PT15-15. Judged autobuild/frames/pt15_15/l1.png and redo/l2,
redo/w1, redo/w2, redo/front_page. L1: the dad on a box, one hand at his mustache, cup by his knee: reads as
thinking or eating, not crying (no second hand, no tears). L2: textured flames and a grey smoke plume read well;
the daughter's stick ends in the flames with nothing visible on it (no noodle). W1: the dad face down on the pile
with arms straight forward and his legs raised off the top layer, shins and feet in the air: reads as a
superhero flying or diving over the pile, not lying on it, and not a money angel (the `angel` clip is
Swim_Fwd_Loop). W2: pool, coping, the daughter with the orange blower and bundles in the air read well; the dad at
the right edge is in the same flying pose; a stray foot at the far left edge. Front page: whole sheet on screen,
masthead, date, two-line headline, W2 photo, pictured line, classifieds, Save picture and Continue; nothing
clipped; fine. REDO items at the top of PT15-16 (only two open tasks left: PT15-16, PT15-17). -->
<!-- Planner 2026-12-15: top PROGRESS entry is PT15-17 (not a PT17 task): no REDO step. Briefed PT17-1..3. -->
<!-- Planner 2026-12-15 (2): top PROGRESS entry is PT17-3. Judged autobuild/frames/pt17_3/a_bedroom, a_bedroom_close,
b_bedroom_close, a_study_close, b_study, a_curtains. Bedrooms: the gilt oval (green family, brown ground) and the
frameless canvas print (orange family, pale ground) read as real family pictures, centred over the safe; gilt /
black-framed landscapes either side read as real. Study: gold cups and the gilt certificate (A), silver cups and
the silver certificate (B) read well. Wrong: (1) a_curtains: the back hall curtains are two flat sage cards with
faint vertical lines on a thin rod: they read as painted boards, the one "fake" dressing the task named that was
left; (2) a_study_close: under the A trophy shelf two square gold tabs hang below the board, reading as stray
yellow cards, not brackets. Minor, cheap: REDO items at the top of PT17-4. Briefed PT17-4..6. -->

## PT17-4 — Winners' jingle

REDO (from PT17-3):
REDO: the back-hall curtains (both houses, `a_curtains` / `b_curtains` in `autobuild/frames/pt17_3/`) are flat sage cards with faint lines on a thin rod. Give each panel real folds: a pleated panel (a zig-zag or sine strip of 8-12 vertical folds, about 4-6 cm deep, slightly wider at the hem), a fabric texture or at least shading from the folds, a gathered top under the rod and rings or a finial at each end. Same footprint, same colour per house, still in the dressing draws (no new material if the existing fabric one works). Code: the curtain builder in `godot/game/art/furniture_dresser.gd` (grep `curtain`).
REDO: under the House A trophy shelf the "brass brackets" show as two square gold tabs hanging below the board (`a_study_close.png`). Make them read as shelf brackets: a thin L or triangular profile tight under the board and against the wall, in the shelf's dark wood or a dull bronze (not the bright cup gold); B keeps its look if its brackets already read (check `b_study_close.png`).
Do these two first, re-bake `house.tres` (dressing entries only), re-shoot ONLY `a_curtains`, `b_curtains`, `a_study_close`, `b_study_close` with `autobuild/frames/pt17_3/shoot.mjs` into `autobuild/frames/pt17_4/redo/`, open them, describe them in PROGRESS.md. At most two redo rounds for these. Then the jingle.

**Approach**
1. Read `godot/tools/make_jingles.gd` and `autobuild/make_jingles.mjs`: how the kazoo, the trombone and `front_page` are synthesised and written, and the level each is set to. Note it overwrites the shipped files.
2. Add a mode to the tool (an argument, e.g. `--only=gfunk`) that writes ONLY the new winners' files, so `jingle_lose.ogg`, `front_page.ogg` and the PT15-16 candidates are not regenerated (they must stay byte-identical: check with `git status` before committing).
3. (a) Synthesised G-funk swagger, 3.5-4.5 s, about 90-96 BPM: a heavy kick/snare pattern with a swung hat, a deep sliding sub bass (sine plus a little saw, gliding between notes), two or three sparse minor-key piano/Rhodes stabs, and a high portamento sine/square lead (the "whistle" synth) with vibrato, ending on one hard hit (kick + bass + stab together) and a short tail. Original melody, written by you; no quoting any known tune or theme.
4. (b) and (c): look for CC0 (first) or CC-BY hip-hop / boom-bap drum or groove loops reachable without a login (OpenGameArt, Poly Haven has none, archive.org CC0 collections; `node autobuild/fetch_url.mjs`). Cut each to 3-5 s in the tool and end it on a hit (stack the tool's own final hit on the loop's downbeat). Credit in `ASSETS.md` (source URL, author, licence). If two tries find nothing usable without a login, make (b) and (c) as two further synthesised variants (different tempo / lead / bass line) and add a not-blocking entry to `BLOCKED.md` naming what was searched.
5. Level-match all three to the shipped kazoo's measured loudness (`godot/tools/decode_audio.gd` or `godot/tools/audio_probe.gd`; `autobuild/jingle_features.mjs`, `autobuild/ogg_info.mjs`): RMS within 1 dB of the kazoo, true peak below -1 dBFS, no clipped samples. Encode with `autobuild/encode_ogg.mjs` as the others are.
6. Copy (a) over `godot/art/audio/music/jingle_winners.ogg` (GameAudio's `win` and `win_scene` entries point at it; no code change). Put all three in `candidates/` as new names; the kazoo itself goes there too as `jingle_winners_kazoo.ogg` so the user can go back.
7. Update the jingle paragraph of `HOW_TO_PLAY.md` (about line 493-503): what ships now, the three new candidates, the kazoo, how to swap. DECISIONS row (REVIEW).

**Already decided**
- Default: (a). Names: `candidates/jingle_winners_gfunk_a.ogg`, `_gfunk_b.ogg`, `_gfunk_c.ogg`, `candidates/jingle_winners_kazoo.ogg`. Losers keep the sad trombone (`jingle_lose.ogg` untouched).
- Length 3-5 s; it must still fit `EndSequence.jingle_between` timing (it plays as the winners' shots start; the shots are being reworked in PT17-5, so do not tie the jingle to shot lengths).
- Mono or stereo as the existing jingles are; same sample rate. Log in DECISIONS.md as REVIEW: the pick of (a), the tempo/key, the sources of (b)/(c), the level target.

**Files likely touched**
`godot/tools/make_jingles.gd`, `autobuild/make_jingles.mjs`, `godot/art/audio/music/jingle_winners.ogg` (+ `.import` if it changes), `godot/art/audio/music/candidates/jingle_winners_gfunk_a.ogg` / `_b` / `_c` / `jingle_winners_kazoo.ogg` (new), `HOW_TO_PLAY.md`, `ASSETS.md`, `DECISIONS.md`, maybe `BLOCKED.md`; for the REDO `godot/game/art/furniture_dresser.gd`, `godot/content/levels/house.tres`.

**Done means**
- Four new files in `candidates/`, `jingle_winners.ogg` = (a); measured RMS of (a), (b), (c) within 1 dB of the kazoo, peaks < -1 dBFS, 0 clipped samples (numbers in PROGRESS.md); `jingle_lose.ogg`, `front_page.ogg` and the six PT15-16 candidates unchanged in `git status`.
- `music_rule_test` and every suite at their pinned counts; full `node autobuild/verify.mjs` once at the end, healthy (render rows for rooms within budget after the REDO).
- Frames: only the REDO set above (four views: curtains read as pleated fabric on a rod with rings; the A shelf has slim brackets, no gold tabs). No frames for the audio; you cannot hear, so describe the waveform/feature numbers instead.

**Do NOT**
- Quote or imitate any real song, game theme or recognisable riff; no samples from commercial records; no CC-NC/ND or "royalty free" loops of unclear licence.
- Overwrite or delete the PT15-16 candidates, the trombone or `front_page.ogg`.
- Touch `EndSequence` / `EndSet` timing or GameAudio routing (PT17-5/6 own those).
- Bot, sim, collision or other dressing work beyond the two REDO items.

## PT17-5 — Ending shots

**Approach**
1. Read `godot/game/match/end_sequence.gd` (SHOTS about line 87, WIN_AT 5, PAGE_AT 10, SKIP_AFTER 3), `end_set.gd` (roles lines 50-51, `pose_at`, `footprints`, the cannon about line 334, JOG_STRIDE line 108, BUNDLE_SIZE line 181), `end_flow.gd` (casting, `_end_attach_at`, the cannon about line 349) and `figure_animator.gd` (stride rule about lines 15, 114, 160).
2. Write `autobuild/ENDING_STORYBOARD.md` first: the five shots, each with the camera, who is in it, the gag in one line, the props, and the drop rule for small families (below).
3. Stride rule first: one static function (e.g. `FigureAnimator.rate_for(clip_stride, ground_speed, figure_scale)`) used by matches and by `end_set.gd`'s jog/feed rates (line 495 and 883 today), and by any menu backdrop / lobby walker if one walks (grep found only these two files today). Fix the mom's slow-motion run by passing her real ground speed through it.
4. Rebuild SHOTS to 5 shots: L-A 0-3, L-B 3-6, W-A 6-9, W-B 9-12, PHOTO 12-13; PAGE_AT 13 (PT17-6 adds the spin-in after it); SKIP_AFTER stays 3. Move WIN_AT to 6 and keep every dependent constant (`WIN_SCENE`, `jingle_between`) derived from them.
5. New roles replacing the old ones: SQUALOR `noodle_sob` (dad, kerb, crying pose with both hands on the face, noodle cup), `yard_sale` (mom behind a table with TV, lamp and price tags; a tag on dad "DAD - OFFERS"), `toast_noodle` (son, bin fire, one noodle on a stick), `piggy_shake` (daughter shakes an upside-down piggy bank, one coin falls on a fixed time). LUXURY `money_angel` (dad on his BACK on the pile, arms and legs sweeping; not the Swim clip face-down), `fan_dance` (mom fanning with a fan of notes, a small side-step sway), `blower_fence` (son blows notes over the fence toward the losers' yard), `tub_lounge` (daughter reclined in the gold bathtub full of bundles, sunglasses). Remove `cash_cannon`, `victory_laps`, `skim`, `slump`, `sulk` and the pool throw.
6. PHOTO shot: the four winners in a row in front of their house facing the camera, each holding a fan of notes; at a fixed time (e.g. 12.6 s) a white flash (a full-screen ColorRect fading over ~0.15 s) and a shutter sound through GameAudio; grab the photo on that frame for the front page (replace the W2 grab in `end_sequence.gd` about line 394). The camera is a free shot camera; no new camera prop needed.
7. Props: Kenney CC0 first (`godot/art/props/kenney/` has `table.glb`, `table_lamp.glb`, `bathtub.glb`; look for a TV, a piggy bank or a pot in the Kenney Furniture / Food kits already fetched, `autobuild/fetch_kenney.mjs`), price tags as small textured quads with Label3D-free baked text (a tiny tag texture drawn by a tool, or `Label3D` if the budget allows), sunglasses as two dark boxes on the blank face. Record new assets in `ASSETS.md`.
8. Make `autobuild/slice/ending_board.png`: one frame per shot for Green winning and Orange winning at 2v2, 3v3, 4v4 (use `--solo --capture-screen=end --capture-end-at=<t>` and `--team-size`, then `compose_sheet`), rows = cases, columns = shots.

**Already decided**
- Shot length 3 s each for the four gag shots, 1 s photo, page at 13 s; all positions stay pure functions of scene time (D2 log PT13-5).
- Drop rule (write it in the storyboard): the ending shows the family's match roster (the members `ArtTheme.member_for` gives for seats 0..team_size-1; 4v4 has the fourth as the 4th member or a repeat per that function). Shot A of each family holds its two adults' gags, shot B its two kids'. A member who is not in the roster drops out with their gag; the one left in that shot is centred. If a shot has nobody left (e.g. 2v2 if the roster is dad + mom), the shot is dropped and the others keep 3 s each (page earlier, PAGE_AT derived from the shot list). The photo always shows the winners' roster. Log it REVIEW.
- Kid Swap: follow `ArtTheme.member_for` (PT15-2); the gag belongs to the slot (dad, mom, son, daughter), not to the body.
- The pile for the money angel: figure lies ON its back on top of `pile_height`; feet touch the pile (no floating; PT17-2 saw the dad float).
- Log in DECISIONS.md as REVIEW: the new shot timing, the roles list, the stride rule, the drop rule, the flash look.

**Files likely touched**
`godot/game/match/end_sequence.gd`, `end_set.gd`, `end_flow.gd`, `godot/game/art/figure_animator.gd`, `godot/game/audio/game_audio.gd` (shutter entry), `godot/art/audio/sfx/shutter.ogg` (new, made by a tool or CC0), `godot/tests/match_status_test.gd` (its EndSet/EndSequence cases need the new shot table; add the stride-rule cases there, table-driven), `autobuild/test_baseline.json` (raise counts), `autobuild/ENDING_STORYBOARD.md` (new), `autobuild/slice/ending_board.png` (new), `ASSETS.md`, `DECISIONS.md`.

**Done means**
- `match_status_test` updated for 5 shots / new roles and the stride rule (rate equals ground speed / (stride x scale) for walk and jog, matches and ending), baseline raised; every other suite at its count; full `node autobuild/verify.mjs` once at the end, healthy.
- Capture set (ONE, at the end, `autobuild/frames/pt17_5/`): Green winning and Orange winning at 3v3, one frame mid-shot for each of L-A, L-B, W-A, W-B and the photo frame (10 frames), plus the storyboard sheet covering 2v2 and 4v4. Each must show: both members of the shot, the gag readable in a still (tears pose + noodle cup; table with tagged TV/lamp and "DAD - OFFERS" legible; one noodle over the bin fire; upside-down piggy with a coin in the air; dad face-up on the pile; mom with a fan of notes; notes in the air over the fence; daughter in the tub with sunglasses; four winners lined up with fans), no clipping through props, nobody floating, feet not sliding (check the mom's run in two frames 0.2 s apart). Two redo rounds at most.

**Do NOT**
- Keep the cash cannon or throw cash into the pool.
- Add particles, confetti, toon outlines or expressive faces (D2: blank faces; acting by body only, end sequence only).
- Change anything in `sim/`, collision, or the match's own movement speeds; the stride rule changes playback only.
- Build the newspaper spin-in / stamp (PT17-6) or polish the receipt.
- Copy a known film or game's ending gags; these are the ones the plan lists.

## PT17-6 — Newspaper finish

**Approach**
1. Read `godot/game/match/front_page.gd` (`open` line 203, `_layout` 231, `layout_for` 270, `paper_size` 284, `save_picture` 326, `picture_folder` 318) and how `end_sequence.gd` opens it (PAGE_AT, the photo grab, `page_done`).
2. Build the sheet's content once into its own `SubViewport` (sheet-sized, at least 2048 px wide), shown on screen as a `TextureRect` inside `_layout`'s rect. The same viewport serves the screen and "Save picture", so the saved PNG is the full-resolution page.
3. Spin-in: over 1.0 s the sheet's TextureRect goes from scale 0.08 and +720 deg rotation to scale 1 and `TILT_DEG`, ease-out; a whoosh on start. The placement at the end is still `layout_for` (PT17-1 rules: buttons on screen, Space/Enter, 30 s limit), with the paper at 0.85 of the view height (change `PAPER_HEIGHT_SHARE` to 0.85).
4. Stamp: 0.25 s after the landing a red "RICH!" rubber stamp (rotated ~-12 deg, distressed edges from a small noise mask, about 30% of the sheet's width) drops from scale 1.6 to 1.0 in 0.12 s over the photo's upper corner, a stamp sound, and a 0.15 s shake of the sheet (±6 px). The stamp is drawn into the SubViewport too, so the saved picture has it.
5. Content: headline = winners' caption, photo = PT17-5's photo-shot frame at full resolution (grab it from the main viewport at that frame; do not downscale before the page), the "Pictured:" line (`pictured_line`, names from `end_flow.gd` about line 160), Classifieds gets a small losers-on-the-kerb photo (grab one more frame during L-A, PT17-5's first shot) and the losers' caption. Words from `godot/content/words.cfg`. Original masthead name (keep the current one if it is already original).
6. "Save picture" writes the SubViewport's image (>= 2048 px wide) to `picture_folder()`, then shows the full path on the page's side and an "Open folder" button (`OS.shell_show_in_file_manager`). "Continue" goes to the receipt as now.
7. Sounds: `whoosh` and `stamp` entries in `GameAudio` (`game_audio.gd` table about line 86-99), class `fixed`, made by `godot/tools/make_jingles.gd` style synthesis or CC0 (credit in `ASSETS.md`).

**Already decided**
- Paper height share 0.85; spin 1.0 s, 2 full turns + tilt, ease-out; stamp text "RICH!", red (about 0.78, 0.1, 0.08) with 85% opacity and a worn mask; stamp lands at 1.25 s after the page opens.
- Save size: 2400 px wide (aspect from `PAPER_ASPECT`), PNG; file name from `picture_name`.
- The 30 s limit and `page_done` count from when the page opens (start of the spin), unchanged.
- Log as REVIEW: the spin, the stamp look and wording, the 0.85 share, the save size.

**Files likely touched**
`godot/game/match/front_page.gd`, `godot/game/match/end_sequence.gd`, `godot/game/match/end_flow.gd`, `godot/game/audio/game_audio.gd`, `godot/content/words.cfg`, `godot/art/audio/sfx/whoosh.ogg` and `stamp.ogg` (new), `godot/tools/make_jingles.gd` (if the sounds are synthesised there; add a mode that writes only them), `godot/tests/match_status_test.gd` (only if `layout_for` numbers change with the 0.85 share), `autobuild/test_baseline.json`, `ASSETS.md`, `DECISIONS.md`.

**Done means**
- `match_status_test`'s `layout_for` cases still pass at all four sizes x scale 1/2 (update the 0.88 expectation to 0.85); every suite at its count; full `node autobuild/verify.mjs` once at the end, healthy.
- The saved PNG is >= 2048 px wide (print its size in PROGRESS.md).
- Capture set (ONE, at the end, `autobuild/frames/pt17_6/`): the page landed with the stamp at 1366x768 windowed, 1920x1080 fullscreen and `--ui-scale=2` (`--solo --capture-screen=end --capture-end-at=<page open + 2 s>`, `--capture-go-fullscreen` for the switch case), one mid-spin frame (~0.5 s in: small, rotated sheet), and the saved PNG opened with Read. Each must show: whole sheet on screen at ~85% height, the photo large and sharp (faces/figures crisp, not a blurry upscale), "RICH!" stamp legible over the photo corner, Pictured line, Classifieds with the losers' small photo and caption, Save picture and Continue on screen; after a save, the path line and "Open folder" visible and not clipped. Two redo rounds at most.

**Do NOT**
- Use a real newspaper's name, masthead or typeface look; no "$".
- Grab the screen for the saved picture (the old crop path).
- Break PT17-1's rules (buttons off-screen, Space/Enter, 30 s) or set anchors after the node is in the tree without `_and_offsets_` (memory: anchors preset in tree).
- Rework the shots (PT17-5) or the receipt; no new test files.
