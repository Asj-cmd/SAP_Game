extends SceneTree
## Writes the shipped bot profiles to content/ai/.
##
##   godot --headless --path godot --script res://tools/write_bot_profiles.gd
##
## Generated rather than hand-written so the .tres and BotProfileDef cannot
## drift apart: a field added to the resource and forgotten here shows up as a
## default, not as a silent absence. Re-run it after changing the defaults.
##
## The files are content once written. Editing them in the inspector is the
## intended way to tune a tier - this exists to create them, not to own them.
##
## PT14-8 (REVIEW): three difficulties. They change how a bot THINKS only -
## reaction, mistakes, what it notices, how the family works together - never
## its speed, reach, carry or the rules (those are TuningDef, shared by all).

const OUT_DIR: String = "res://content/ai"

func _initialize() -> void:
	var written: int = 0
	for profile: BotProfileDef in [_easy(), _medium(), _hard()]:
		var path: String = "%s/bot_profile_%s.tres" % [OUT_DIR, profile.id]
		var failure: Error = ResourceSaver.save(profile, path)
		if failure != OK:
			print("FAILED %s (error %d)" % [path, failure])
			continue
		print("wrote %s" % path)
		written += 1
	print("%d profile(s)" % written)
	quit(0)

## Slow to react, often picks the second-best errand, notices opponents only
## within 12 m and danger only within 6 m, no family plan, and team-mates pile
## onto the same errand (no coordination).
func _easy() -> BotProfileDef:
	var profile: BotProfileDef = BotProfileDef.new()
	profile.id = &"easy"
	profile.display_name = "Easy"
	profile.reaction_delay_seconds = 0.45
	profile.decide_seconds = 0.7
	profile.choice_noise = 900.0
	profile.mistake_rate = 0.25
	profile.vision_radius = 600.0
	profile.perception_radius = 1200.0
	profile.coord_penalty = 0.0
	return profile

## The default opponent: the old Standard numbers, plus a family plan and
## routes that vary. Deliberately competent rather than punishing.
func _medium() -> BotProfileDef:
	var profile: BotProfileDef = BotProfileDef.new()
	profile.id = &"medium"
	profile.display_name = "Medium"
	profile.team_plans = true
	profile.route_variety = 0.25
	return profile

## Quick, sees danger further, plans reviewed more often, one stays by banked
## cash, rescues first, cuts a thief off further ahead, and remembers the rooms
## a player keeps coming in by.
func _hard() -> BotProfileDef:
	var profile: BotProfileDef = BotProfileDef.new()
	profile.id = &"hard"
	profile.display_name = "Hard"
	profile.reaction_delay_seconds = 0.12
	profile.decide_seconds = 0.3
	profile.choice_noise = 150.0
	profile.vision_radius = 1000.0
	profile.team_plans = true
	profile.plan_review_seconds = 3.0
	profile.route_variety = 0.25
	profile.value_rescue = 8000.0
	profile.vault_guard_bonus = 3000.0
	profile.route_memory_bonus = 2000.0
	profile.lead_max_seconds = 1.2
	profile.close_in_radius = 450.0
	return profile
