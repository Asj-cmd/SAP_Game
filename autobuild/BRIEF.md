# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT12-0 — macOS export

REDO (from PT12-3):
REDO: in `results_mid.png` the second dashed rule (the one above the TOTALs) is already drawn under blank paper while only two raid lines have printed. Give each rule row the alpha of the row after it, so a rule appears with the first row under it (`ResultsPanel.state_at` / `print_steps`, `godot/game/greybox/results_panel.gd`).
REDO: in `results_mid.png` the "Another raid" / "Back to the street" buttons already show under the paper while it is still printing. Keep them invisible (modulate alpha 0, still `FOCUS_NONE`) until the stamp has landed, then fade them in with the stats cards. Space still jumps to the finished state, buttons shown.
REDO: in `redo_results_done.png` the Green Family raid and TOTAL lines still read pale sage on the cream paper (the orange ones read fine). Print the row TEXT of every raid / TOTAL line in the charcoal ink and keep the family colour only on the family name word (a second Label or a coloured `[color]` span; your choice). The card titles may stay in the family colour.
These three are presentation only and get NO frames (this task has no capture set): check them with new rows in the existing `match_status_test` table (rule alpha 0 at mid-print, buttons alpha 0 before the stamp and 1 at the end and after Space). Ratchet the baseline. Do them first, as one `PT12-0 (part): PT12-3 REDO ...` commit.

**Approach**
1. Do the three REDOs above, part-commit.
2. Add `[preset.1]` "macOS" to `godot/export_presets.cfg`. Start from Godot's own macOS defaults (copy the key list from an editor-written preset if you know it, else the keys below); `include_filter` / `exclude_filter` / `export_filter` identical to the Windows preset; `export_path="../build/CashGrab-mac.zip"`. Leave `[preset.0]` byte-for-byte as it is.
3. Export once by hand (`--headless --path godot --export-release "macOS" ../build/CashGrab-mac.zip`, through node spawnSync like build.mjs) and read Godot's warnings. If it asks for ETC2/ASTC for arm64, enable it (one `--import` first; the `.import` files that change are expected, commit them).
4. New `autobuild/mac_zip_check.mjs`: a pure-node zip reader (central directory + `zlib.inflateRawSync`, no external unzip) that checks the zip and prints one line per check plus the size in MB. Exported function used by build.mjs; also runnable alone (`node autobuild/mac_zip_check.mjs build/CashGrab-mac.zip`).
5. `autobuild/build.mjs`: after the Windows build and its smoke run (unchanged), if `${process.env.APPDATA}/Godot/export_templates/4.7.1.stable/macos.zip` exists, export the Mac zip and run the check; a failed check fails the build (exit 1). If the template is missing, print `BUILD: Mac skipped (no macOS export template)`, write the download steps in `BLOCKED.md`, exit 0.
6. No `release.mjs` exists: skip step 3 of the plan and say so in PROGRESS.md.
7. Network audit (read, don't rewrite): confirm no code under `godot/net/` or `match_link.gd` reads `OS.get_name()` / platform, and that the only version checks are `LobbyState.VERSION` (7) and `WorldSnapshot.FORMAT` (5), both plain ints. Write what you found in PROGRESS.md.
8. Cross-CPU float test (see Already decided), then measure the snapshot size and set the keyframe interval.
9. `HOW_TO_PLAY.md`: a `### Mac players` subsection right after `### Playing online with a friend` (line ~50), the plan's steps word for word in substance.
10. Run `node autobuild/build.mjs` once (both builds), then the full `node autobuild/verify.mjs` once, tick, PROGRESS, DECISIONS, commit.

**Already decided**
- Preset values: `platform="macOS"`, `runnable=false` (Windows stays the runnable one), `binary_format/architecture="universal"`, `codesign/codesign=1` (built-in, ad-hoc), `notarization/notarization=0`, `application/bundle_identifier="io.cashgrab.game"`, `application/short_version="0.1.0"`, `application/version="0.1.0"`, `application/min_macos_version_x86_64` / `_arm64` left at Godot's defaults, `texture_format/s3tc_bptc=true`, `texture_format/etc2_astc=true`, `display/high_res=true`. No icon (none for Windows either). Name comes from `config/name="Cash Grab"`.
- The rendering method is already `gl_compatibility` project-wide; no per-platform override.
- Zip checks (in `mac_zip_check.mjs`): (a) `CashGrab.app/Contents/Info.plist` exists, has `CFBundleName` containing "Cash Grab" and `CFBundleShortVersionString` 0.1.0; (b) the file `CashGrab.app/Contents/MacOS/<CFBundleExecutable>` exists (accept whatever executable name Godot writes, read it from the plist; the .app folder name follows the zip's base name) and its zip external attributes `>>> 16` have an execute bit (`& 0o111`); (c) it starts with the fat Mach-O magic `0xCAFEBABE` and lists both cputypes `0x01000007` (x86_64) and `0x0100000C` (arm64); (d) ad-hoc signed = `CashGrab.app/Contents/_CodeSignature/CodeResources` exists in the zip AND each slice has an `LC_CODE_SIGNATURE` (0x1D) load command; (e) a `.pck` exists under `Contents/Resources/`. If the .app folder is not named `CashGrab.app`, rename by exporting to a path whose base name is `CashGrab` (the zip name stays `CashGrab-mac.zip`; if Godot names the .app after the zip base, export to `build/CashGrab.zip` and rename the file to `CashGrab-mac.zip` in build.mjs).
- Cross-CPU safety: the guest's confirmed world is a command-lockstep replica (`PredictedSession.confirm` steps it with the host's batches); the only correction is the host keyframe snapshot every `snapshot_interval_ticks` (150 ticks = 5 s, `content/tuning/tuning_def.gd:220`, broadcast in `match_link.gd:310`) and `reconcile()` adopts it unconditionally. Nothing on the guest compares hashes at runtime (net_smoke's hash compare is a same-machine test harness, fine). So the design already meets "host's state always wins"; the test proves it.
- The test: new table rows in the existing `godot/tests/prediction_test.gd` (no new test file). Run a host SimWorld and a guest PredictedSession on the same command batches; at chosen ticks nudge every body's position in the guest's CONFIRMED world by tiny amounts (rows: ±0.001, ±0.01, ±0.1 units, every tick and once), stand-in for different float results; deliver a keyframe (`WorldSnapshot.capture(host)` → `session.reconcile`) at the interval. Check: right after each keyframe the guest's confirmed AND predicted state bytes equal the host's (`WorldSnapshot.capture` equal); between keyframes the largest position error stays under 5 units for the 0.01 row; outcomes (jailed / carrying / score) in the confirmed world equal the host's after every keyframe. Ratchet `autobuild/test_baseline.json`.
- Keyframe interval: measure `WorldSnapshot.capture(...).size()` for a 4v4 world in that test (print it). If ≤ 6 KB, set `snapshot_interval_ticks` to 60 (2 s) so a Mac/Windows drift lives at most 2 s; else keep 150. Log in DECISIONS.md as **REVIEW** either way, with the measured size.
- No presentation smoothing is added: a correction from float drift is sub-centimetre; the existing unconditional rebase stays.
- Log in DECISIONS.md: the preset values (one row), the zip-check method (one row), the keyframe interval (REVIEW), the REDO ink choice for receipt rows (REVIEW).

**Files likely touched**
- `godot/export_presets.cfg`
- `autobuild/build.mjs`, `autobuild/mac_zip_check.mjs` (new)
- `godot/tests/prediction_test.gd`, `autobuild/test_baseline.json`
- `godot/content/tuning/tuning_def.gd` (only if the interval changes)
- `godot/game/greybox/results_panel.gd`, `godot/tests/match_status_test.gd` (REDOs)
- `HOW_TO_PLAY.md`, `PROGRESS.md`, `DECISIONS.md`, `PLAN.md`, `BLOCKED.md` (only if the template is missing)
- `.import` files under `godot/` if ETC2/ASTC gets enabled

**Done means**
- `node autobuild/build.mjs` prints `BUILD: ok <n> MB` for Windows, every Mac zip check passes, and the Mac zip size is printed; `build/CashGrab.exe` still smoke-runs clean.
- `prediction_test` passes with the new rows; `match_status_test` passes with the REDO rows; baselines ratcheted.
- The full `node autobuild/verify.mjs`, run ONCE at the end, ends healthy, including `net_smoke` (ticks agree) and the bot match / tick budget as before.
- HOW_TO_PLAY.md has the "Mac players" section with the right-click → Open, Privacy & Security → Open Anyway steps and where to get Tailscale for Mac.
- PROGRESS.md says: release.mjs skipped (none), what the network audit found, the snapshot size and chosen interval, and that the Mac build has not been run on a Mac (only its zip checked).

**Do NOT**
- Capture frames, shoot the REDOs, run sweeps or probes (no frames for this task).
- Change `[preset.0]`, the Windows build or its smoke run.
- Set up notarization, a Developer ID, or anything needing an Apple account; never upload the builds anywhere (the loop pushes git only).
- Add a runtime hash comparison or disconnect-on-mismatch on the guest; don't rewrite the netcode or prediction.
- Add a platform check to the version handshake or bump `LobbyState.VERSION` / `WorldSnapshot.FORMAT`.
- Touch the sim, bots, collision, content numbers other than `snapshot_interval_ticks`.
- Commit anything under `build/`.
