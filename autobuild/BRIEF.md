# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT7-2 — Low catch clarity

**Approach**
1. Write the test first, in `godot/tests/capture_system_test.gd` (it already has crouch-rule cases): under LOW_CATCH, a standing bot is in seize range of a standing player; on tick N the player's command asks to crouch. Is the player seized on tick N? Read the system order in `sim/core/sim_world.gd` `step()` (about line 400), and when `movement_system.gd` (about line 484) sets `Stance.CROUCHED` compared with when `capture_system.gd` `_low_catch_protects` (about line 95) reads it.
2. If the seize happens on tick N: make the crouch count on the same tick. If movement already runs before capture, the stance is already set and the test passes as is. If capture runs first, have the protect check also treat a body as crouched when its command this tick asks to crouch and it is allowed to (not carrying cash). Do NOT reorder the systems. Only if that cannot be done cleanly, add `low_catch_grace_ticks` to `GameModeDef` (content data, default 3 ticks) instead. Say which in `PROGRESS.md`.
3. HUD: in `match_hud.gd`, a small stance mark near the bottom of the screen while the local player is crouched. Under LOW_CATCH it reads "CROUCHED · PROTECTED" with a small shield shape. Under SNEAK it shows a plain "CROUCHED" mark. Hidden when standing, jailed, or in the lineup, end sequence or results. Read the rule from `GameModeDef.rule_of(mode)` on the confirmed world's mode.
4. Pause Rules page (`pause_menu.gd`): add one line at the top, "Crouch rule: Sneak — ..." or "Crouch rule: Low catch — ...", from the same `GameModeDef.rule_of` plus one words key per rule in `content/words.cfg`. The same words feed the HUD mark, so there is a single source.
5. Table test (the cases in step 1 plus: a crouched captor seizes a crouched target; a carrier cannot crouch, so is seizable; SNEAK leaves seizure unchanged). Ratchet the pin.

**Already decided**
- Prefer "crouch on the same tick" over a grace window: no new tuning number, and deterministic. Log as REVIEW whichever is chosen.
- The HUD words: "CROUCHED · PROTECTED" (LOW_CATCH) and "CROUCHED" (SNEAK), in `words.cfg` keys `stance_protected` and `stance_crouched`. The rule names for the Rules page are `rule_sneak` and `rule_low_catch`. Log the words as REVIEW.
- A protected player who stands up loses the mark that same frame. The mark is presentation only.

**Files likely touched**
`godot/sim/systems/capture_system.gd`, possibly `godot/sim/systems/movement_system.gd`, `godot/content/modes/game_mode_def.gd` (only if the grace route is taken), `godot/game/greybox/match_hud.gd`, `godot/game/greybox/pause_menu.gd`, `godot/content/words.cfg`, `godot/tests/capture_system_test.gd`, plus the verify pins.

**Done means**
- The new table cases pass. The first-tick case gives "not seized" after the fix. Full `node autobuild/verify.mjs` once at the end, before the commit: every suite at its ratcheted pin, symmetry 190/190, bot match deterministic with stalls under budget (the default rule is SNEAK, so the bot match should not move; if it moves, explain why in `PROGRESS.md`), tick budget at most 5 of 600 over at 1v1 and 3v3, net_smoke agrees.
- `PROGRESS.md` says whether the first-tick seizure happened before the fix, and which fix was applied.
- No frames.

**Do NOT**
- Capture frames, run sweeps or bot-balance work, or retune seize range or crouch speed.
- Reorder sim systems or change the LOW_CATCH rule itself (D9 / PT6-5 settled it).
- Add a second copy of the rule text: the HUD, the Rules page and the lobby all read the same source.
- Touch `game/` code from `sim/` or the other way round, beyond reading the mode.
