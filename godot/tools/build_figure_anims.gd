extends SceneTree
## Builds the figures' one animation set (P2-2): `res://art/characters/figure_anims.res`,
## an AnimationLibrary for the baked figure rig, from the Quaternius Universal
## Animation Library (CC0, D10; same rig as the bodies).
##
##   node autobuild/run_tool.mjs build_figure_anims [-- --src=<UAL1_Standard.glb>] [--figure=res://….gltf] [--list]
##
## Reads the library at RUNTIME (GLTFDocument), so the 7.6 MB .glb never has to
## be in the project; it stays in the gitignored autobuild/Incoming/x/ (D10).
##
## What goes into every clip, and why:
##  - ROTATION tracks for the body's 21 big bones (pelvis, spine, neck, head,
##    arms, legs). Rotations apply as they are: the bake (autobuild/figure_bake.mjs)
##    put this library's own idle rotations into the bodies' rest pose, so the two
##    rigs agree. Fingers keep the rest pose (stiff hands, D2), leaf bones are
##    skipped.
##  - ONE position track, the pelvis, as a CHANGE from the library's idle frame 0
##    scaled by figure leg length / library leg length (the bodies' legs are ~7 %
##    longer), so a crouch drops the hips far enough for these legs. Every other
##    bone keeps the body's own bone lengths.
##  - NO scale tracks: the theme's "slightly off" nudges and the family's sizes
##    are bone POSE scales (ArtTheme.shape_figure) and must survive playback.
##  - Clips the sim moves vertically (jumps) may dip the pelvis but never raise
##    it: the sim owns the body's height (`no_lift`).
##  - Arm poses that are not in the library (cash held overhead like a brick,
##    the two-handed push of a throw) are solved by
##    two-bone IK on the figure's own rest skeleton, stored as local rotations of
##    clavicle-relative arm bones, so they ride the torso of whatever clip they
##    are laid over.
##  - Metadata per locomotion clip: `stride_speed`, the speed (model units / s,
##    i.e. cm at the model's natural size, BEFORE ArtTheme.shape_figure scales it)
##    at which the feet do not slide, measured from the library's root-motion
##    copy. The driver (P2-3) sets playback speed = body speed / (stride_speed ×
##    figure scale).
##
## The table CLIPS is the whole set. Names are what the driver plays.

const FPS: float = 30.0
const OUT: String = "res://art/characters/figure_anims.res"
## The body whose skeleton the clips are built against (pelvis rest height, leg
## ratio, IK arm poses). P2-1b: the re-rigged low-poly man; `--figure=` to change.
const FIGURE: String = "res://art/characters/figure_lp_male.gltf"
const SRC_DIR: String = "../autobuild/Incoming/x/Universal Animation Library[Standard]/Unreal-Godot/"
const SRC_FILE: String = "UAL1_Standard.glb"
const RM_FILE: String = "UAL1_Standard_RM.glb"

const BONES: Array[String] = [
	"pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head",
	"clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
	"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r",
	"thigh_l", "calf_l", "foot_l", "ball_l",
	"thigh_r", "calf_r", "foot_r", "ball_r",
]
const LEG_BONES: Array[String] = [
	"thigh_l", "calf_l", "foot_l", "ball_l", "thigh_r", "calf_r", "foot_r", "ball_r",
]
const ARM_BONES: Array[String] = [
	"clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
	"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r",
]

## One row per clip.
##   src      library clip; from/to trim it (seconds; to < 0 = its end)
##   still    true = one key at `from` (D9: standing still is fully motionless)
##   loop     loops
##   arms     "" (the clip's own), a pose name from _arm_poses, or keys
##            [[t, pose], ...] (seconds from the clip's start; "clip" = its own),
##   speed    plays the library clip this much slower or faster (loops)
##   lean     a key of LEANS: the spine, neck and head bent forward
##   carry    also emit "carry_<name>" with the arms in the carry pose
##            (`carry_arms` names another pose, e.g. carry_crouch)
##   no_lift  the pelvis may dip, never rise (the sim moves the body up)
##   legs     keys [[t, pose], ...] like `arms`, for the leg bones (thigh down)
const CLIPS: Array[Dictionary] = [
	{"name": "idle", "src": "Idle_Loop", "still": true, "carry": true},
	{"name": "walk", "src": "Walk_Formal_Loop", "loop": true, "carry": true},
	{"name": "walk_loose", "src": "Walk_Loop", "loop": true},
	{"name": "jog", "src": "Jog_Fwd_Loop", "loop": true, "carry": true},
	# No carry_sprint: the sprint's lean tips overhead arms forward.
	{"name": "sprint", "src": "Sprint_Loop", "loop": true},
	# Crouch: the library holds its hands up by the face, a sneak (acting, D2);
	# here the arms hang stiff ("rest" = the idle arms, riding the bent torso).
	{"name": "crouch_idle", "src": "Crouch_Idle_Loop", "still": true, "arms": "rest", "carry": true, "carry_arms": "carry_crouch"},
	{"name": "crouch_walk", "src": "Crouch_Fwd_Loop", "loop": true, "arms": "rest", "carry": true, "carry_arms": "carry_crouch"},
	# Jump, made deadpan (D2/D9): the library's is a superhero leap (a wind-up
	# crouch the instant sim jump would not wait for, one arm flung up, a deep
	# landing squat). Kept: lift-off to tuck, ONE held air pose, and the second
	# half of the landing (a shallow dip back to standing); arms stiff throughout.
	{"name": "jump_start", "src": "Jump_Start", "from": 0.27, "to": 0.6, "no_lift": true, "arms": "rest", "carry": true},
	{"name": "jump_air", "src": "Jump_Start", "from": 0.6, "still": true, "no_lift": true, "arms": "rest", "carry": true},
	{"name": "jump_land", "src": "Jump_Land", "from": 0.75, "to": -1.0, "no_lift": true, "arms": "rest", "carry": true},
	{"name": "grab", "src": "PickUp_Table"},
	{"name": "interact", "src": "Interact"},
	{"name": "throw", "src": "Idle_Loop", "still_body": true, "to": 0.9,
		"arms": [[0.0, "carry"], [0.12, "throw_back"], [0.3, "throw_push"], [0.5, "throw_push"], [0.9, "rest"]]},
	{"name": "arms_carry", "src": "Idle_Loop", "still": true, "arms": "carry", "arms_only": true},
	# PT7-5: the end sequence's seat fitting (EndSet.dress_role measures a body
	# in it). Sitting_Idle_Loop has NO pelvis rotation track (the library's
	# rest holds it), so the old IDENTITY fallback tipped the body over, legs in
	# the air (PT6-11). `rest_fill`: a missing track takes the library's rest.
	{"name": "sit", "src": "Sitting_Idle_Loop", "loop": true, "rest_fill": true},
	# PT13-5: the end sequence only (EndSet.clip_for), never in a match. Library
	# clips as authored wherever one fits (jog, crouch, swim, chat); arms that
	# hold something are IK poses solved in _end_poses, held, or keyed between
	# held poses (smoothstep), never a sine.
	# Losers' dad on his box (PT18-3; PT19-5: both hands held just in front of his
	# face, his noodle cup on the lawn beside him); a sob is two quick heaves
	# of the shoulders and a pause, twice a loop (it was a steady jerk every
	# 0.2 s with both hands on his face: it read as washing his face). 3.0 s a loop.
	{"name": "noodle_sob", "src": "Sitting_Idle_Loop", "loop": true, "rest_fill": true, "lean": "sob",
		"speed": 0.5556, "arms": [[0.0, "sob"], [0.12, "sob_up"], [0.27, "sob"], [0.4, "sob_up"], [0.58, "sob"],
			[1.5, "sob"], [1.62, "sob_up"], [1.77, "sob"], [1.9, "sob_up"], [2.08, "sob"], [3.0, "sob"]]},
	# Losers' mom selling the sofa to a car: the library's standing chat, the
	# right arm held out to the car, palm up (the left arm keeps the clip's).
	{"name": "pitch", "src": "Idle_Talking_Loop", "loop": true, "arms": "pitch"},
	# Losers' daughter toasting one noodle on a stick over the bin fire.
	{"name": "toast", "src": "Idle_Loop", "loop": true, "lean": "toast", "arms": "toast"},
	# Losers' son riding the SOLD board down the road: the game's crouch, arms
	# hanging (the board and he move by EndSet.pose_at).
	{"name": "sledge", "src": "Crouch_Idle_Loop", "loop": true, "arms": "rest"},
	# Winners' dad on the cash pile, the money angel (PT15-16 REDO; was the
	# library's front crawl face down, which read as flying): the standing idle
	# body with the arms swept in its own plane from the sides to over the head
	# and back, and the legs opening and closing with them, like a snow angel.
	# EndSet lays the body on its back (front up), so the sweep slides along the pile.
	# PT18-5 (PT18-4 REDO): his head turned 35 to his right, which faces W-A's
	# camera, so his big shades are seen on his face, not edge-on like a visor.
	{"name": "angel", "src": "Idle_Loop", "loop": true, "still_body": true, "to": 1.6, "lean": "angel",
		"head": [[0.0, 35.0, 0.0], [1.6, 35.0, 0.0]],
		"arms": [[0.0, "angel_down"], [0.4, "angel_mid"], [0.8, "angel_up"], [1.2, "angel_mid"], [1.6, "angel_down"]],
		"legs": [[0.0, "angel_legs_in"], [0.8, "angel_legs_out"], [1.6, "angel_legs_in"]]},
	# Winners' mom jogging laps round the pool: a stack on the left palm, the
	# right hand flinging a bundle out to the side twice a stride (feeding birds).
	{"name": "feed", "src": "Jog_Fwd_Loop", "loop": true, "arms": [[0.0, "feed_hold"], [0.2, "feed_fling"],
		[0.467, "feed_hold"], [0.667, "feed_fling"], [0.933, "feed_hold"]]},
	# PT18-4: the winners' son makes it rain (EndSet.flyers; replaces PT17-5's gadget):
	# standing, a bundle on his left palm in front of his chest, his right hand
	# peeling a note off it and flicking it up and out, twice a 0.6 s loop (the
	# notes leave at EndSet.RAIN_FIRST + k * RAIN_EVERY: 0.12, 0.42, ...).
	# PT19-6: the flick goes OUT to his right at chest height (the wrist snapping
	# the fingers out), not up past his shoulder: the notes flutter down to a
	# pile at his feet.
	{"name": "make_rain", "src": "Idle_Loop", "loop": true, "still_body": true, "to": 0.6,
		"arms": [[0.0, "rain_hold"], [0.12, "rain_flick"], [0.3, "rain_hold"], [0.42, "rain_flick"], [0.6, "rain_hold"]]},
	# PT17-5, the ending's new gags (EndSet.clip_for). The winners' mom: the
	# library's dance slowed to a small smug sway, her right hand fanning her face
	# with a fan of notes (the left arm keeps the dance's own).
	{"name": "fan_dance", "src": "Dance_Loop", "loop": true, "speed": 0.6,
		"arms": [[0.0, "fan_a"], [0.208, "fan_b"], [0.417, "fan_a"], [0.625, "fan_b"], [0.833, "fan_a"],
			[1.042, "fan_b"], [1.25, "fan_a"], [1.458, "fan_b"], [1.667, "fan_a"]]},
	# The losers' daughter: an upside-down piggy bank held in both hands, shaken
	# hard (up / down every 0.15 s).
	# PT18-3: held out in front of her chest, her head bowed to it (LEANS "piggy").
	{"name": "piggy", "src": "Idle_Loop", "loop": true, "still_body": true, "to": 1.2, "lean": "piggy",
		"arms": [[0.0, "piggy_up"], [0.15, "piggy_down"], [0.3, "piggy_up"], [0.45, "piggy_down"],
			[0.6, "piggy_up"], [0.75, "piggy_down"], [0.9, "piggy_up"], [1.05, "piggy_down"], [1.2, "piggy_up"]]},
	# The winners' daughter in the gold tub: seated (EndSet tips her back), both
	# hands behind her head, elbows out. (Unused since PT19-6; kept for the set.)
	{"name": "lounge", "src": "Sitting_Idle_Loop", "loop": true, "rest_fill": true, "arms": "lounge"},
	# PT19-6: the winners' daughter on her cash throne: the sitting body held
	# still, her right leg crossed over her left knee, her left hand on her lap,
	# her right hand fanning her face with a fan of notes (the mom's rhythm).
	{"name": "sit_cross", "src": "Sitting_Idle_Loop", "loop": true, "rest_fill": true, "still_body": true,
		"to": 1.667, "legs": "cross_legs",
		"arms": [[0.0, "throne_fan_a"], [0.208, "throne_fan_b"], [0.417, "throne_fan_a"], [0.625, "throne_fan_b"],
			[0.833, "throne_fan_a"], [1.042, "throne_fan_b"], [1.25, "throne_fan_a"], [1.458, "throne_fan_b"],
			[1.667, "throne_fan_a"]]},
	# PT18-4 (REVIEW): the family photo, one swagger pose per member
	# (EndSet.PHOTO_ROLES): the dad's hands on his hips (his chains and watch on
	# show), the mom's fan of notes held high (left hand on her hip), the
	# daughter's arms crossed, the son's fan at his chest and his left hand out,
	# palm up, presenting the cash pyramid beside him.
	{"name": "photo_hips", "src": "Idle_Loop", "loop": true, "arms": "photo_hips"},
	{"name": "photo_fan", "src": "Idle_Loop", "loop": true, "arms": "photo_fan"},
	{"name": "photo_cross", "src": "Idle_Loop", "loop": true, "arms": "photo_cross"},
	{"name": "photo_present", "src": "Idle_Loop", "loop": true, "arms": "photo_present"},
	# Winners' son skimming bundles across the pool: a sidearm throw every 1.2 s
	# (EndSet.SKIM_EVERY; the bundle leaves the hand at EndSet.SKIM_RELEASE).
	{"name": "skim", "src": "Idle_Loop", "loop": true, "still_body": true, "to": 1.2, "lean": "skim",
		"arms": [[0.0, "skim_hold"], [0.3, "skim_back"], [0.48, "skim_release"], [0.75, "skim_release"],
			[1.2, "skim_hold"]]},
	# PT15-8: the four emotes, played arms-only over whatever the body stands in
	# (FigureAnimator's one-shot). The library has no clap, shrug, point or hand
	# rub, so each is keyed between held IK poses (_emote_poses), like `throw`.
	# Lengths = EmoteCommand.DURATION_TICKS / 30. Stiff and slow (D2).
	# Slow clap: three claps, hands meeting at 0.5, 1.0 and 1.5 s.
	{"name": "emote_clap", "src": "Idle_Loop", "still_body": true, "to": 1.8,
		"arms": [[0.0, "rest"], [0.3, "clap_open"], [0.5, "clap_shut"], [0.75, "clap_open"], [1.0, "clap_shut"],
			[1.25, "clap_open"], [1.5, "clap_shut"], [1.8, "rest"]]},
	# Shrug: palms up at the sides, shoulders up, held, back down.
	{"name": "emote_shrug", "src": "Idle_Loop", "still_body": true, "to": 1.2,
		"arms": [[0.0, "rest"], [0.3, "shrug"], [0.85, "shrug"], [1.2, "rest"]]},
	# Point: the right arm straight out ahead at shoulder height, palm down.
	{"name": "emote_point", "src": "Idle_Loop", "still_body": true, "to": 1.2,
		"arms": [[0.0, "rest"], [0.25, "point"], [0.95, "point"], [1.2, "rest"]]},
	# Money rub: both hands together at the chest, rubbed up and down.
	{"name": "emote_rub", "src": "Idle_Loop", "still_body": true, "to": 1.5,
		"arms": [[0.0, "rest"], [0.25, "rub_a"], [0.45, "rub_b"], [0.65, "rub_a"], [0.85, "rub_b"],
			[1.05, "rub_a"], [1.25, "rub_b"], [1.5, "rest"]]},
	# PT18-5 (REVIEW): the lineup's taunts (FamilyLineup.TAUNTS), raid 1 only,
	# played by progress (never looped by the player). Each is 1.8 s
	# (FamilyLineup.TAUNT_TIME) on the still idle body, from and back to the
	# lineup's held pose ("held": the idle's own arms; the head level), big arm
	# moves that read at the wide shot's distance; faces stay blank (D2).
	# `head` keys: [t, degrees turned to his right, degrees chin down].
	# I'm watching you: the right hand's tip to the eyes, then the arm straight
	# out at the other family.
	{"name": "taunt_watch", "src": "Idle_Loop", "still_body": true, "to": 1.8,
		"arms": [[0.0, "held"], [0.3, "watch_eyes"], [0.75, "watch_eyes"], [1.0, "watch_point"], [1.5, "watch_point"],
			[1.8, "held"]],
		"head": [[0.0, 0.0, 0.0], [0.85, 0.0, 0.0], [1.0, 0.0, 8.0], [1.5, 0.0, 8.0], [1.8, 0.0, 0.0]]},
	# A slow mocking clap, three beats, chin up.
	{"name": "taunt_clap", "src": "Idle_Loop", "still_body": true, "to": 1.8,
		"arms": [[0.0, "held"], [0.3, "tclap_open"], [0.5, "tclap_shut"], [0.75, "tclap_open"], [0.95, "tclap_shut"],
			[1.2, "tclap_open"], [1.4, "tclap_shut"], [1.8, "held"]],
		"head": [[0.0, 0.0, 0.0], [0.3, 0.0, -10.0], [1.4, 0.0, -10.0], [1.8, 0.0, 0.0]]},
	# Arms crossed, the head shaken slowly, no.
	{"name": "taunt_head_shake", "src": "Idle_Loop", "still_body": true, "to": 1.8,
		"arms": [[0.0, "held"], [0.35, "photo_cross"], [1.45, "photo_cross"], [1.8, "held"]],
		"head": [[0.0, 0.0, 0.0], [0.35, 0.0, 0.0], [0.55, 30.0, 0.0], [0.8, -30.0, 0.0], [1.05, 30.0, 0.0],
			[1.3, -30.0, 0.0], [1.5, 0.0, 0.0], [1.8, 0.0, 0.0]]},
	# Dusting off the right shoulder with the left hand, eyes on it, then a look
	# back at the other family, chin up.
	{"name": "taunt_dust", "src": "Idle_Loop", "still_body": true, "to": 1.8,
		"arms": [[0.0, "held"], [0.35, "dust_on"], [0.55, "dust_off"], [0.75, "dust_on"], [0.95, "dust_off"],
			[1.15, "dust_on"], [1.35, "dust_off"], [1.8, "held"]],
		"head": [[0.0, 0.0, 0.0], [0.3, 30.0, 14.0], [1.2, 30.0, 14.0], [1.45, 0.0, -8.0], [1.8, 0.0, 0.0]]},
	# The finger wag: the right forearm up in front of the shoulder, the hand
	# swung side to side, no, no, no.
	{"name": "taunt_wag", "src": "Idle_Loop", "still_body": true, "to": 1.8,
		"arms": [[0.0, "held"], [0.3, "wag_a"], [0.48, "wag_b"], [0.66, "wag_a"], [0.84, "wag_b"], [1.02, "wag_a"],
			[1.2, "wag_b"], [1.4, "wag_a"], [1.8, "held"]]},
	# Come here: the right arm out to them, palm up, the forearm curled in twice.
	{"name": "taunt_beckon", "src": "Idle_Loop", "still_body": true, "to": 1.8,
		"arms": [[0.0, "held"], [0.3, "beckon_out"], [0.55, "beckon_in"], [0.8, "beckon_out"], [1.05, "beckon_in"],
			[1.3, "beckon_out"], [1.8, "held"]],
		"head": [[0.0, 0.0, 0.0], [0.3, 0.0, -6.0], [1.3, 0.0, -6.0], [1.8, 0.0, 0.0]]},
	# A double biceps flex, pumped twice (shoulders up).
	{"name": "taunt_flex", "src": "Idle_Loop", "still_body": true, "to": 1.8,
		"arms": [[0.0, "held"], [0.4, "flex"], [0.6, "flex_pump"], [0.8, "flex"], [1.0, "flex_pump"], [1.2, "flex"],
			[1.45, "flex"], [1.8, "held"]],
		"head": [[0.0, 0.0, 0.0], [0.4, 0.0, -8.0], [1.45, 0.0, -8.0], [1.8, 0.0, 0.0]]},
	# A fake yawn: both arms stretched up, head back, then the right hand at the
	# mouth. Bored of them.
	{"name": "taunt_yawn", "src": "Idle_Loop", "still_body": true, "to": 1.8,
		"arms": [[0.0, "held"], [0.5, "yawn_up"], [0.95, "yawn_up"], [1.25, "yawn_mouth"], [1.5, "yawn_mouth"],
			[1.8, "held"]],
		"head": [[0.0, 0.0, 0.0], [0.5, 0.0, -20.0], [0.95, 0.0, -20.0], [1.25, 0.0, -4.0], [1.5, 0.0, -4.0],
			[1.8, 0.0, 0.0]]},
]

## PT11-4: a bend forward at the waist and neck for the end-sequence clips:
## [total degrees (spread over the spine, neck and head by LEAN_SHARES), breath
## degrees (a sine on top), breaths per clip, extra head degrees]. The arm poses
## for these bodies are solved on the body bent this way.
const LEANS: Dictionary[String, Array] = {
	# PT18-3: bowed lower (was 16 + 14), into his hand.
	"sob": [8.0, 0.0, 1.0, 34.0],
	"toast": [6.0, 0.0, 1.0, 12.0],
	# PT18-3: the losers' daughter looks down at the piggy bank she holds out.
	"piggy": [4.0, 0.0, 1.0, 14.0],
	"skim": [12.0, 0.0, 1.0, 0.0],
	# PT15-16: the idle leans forward; lying on his back, this straightens it.
	# PT18-5 (PT18-4 REDO): the head brought forward 25 (chin down), so lying on
	# his back his face looks up at the sky and the big shades lie flat on it (his
	# head was tipped back, the shades stood up off it like a raised visor). At 40
	# his chin went 9.9 cm into his gold chains (clip audit).
	"angel": [-25.0, 0.0, 1.0, 25.0],
}
## PT15-16 REDO: the money angel's arms, degrees out from hanging at the sides
## (down / up), and how far behind the pelvis joint each hand goes (a share of
## the arm's reach), so the lying arm rests on the pile, not over or in it.
## PT19-5: the sobbing dad (see _end_poses). Shoulders rolled forward this much,
## and each wrist's place in the HEAD's own frame (skeleton units, from the Head
## joint: forward out of the face, up the face, out to the hand's side), so the
## palms stand 3-5 cm in front of the face, fingers up, side by side. Measured
## on the drawn dad (end_pose_probe --face-gap --face-profile, head frame, cm;
## the drawn dad is ~1.15x this skeleton): his face's front is at 20-24 from 2
## to 22 up, midline x -1.5; each hand's middle sits a few cm outward of its
## wrist, so the sides differ.
const SOB_PROTRACT: float = 20.0
const SOB_FACE: Dictionary[String, Vector3] = {"l": Vector3(0.271, 0.115, 0.02), "r": Vector3(0.285, 0.115, 0.0)}
const ANGEL_DOWN: float = 18.0
const ANGEL_MID: float = 90.0
const ANGEL_UP: float = 150.0
## Per pose and side: measured on the drawn dad (tools/end_pose_probe.gd), the
## theme's bone nudges and the idle's turned shoulders skew the arms, so one
## share does not put all four hands at the same lying depth.
const ANGEL_HAND_DEPTH: Dictionary[String, float] = {"down_l": 0.46, "down_r": 0.38,
	"mid_l": 0.287, "mid_r": 0.2, "up_l": 0.114, "up_r": 0.024}
## PT19-6 (sit_cross): the right knee's joint this far from the left one's
## (metres: toward her left, up, forward), the right shin along this (left, up,
## forward), and the left hand's wrist this far over the crossed knee's joint.
const CROSS_KNEE: Vector3 = Vector3(0.0, 0.13, 0.1)
## (Round 1: at 0.12 left the top shin hid the bottom one from the front: it
## read as one leg. Angled out to her left now, the two shins make a V.)
const CROSS_SHIN: Vector3 = Vector3(0.38, -0.85, 0.3)
const CROSS_HAND_OVER: float = 0.12
const CROSS_HAND_DROOP: float = 0.4
## PT19-7 (PT19-6 REDO), the son's rain: the bundle EndFlow lays on his left
## palm is tipped RAIN_TILT_DEG toward the front (EndFlow.END_HELD_TILT_DEG);
## RAIN_TOP is where the right fingertips touch its top face, from the left
## palm's middle (cm on the son: right, up, forward; the face's middle is about
## (0, 24.5, 13) there), turned into rig units by his arm (RAIN_REACH_CM, his
## shoulder to wrist). RAIN_HAND_LIFT: the hand's middle this far off the face.
## RAIN_NOTE_TIP as EndFlow.END_NOTE_TIP (the fingertip past the knuckle, of the
## wrist-to-knuckle length). RAIN_FLICK: the flick's wrist from the right
## shoulder (shares of the arm's reach: right, up, forward), chest height.
const RAIN_TILT_DEG: float = 50.0
const RAIN_TOP: Vector3 = Vector3(6.0, 27.0, 16.0)
const RAIN_REACH_CM: float = 43.0
const RAIN_HAND_LIFT: float = 4.5
const RAIN_NOTE_TIP: float = 0.6
## The left palm (the bundle) this far under the shoulder, of the reach (was
## 0.45: the bundle's top face was at his chin).
const RAIN_STACK_DOWN: float = 0.58
const RAIN_FLICK: Vector3 = Vector3(0.62, -0.08, 0.45)
## The crossed foot pointed this much forward of its shin (PT19-6 REDO: at its
## rest turn on the crossed shin it stuck out sideways).
const CROSS_TOE_FWD: float = 0.6
const ANGEL_LEGS_IN: float = 4.0
const ANGEL_LEGS_OUT: float = 16.0
## PT17-7 round 2: 15 (was 10): a level side frame showed his calves a few cm
## over the pile while his back lay on it.
const ANGEL_HIP_BACK: float = 15.0
const LEAN_SHARES: Dictionary[String, float] = {
	"spine_01": 0.25, "spine_02": 0.25, "spine_03": 0.2, "neck_01": 0.15, "Head": 0.15,
}

var _opts: Dictionary[String, String] = {}
## The library skeleton's rest rotation per bone (for `rest_fill` rows).
var _source_rest: Dictionary[String, Quaternion] = {}
## PT11-4: per leaning bone, the axis (in its parent's space) a forward bend
## turns about: the body's left-right axis, which a forward bend leaves alone.
var _lean_axes: Dictionary[String, Vector3] = {}
## The body's forward and its bend axis (UP x forward), skeleton space.
var _forward: Vector3 = Vector3.FORWARD
var _bend_axis: Vector3 = Vector3.RIGHT
## PT18-5: the body's up in the Head bone's parent's space (a head turn's axis),
## and the sign that makes a positive turn look to the body's right.
var _head_yaw_axis: Vector3 = Vector3.UP
var _right_turn: float = 1.0

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			var eq: int = arg.find("=")
			if eq < 0:
				_opts[arg.substr(2)] = "true"
			else:
				_opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	quit(_run())

func _run() -> int:
	var dir: String = ProjectSettings.globalize_path("res://").path_join(SRC_DIR)
	var src_path: String = _opts.get("src", dir.path_join(SRC_FILE))
	var rm_path: String = _opts.get("rm", dir.path_join(RM_FILE))
	var source: Node = _read(src_path)
	if source == null:
		return 1
	var source_player: AnimationPlayer = _find(source, "AnimationPlayer") as AnimationPlayer
	var source_bones: Skeleton3D = _find(source, "Skeleton3D") as Skeleton3D
	if _opts.has("list"):
		for clip: StringName in source_player.get_animation_list():
			print("  %s %.2f" % [clip, source_player.get_animation(clip).length])
		return 0
	for bone: String in BONES:
		var index: int = source_bones.find_bone(bone)
		if index >= 0:
			_source_rest[bone] = source_bones.get_bone_rest(index).basis.get_rotation_quaternion()
	var figure: Node = _read(ProjectSettings.globalize_path(_opts.get("figure", FIGURE)))
	if figure == null:
		return 1
	var bones: Skeleton3D = _find(figure, "Skeleton3D") as Skeleton3D
	var skeleton_path: String = String(_path_from(figure, bones))
	var leg_ratio: float = _leg(bones) / _leg(source_bones)
	print("figure skeleton at '%s', leg ratio %.3f (figure / library)" % [skeleton_path, leg_ratio])

	var rm: Node = _read(rm_path)
	var rm_player: AnimationPlayer = null if rm == null else _find(rm, "AnimationPlayer") as AnimationPlayer

	_lean_setup(bones)
	var poses: Dictionary[String, Dictionary] = _arm_poses(bones, source_player)
	var idle: Animation = source_player.get_animation(&"Idle_Loop")
	var pelvis_zero: Vector3 = _position_at(idle, "pelvis", 0.0)
	var pelvis: int = bones.find_bone("pelvis")
	var pelvis_rest: Vector3 = bones.get_bone_rest(pelvis).origin
	# The pelvis track is in its parent's (root's) space: which way is up there.
	var root_rest: Basis = bones.get_bone_global_rest(bones.get_bone_parent(pelvis)).basis
	var up_local: Vector3 = (root_rest.inverse() * Vector3.UP).normalized()

	var library: AnimationLibrary = AnimationLibrary.new()
	var rows: Array[Dictionary] = []
	for row: Dictionary in CLIPS:
		rows.append(row)
		if row.get("carry", false):
			var carried: Dictionary = row.duplicate()
			carried["name"] = "carry_" + row["name"]
			carried["arms"] = row.get("carry_arms", "carry")
			carried.erase("carry")
			rows.append(carried)
	for row: Dictionary in rows:
		var from_clip: Animation = source_player.get_animation(StringName(row["src"]))
		if from_clip == null:
			push_error("no library clip %s" % row["src"])
			return 1
		var made: Animation = _build(row, from_clip, skeleton_path, poses,
			pelvis_rest, pelvis_zero, leg_ratio, up_local)
		if rm_player != null and row.get("loop", false) and not row.has("speed") \
				and rm_player.has_animation(StringName(row["src"])):
			var travel: float = _travel(rm_player.get_animation(StringName(row["src"])))
			if travel > 0.0:
				# Library metres -> the figure's model units (armature x100), legs scaled.
				made.set_meta(&"stride_speed", travel * 100.0 * leg_ratio)
		library.add_animation(StringName(row["name"]), made)
		print("  %-20s %5.2f s  %3d keys%s%s" % [row["name"], made.length,
			made.track_get_key_count(0), "  loop" if made.loop_mode != Animation.LOOP_NONE else "",
			"  stride %.0f/s" % made.get_meta(&"stride_speed") if made.has_meta(&"stride_speed") else ""])
	library.set_meta(&"skeleton_path", skeleton_path)
	var failed: Error = ResourceSaver.save(library, OUT)
	if failed != OK:
		push_error("could not save %s (%d)" % [OUT, failed])
		return 1
	# A readable summary next to it: what changed in a re-build shows in a diff,
	# and autobuild/anim_sheet.mjs reads the lengths from it.
	var summary: Dictionary = {}
	for clip: StringName in library.get_animation_list():
		var each: Animation = library.get_animation(clip)
		summary[String(clip)] = {"length": snappedf(each.length, 0.001),
			"loop": each.loop_mode != Animation.LOOP_NONE,
			"stride_speed": snappedf(float(each.get_meta(&"stride_speed", 0.0)), 0.1)}
	var notes: FileAccess = FileAccess.open(OUT.get_basename() + ".json", FileAccess.WRITE)
	notes.store_string(JSON.stringify(summary, "  ", false) + "\n")
	notes.close()
	print("wrote %s: %d clips" % [OUT, library.get_animation_list().size()])
	for node: Node in [source, figure, rm]:
		if node != null:
			node.free()
	return 0

func _build(row: Dictionary, source: Animation, skeleton_path: String,
		poses: Dictionary[String, Dictionary], pelvis_rest: Vector3, pelvis_zero: Vector3,
		leg_ratio: float, up_local: Vector3) -> Animation:
	var start: float = float(row.get("from", 0.0))
	var end: float = float(row.get("to", -1.0))
	if end < 0.0:
		end = source.length
	var still: bool = row.get("still", false)
	var still_body: bool = row.get("still_body", false)
	var loop: bool = row.get("loop", false)
	var arms_only: bool = row.get("arms_only", false)
	var speed: float = float(row.get("speed", 1.0))
	var length: float = 1.0 / FPS if still else (end - start) / speed
	var count: int = 1 if still else (int(round(length * FPS)) if loop else int(round(length * FPS)) + 1)
	var made: Animation = Animation.new()
	made.length = length
	made.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var arms: Variant = row.get("arms", "")
	var lean: Array = LEANS.get(String(row.get("lean", "")), [])
	for bone: String in BONES:
		var is_arm: bool = ARM_BONES.has(bone)
		if arms_only and not is_arm:
			continue
		var track: int = made.add_track(Animation.TYPE_ROTATION_3D)
		made.track_set_path(track, NodePath("%s:%s" % [skeleton_path, bone]))
		for k: int in count:
			var t: float = minf(k / FPS, length)
			var at: float = start if (still or still_body) else start + t * speed
			var turn: Quaternion = _rotation_at(source, bone, at)
			if row.get("rest_fill", false) and _track(source, bone, Animation.TYPE_ROTATION_3D) < 0:
				turn = _source_rest.get(bone, Quaternion.IDENTITY)
			if not lean.is_empty() and not is_arm:
				turn = _leaned(bone, turn, lean, t / length)
			if row.has("legs") and LEG_BONES.has(bone):
				turn = _arm_rotation(row["legs"], bone, t, poses, source, start, length)
			if is_arm and not (arms is String and arms == ""):
				turn = _arm_rotation(arms, bone, t, poses, source, start, length)
			if bone == "Head" and row.has("head"):
				turn = _head_turn(row["head"], t) * turn
			made.rotation_track_insert_key(track, t, turn)
	if not arms_only:
		var track: int = made.add_track(Animation.TYPE_POSITION_3D)
		made.track_set_path(track, NodePath("%s:pelvis" % skeleton_path))
		for k: int in count:
			var t: float = minf(k / FPS, length)
			var at: float = start if (still or still_body) else start + t * speed
			var change: Vector3 = (_position_at(source, "pelvis", at) - pelvis_zero) * leg_ratio
			if row.get("no_lift", false):
				var lift: float = change.dot(up_local)
				if lift > 0.0:
					change -= up_local * lift
			made.position_track_insert_key(track, t, pelvis_rest + change)
	return made

## The arm bone's rotation at `t` for an `arms` entry: one pose, or keys.
func _arm_rotation(arms: Variant, bone: String, t: float,
		poses: Dictionary[String, Dictionary], source: Animation, start: float, length: float) -> Quaternion:
	if arms is String:
		return _pose_rotation(String(arms), bone, poses, source, start + t)
	var keys: Array = arms
	var before: Array = keys[0]
	var after: Array = keys[keys.size() - 1]
	for i: int in keys.size():
		var key: Array = keys[i]
		if float(key[0]) <= t:
			before = key
			after = keys[mini(i + 1, keys.size() - 1)]
	var a: Quaternion = _pose_rotation(String(before[1]), bone, poses, source, start + t)
	var b: Quaternion = _pose_rotation(String(after[1]), bone, poses, source, start + t)
	var span: float = float(after[0]) - float(before[0])
	if span <= 0.0:
		return a
	# Smoothstep between keys: arms that move stiffly, without a snap at each key.
	var w: float = clampf((t - float(before[0])) / span, 0.0, 1.0)
	return a.slerp(b, w * w * (3.0 - 2.0 * w))

## PT18-5: a `head` keys row ([t, degrees to his right, degrees chin down], eased
## between keys like the arms) at `t`, as a turn of the Head bone in its parent's
## space, laid over the clip's own.
func _head_turn(keys: Array, t: float) -> Quaternion:
	var before: Array = keys[0]
	var after: Array = keys[keys.size() - 1]
	for i: int in keys.size():
		var key: Array = keys[i]
		if float(key[0]) <= t:
			before = key
			after = keys[mini(i + 1, keys.size() - 1)]
	var span: float = float(after[0]) - float(before[0])
	var w: float = clampf((t - float(before[0])) / span, 0.0, 1.0) if span > 0.0 else 0.0
	w = w * w * (3.0 - 2.0 * w)
	var yaw: float = lerpf(float(before[1]), float(after[1]), w)
	var pitch: float = lerpf(float(before[2]), float(after[2]), w)
	return Quaternion(_head_yaw_axis, deg_to_rad(yaw * _right_turn)) \
		* Quaternion(_lean_axes["Head"], deg_to_rad(pitch))

func _pose_rotation(pose: String, bone: String, poses: Dictionary[String, Dictionary],
		source: Animation, at: float) -> Quaternion:
	if pose == "clip":
		return _rotation_at(source, bone, at)
	var table: Dictionary = poses.get(pose, {})
	if not table.has(bone) and table.get("partial", false):
		# PT13-5: a one-arm pose; the other arm keeps the clip's own.
		return _rotation_at(source, bone, at)
	if not table.has(bone):
		push_error("no arm pose %s for %s" % [pose, bone])
		return Quaternion.IDENTITY
	return table[bone]

## The arm poses the library does not have, by two-bone IK on the figure's rest
## skeleton (the idle stance). Each is { bone name: local rotation }. Targets are
## in the skeleton's own space, measured from the body (shoulder height, reach).
func _arm_poses(bones: Skeleton3D, library: AnimationPlayer) -> Dictionary[String, Dictionary]:
	var crouch: Animation = library.get_animation(&"Crouch_Idle_Loop")
	bones.reset_bone_poses()
	var up: Vector3 = Vector3.UP
	var head: Vector3 = _at(bones, "Head")
	var pelvis: Vector3 = _at(bones, "pelvis")
	var forward: Vector3 = _at(bones, "ball_l") - _at(bones, "foot_l")
	forward = Vector3(forward.x, 0.0, forward.z).normalized()
	var reach: float = _at(bones, "upperarm_l").distance_to(_at(bones, "lowerarm_l")) \
		+ _at(bones, "lowerarm_l").distance_to(_at(bones, "hand_l"))
	print("arm reach %.3f, head %.3f, pelvis %.3f, forward %s" % [reach, head.y, pelvis.y, forward])
	var poses: Dictionary[String, Dictionary] = {}
	var rest: Dictionary = {}
	for bone: String in ARM_BONES:
		rest[bone] = bones.get_bone_rest(bones.find_bone(bone)).basis.get_rotation_quaternion()
	poses["rest"] = rest
	# Carrying while crouched: the arm poses are torso-relative, and the crouch
	# bends the torso ~80 degrees, so the standing carry pointed the arms straight
	# AHEAD like a battering ram (first sheet). Solved instead on the skeleton bent
	# into the crouch, hands just over the head in world up.
	_bend_into(bones, crouch, 0.0)
	var crouched_head: Vector3 = _at(bones, "Head")
	var low: Dictionary = {}
	for side: String in ["l", "r"]:
		var outward: Vector3 = Vector3(signf(_at(bones, "upperarm_" + side).x - pelvis.x), 0.0, 0.0)
		# PT10-10: hands under the bundle's two ends (13 cm out, was 9), palms up.
		var target: Vector3 = crouched_head + outward * 0.13 + up * 0.24 + forward * 0.02
		_solve_arm(bones, side, target, outward - up * 0.2, low, _carry_hand_aim(forward, outward), outward)
	poses["carry_crouch"] = low
	bones.reset_bone_poses()
	# Each pose: per side, hand target = shoulder + (out, up, forward) in reach
	# fractions, and the way the elbow points.
	var specs: Dictionary[String, Array] = {
		# Cash held stiffly over the head like a brick (D9), elbows out to the
		# sides. PT10-10: the hands sit under the bundle's two ends (a little
		# inside the shoulders, ~13-14 cm either side of the middle; the bundle is
		# 44 across), palms up, fingers forward and in, so it rests ON them. They
		# were a hand-width apart under its middle, fingers tipped up: from the
		# chase camera two stubs poking into the bundle's underside.
		"carry": [Vector3(-0.07, 0.86, 0.06), Vector3(1.0, -0.15, -0.3)],
		# Throw: hands drawn back behind the head, then pushed forward together.
		"throw_back": [Vector3(-0.28, 0.66, -0.22), Vector3(1.0, -0.3, -0.4)],
		"throw_push": [Vector3(-0.26, 0.20, 0.92), Vector3(1.0, -0.6, 0.0)],
	}
	for pose: String in specs:
		var table: Dictionary = {}
		for side: String in ["l", "r"]:
			var shoulder: Vector3 = _at(bones, "upperarm_" + side)
			var outward: Vector3 = Vector3(signf(shoulder.x - pelvis.x), 0.0, 0.0)
			var aim: Vector3 = specs[pose][0]
			var bend: Vector3 = specs[pose][1]
			var target: Vector3 = shoulder + (outward * aim.x + up * aim.y + forward * aim.z) * reach
			var pole: Vector3 = outward * bend.x + up * bend.y + forward * bend.z
			var hand_aim: Vector3 = _carry_hand_aim(forward, outward) if pose == "carry" else Vector3.ZERO
			_solve_arm(bones, side, target, pole, table, hand_aim, outward if pose == "carry" else Vector3.ZERO)
		poses[pose] = table
	_end_poses(bones, library, poses)
	_emote_poses(bones, library, poses)
	_taunt_poses(bones, library, poses)
	bones.reset_bone_poses()
	return poses

## PT18-5: the lineup taunts' arm poses, solved on the standing idle (as the
## emotes). "held" is the idle's own arms at its first frame (the lineup holds
## the `idle` clip there), so a taunt starts and ends exactly on it. A one-arm
## pose gives the other arm the held one (not the clip's, which would drift).
func _taunt_poses(bones: Skeleton3D, library: AnimationPlayer, poses: Dictionary[String, Dictionary]) -> void:
	var stand: Animation = library.get_animation(&"Idle_Loop")
	var held: Dictionary = {}
	for bone: String in ARM_BONES:
		held[bone] = _rotation_at(stand, bone, 0.0)
	poses["held"] = held
	var up: Vector3 = Vector3.UP
	var fwd: Vector3 = _forward
	_bend_into(bones, stand, 0.0)
	var sides: Dictionary[String, Vector3] = {}
	for side: String in ["l", "r"]:
		sides[side] = Vector3(signf(_at(bones, "upperarm_" + side).x - _at(bones, "pelvis").x), 0.0, 0.0)
	var r: Vector3 = sides["r"]
	var shoulder_l: Vector3 = _at(bones, "upperarm_l")
	var shoulder_r: Vector3 = _at(bones, "upperarm_r")
	var upper: float = shoulder_r.distance_to(_at(bones, "lowerarm_r"))
	var fore: float = _at(bones, "lowerarm_r").distance_to(_at(bones, "hand_r"))
	var reach: float = upper + fore
	var head: Vector3 = _at(bones, "Head")
	var one_arm: Callable = func(side: String, table: Dictionary) -> Dictionary:
		var other: String = "l" if side == "r" else "r"
		for bone: String in ["clavicle_", "upperarm_", "lowerarm_", "hand_"]:
			table[bone + other] = held[bone + other]
		return table

	# WATCH: the right hand in front of the face, its tip back at the eyes (the
	# hands are mittens: the tip stands for two fingers), elbow down and out.
	var eyes: Vector3 = head + up * 0.1 + fwd * 0.13
	var to_eyes: Vector3 = (up * 0.45 - fwd * 0.9).normalized()
	var watch: Dictionary = {}
	_solve_arm(bones, "r", eyes + fwd * 0.04 - to_eyes * 0.17, r - up * 0.8 + fwd * 0.2, watch, to_eyes)
	poses["watch_eyes"] = one_arm.call("r", watch)
	# ...then the right arm straight out at the other family, ahead, a little up
	# and out to the side (round 1: straight ahead it pointed into the close
	# camera and foreshortened to nothing), palm down.
	var point: Dictionary = {}
	_solve_arm(bones, "r", shoulder_r + (fwd * 0.8 + up * 0.3 + r * 0.45) * reach, r * 0.3 - up, point,
		(fwd + up * 0.3 + r * 0.45).normalized(), r, -up)
	poses["watch_point"] = one_arm.call("r", point)

	# CLAP (round 1: the emotes' clap, hands a span apart at the chest, read
	# small at the lineup's distance): the arms swung wide open, then palms
	# together in front of the chest.
	var mid: Vector3 = (shoulder_l + shoulder_r) * 0.5
	for shut: bool in [false, true]:
		var clap: Dictionary = {}
		for side: String in ["l", "r"]:
			var wrist: Vector3 = mid - up * 0.06 + fwd * (0.32 if shut else 0.22) + sides[side] * (-0.012 if shut else 0.34)
			_solve_arm(bones, side, wrist, sides[side] - up * 0.6, clap,
				(fwd + up * 0.45 - sides[side] * 0.45).normalized(), sides[side], -sides[side])
		poses["tclap_shut" if shut else "tclap_open"] = clap

	# DUST: the left hand on the top of the right shoulder, fingers out over it
	# (on), then swept off past it, out and up (off).
	var dust_on: Dictionary = {}
	_solve_arm(bones, "l", shoulder_r + up * 0.1 + fwd * 0.13 - r * 0.1, -up + fwd * 0.6, dust_on,
		(r - fwd * 0.35 + up * 0.05).normalized())
	poses["dust_on"] = one_arm.call("l", dust_on)
	var dust_off: Dictionary = {}
	_solve_arm(bones, "l", shoulder_r + up * 0.14 + fwd * 0.2 + r * 0.06, -up + fwd * 0.6, dust_off,
		(r + up * 0.45 + fwd * 0.2).normalized())
	poses["dust_off"] = one_arm.call("l", dust_off)

	# WAG: the right forearm up in front of the right shoulder, elbow down, the
	# hand (and forearm) swung across and back: a forefinger's "no, no".
	for b: bool in [false, true]:
		var wag: Dictionary = {}
		var lean: float = 0.75 if b else -0.75
		# (Round 1: higher and further out, so the hand clears the face.)
		_solve_arm(bones, "r", shoulder_r + fwd * 0.22 + up * 0.16 + r * (0.15 if b else 0.04), r * 0.4 - up,
			wag, (up + r * lean + fwd * 0.1).normalized())
		poses["wag_b" if b else "wag_a"] = one_arm.call("r", wag)

	# BECKON: the right arm out ahead, low, palm up (out); the forearm curled up
	# and in toward the chest, the palm toward him (in).
	var out: Dictionary = {}
	# (Round 1: out to the side as well as ahead, not into the camera.)
	_solve_arm(bones, "r", shoulder_r + (fwd * 0.7 - up * 0.22 + r * 0.45) * reach, r - up * 0.8, out,
		_carry_hand_aim(fwd, r), r)
	poses["beckon_out"] = one_arm.call("r", out)
	var curl: Dictionary = {}
	_solve_arm(bones, "r", shoulder_r + (fwd * 0.35 + r * 0.32) * reach, r - up * 0.8, curl,
		(up + fwd * 0.15).normalized(), r, -fwd)
	poses["beckon_in"] = one_arm.call("r", curl)

	# FLEX: a double biceps: each upper arm out level to its side, the forearm
	# straight up, fists by the head; PUMP: the same, shoulders raised.
	for pump: bool in [false, true]:
		_bend_into(bones, stand, 0.0)
		if pump:
			_raise_clavicles(bones, sides, 9.0)
		var flex: Dictionary = {}
		for side: String in ["l", "r"]:
			var shoulder: Vector3 = _at(bones, "upperarm_" + side)
			_solve_arm(bones, side, shoulder + sides[side] * upper * 0.96 + up * fore * 0.92 + fwd * 0.04,
				sides[side] - up * 0.5, flex, (up - sides[side] * 0.3).normalized())
		poses["flex_pump" if pump else "flex"] = flex
	_bend_into(bones, stand, 0.0)

	# YAWN: both arms stretched up over the head, elbows out a little (up); then
	# the right hand's back at the mouth, the left arm down (mouth).
	var yawn: Dictionary = {}
	for side: String in ["l", "r"]:
		var shoulder: Vector3 = _at(bones, "upperarm_" + side)
		_solve_arm(bones, side, shoulder + (up * 0.93 + sides[side] * 0.22 + fwd * 0.06) * reach,
			sides[side] + fwd * 0.2, yawn, (up + sides[side] * 0.1).normalized())
	poses["yawn_up"] = yawn
	var mouth: Dictionary = {}
	_solve_arm(bones, "r", head + up * 0.02 + fwd * 0.17 + r * 0.06, r - up * 0.8, mouth,
		(up * 0.25 - r * 0.95).normalized(), r, -fwd)
	poses["yawn_mouth"] = one_arm.call("r", mouth)
	print("taunts: reach %.3f, upper %.3f, fore %.3f, shoulders %.3f apart" % [reach, upper, fore,
		shoulder_l.distance_to(shoulder_r)])

## PT15-8: the emotes' arm poses, solved on the standing idle. Offsets are
## skeleton units (metres at the model's size); targets are the wrists.
func _emote_poses(bones: Skeleton3D, library: AnimationPlayer, poses: Dictionary[String, Dictionary]) -> void:
	var stand: Animation = library.get_animation(&"Idle_Loop")
	var up: Vector3 = Vector3.UP
	var fwd: Vector3 = _forward
	_bend_into(bones, stand, 0.0)
	var sides: Dictionary[String, Vector3] = {}
	for side: String in ["l", "r"]:
		sides[side] = Vector3(signf(_at(bones, "upperarm_" + side).x - _at(bones, "pelvis").x), 0.0, 0.0)
	var mid: Vector3 = (_at(bones, "upperarm_l") + _at(bones, "upperarm_r")) * 0.5
	var reach: float = _at(bones, "upperarm_r").distance_to(_at(bones, "lowerarm_r")) \
		+ _at(bones, "lowerarm_r").distance_to(_at(bones, "hand_r"))
	print("emotes: reach %.3f, shoulders %.3f apart" % [reach, _at(bones, "upperarm_l").distance_to(_at(bones, "upperarm_r"))])

	# CLAP: wrists in front of the chest, palms facing, fingers forward, up and
	# in; open = a hand-span apart, shut = palms together. The shut wrists aim
	# just past the middle: on the drawn bodies the family's bone nudges widen
	# the gap, and aimed 3.5 cm out each the hands stopped ~15 cm apart (frame).
	for shut: bool in [false, true]:
		var clap: Dictionary = {}
		for side: String in ["l", "r"]:
			var wrist: Vector3 = mid - up * 0.13 + fwd * 0.3 + sides[side] * (-0.012 if shut else 0.16)
			_solve_arm(bones, side, wrist, sides[side] - up * 0.6, clap,
				(fwd + up * 0.45 - sides[side] * 0.45).normalized(), sides[side], -sides[side])
		poses["clap_shut" if shut else "clap_open"] = clap

	# SHRUG: shoulders raised, elbows at the sides, forearms out and forward,
	# palms up.
	_raise_clavicles(bones, sides, 11.0)
	var shrug: Dictionary = {}
	for side: String in ["l", "r"]:
		var shoulder: Vector3 = _at(bones, "upperarm_" + side)
		_solve_arm(bones, side, shoulder + sides[side] * 0.2 - up * 0.3 + fwd * 0.2,
			sides[side] * 0.3 - up - fwd * 0.3, shrug, (fwd + sides[side] * 0.7).normalized(), sides[side])
	poses["shrug"] = shrug
	_bend_into(bones, stand, 0.0)

	# POINT: the right arm straight ahead at shoulder height, palm down; the left
	# arm keeps the clip's (a partial pose).
	var point: Dictionary = {"partial": true}
	var shoulder_r: Vector3 = _at(bones, "upperarm_r")
	_solve_arm(bones, "r", shoulder_r + (fwd * 0.96 + up * 0.04 - sides["r"] * 0.06) * reach,
		sides["r"] * 0.3 - up, point, (fwd + up * 0.05).normalized(), sides["r"], -up)
	poses["point"] = point

	# RUB: palms together low on the chest, one hand a little higher, then the
	# other (rub_a / rub_b).
	for b: bool in [false, true]:
		var rub: Dictionary = {}
		for side: String in ["l", "r"]:
			var higher: bool = (side == "r") != b
			var wrist: Vector3 = mid - up * (0.24 if higher else 0.28) + fwd * 0.22 + sides[side] * 0.04
			_solve_arm(bones, side, wrist, sides[side] - up * 0.5, rub,
				(fwd * 0.8 + up * 0.5 - sides[side] * 0.35).normalized(), sides[side], -sides[side])
		poses["rub_b" if b else "rub_a"] = rub

## PT11-4: the end sequence's arm poses, each solved on the body it is played
## over (sitting or standing, bent by its LEANS entry), so the hands land where
## they should: on the face, between the knees, over the head, at a noodle cup.
## Offsets are skeleton units (metres at the model's size).
func _end_poses(bones: Skeleton3D, library: AnimationPlayer, poses: Dictionary[String, Dictionary]) -> void:
	var sit: Animation = library.get_animation(&"Sitting_Idle_Loop")
	var stand: Animation = library.get_animation(&"Idle_Loop")
	var up: Vector3 = Vector3.UP
	var fwd: Vector3 = _forward
	var sides: Dictionary[String, Vector3] = {}
	for side: String in ["l", "r"]:
		sides[side] = Vector3(signf(_at(bones, "upperarm_" + side).x - _at(bones, "pelvis").x), 0.0, 0.0)

	# PT13-5, the losers' dad (seated, bent by LEANS "sob"). SOB: the right hand
	# on the face (palm on it, fingers up, as PT11-4's crier), the left hand
	# holding the noodle cup on its palm over the lap. SOB_UP: the same with both
	# shoulders jerked up (the hands kept where they were). SLURP: the cup at the
	# mouth in both hands; SLURP_TIP: tipped a little higher.
	# PT19-5: BOTH hands held just in front of his face (SOB_FACE_GAP, palms to
	# it, fingers up), never in it: he sobs into his hands. The figure's head is
	# big for its arms (its face ~46 cm in front of the shoulders, the arm 58 cm),
	# so the torso is nearly upright with the head bowed (LEANS "sob") and both
	# shoulders rolled forward SOB_PROTRACT degrees. The wrists are set in the
	# posed head's own frame (SOB_FACE). Solved on the bones' poses composed
	# afresh (`fresh`): this skeleton's cached global poses are stale once a pose
	# is set (its cached Head was 14 cm behind the real one, which is why PT18-3's
	# hand went into the face).
	_bend_into(bones, sit, 0.0, true, LEANS["sob"])
	var head_rest: Basis = bones.get_bone_global_rest(bones.find_bone("Head")).basis.orthonormalized()
	var head_now: Transform3D = _chain(bones, "Head")
	var turn: Basis = head_now.basis.orthonormalized() * head_rest.inverse()
	var face_fwd: Vector3 = (turn * fwd).normalized()
	var face_up: Vector3 = (turn * up).normalized()
	var wrists: Dictionary[String, Vector3] = {}
	for side: String in ["l", "r"]:
		var at: Vector3 = SOB_FACE[side]
		wrists[side] = head_now.origin + face_fwd * at.x + face_up * at.y + (turn * sides[side]).normalized() * at.z
	for shrug: float in [0.0, 11.0]:
		_bend_into(bones, sit, 0.0, true, LEANS["sob"])
		_raise_clavicles(bones, sides, SOB_PROTRACT, fwd, true)
		if shrug > 0.0:
			_raise_clavicles(bones, sides, shrug, Vector3.UP, true)
		var sob: Dictionary = {}
		for side: String in ["l", "r"]:
			var s: Vector3 = _chain(bones, "upperarm_" + side).origin
			var reach: float = s.distance_to(_chain(bones, "lowerarm_" + side).origin) \
				+ _chain(bones, "lowerarm_" + side).origin.distance_to(_chain(bones, "hand_" + side).origin)
			print("  sob %s (shrug %.0f): wrist %.2f of reach, face fwd %s up %s" % [side, shrug,
				s.distance_to(wrists[side]) / reach, face_fwd, face_up])
			# Elbows down and out; fingers up the face, the palm toward it.
			_solve_arm(bones, side, wrists[side], sides[side] * 0.8 - up * 0.6 + fwd * 0.2, sob, face_up,
				sides[side], -face_fwd, true)
		poses["sob_up" if shrug > 0.0 else "sob"] = sob

	# PT15-16 REDO, the winners' dad's money angel (the body is laid on its back
	# by EndSet): each arm straight out in the body's own plane, ANGEL_DOWN
	# degrees from hanging (at the sides) or ANGEL_UP (over the head), the hand
	# a little behind the shoulder's plane so the arm lies on the pile, the elbow
	# bending in that plane.
	_bend_into(bones, stand, 0.0, false, LEANS["angel"])
	var arm_reach: float = _at(bones, "upperarm_r").distance_to(_at(bones, "lowerarm_r")) \
		+ _at(bones, "lowerarm_r").distance_to(_at(bones, "hand_r"))
	var seat: Vector3 = _at(bones, "pelvis")
	for which: String in ["down", "mid", "up"]:
		var angel: Dictionary = {}
		var lift: float = deg_to_rad({"down": ANGEL_DOWN, "mid": ANGEL_MID, "up": ANGEL_UP}[which])
		for side: String in ["l", "r"]:
			# Every hand at the same depth behind the pelvis (the shoulders of the
			# idle are not level: one is further back), at 0.97 of the arm's reach.
			var shoulder: Vector3 = _at(bones, "upperarm_" + side)
			var depth: float = (seat - shoulder).dot(fwd) - ANGEL_HAND_DEPTH[which + "_" + side] * arm_reach
			var flat: float = sqrt(maxf(pow(arm_reach * 0.97, 2.0) - depth * depth, 0.0))
			var hand: Vector3 = shoulder + fwd * depth + (-up * cos(lift) + sides[side] * sin(lift)) * flat
			_solve_arm(bones, side, hand, sides[side], angel)
		poses["angel_" + which] = angel
	# The legs straight (the idle stands with one foot back), out sideways by
	# ANGEL_LEGS_IN / _OUT degrees, swung ANGEL_HIP_BACK behind the hips so the
	# calves lie as low as the seat when the body is on its back.
	# The idle's hips are shifted and tilted (weight on one leg): the feet are
	# placed either side of the pelvis's middle, not out from each hip.
	_bend_into(bones, stand, 0.0, false, LEANS["angel"])
	var middle: Vector3 = _at(bones, "pelvis")
	var hip_half: float = _at(bones, "thigh_l").distance_to(_at(bones, "thigh_r")) * 0.5
	for wide: bool in [false, true]:
		var legs: Dictionary = {}
		var spread: float = deg_to_rad(ANGEL_LEGS_OUT if wide else ANGEL_LEGS_IN)
		for side: String in ["l", "r"]:
			var hip: Vector3 = _at(bones, "thigh_" + side)
			var leg: float = _at(bones, "thigh_" + side).distance_to(_at(bones, "calf_" + side)) \
				+ _at(bones, "calf_" + side).distance_to(_at(bones, "foot_" + side))
			var ankle: Vector3 = Vector3(middle.x, hip.y, middle.z) + sides[side] * (hip_half + leg * sin(spread)) \
				- up * leg * cos(spread) - fwd * leg * sin(deg_to_rad(ANGEL_HIP_BACK))
			_straight_leg(bones, side, ankle - hip, legs)
		poses["angel_legs_out" if wide else "angel_legs_in"] = legs

	# The losers' mom: the right arm out to the car, palm up, presenting the
	# sofa (a partial pose: the left arm keeps Idle_Talking's gestures).
	_bend_into(bones, stand, 0.0)
	var reach: float = _at(bones, "upperarm_r").distance_to(_at(bones, "lowerarm_r")) \
		+ _at(bones, "lowerarm_r").distance_to(_at(bones, "hand_r"))
	var pitch: Dictionary = {"partial": true}
	var shoulder_r: Vector3 = _at(bones, "upperarm_r")
	_solve_arm(bones, "r", shoulder_r + (sides["r"] * 0.35 - up * 0.05 + fwd * 0.82) * reach,
		sides["r"] - up * 0.8, pitch, _carry_hand_aim(fwd, sides["r"]), sides["r"])
	poses["pitch"] = pitch

	# The losers' daughter: the right hand out in front at chest height holding
	# the stick toward the fire, the left arm hanging.
	_bend_into(bones, stand, 0.0, false, LEANS["toast"])
	var toast: Dictionary = {}
	for bone: String in ["clavicle_l", "upperarm_l", "lowerarm_l", "hand_l"]:
		toast[bone] = poses["rest"][bone]
	_solve_arm(bones, "r", _at(bones, "upperarm_r") + fwd * 0.38 - up * 0.14 + sides["r"] * 0.06,
		sides["r"] - up * 0.7, toast, (fwd - up * 0.35).normalized())
	poses["toast"] = toast

	# PT18-4, the winners' son making it rain (standing). RAIN_HOLD: the bundle
	# on the left palm (palm up, in front of the chest), the right fingertips on
	# it; RAIN_FLICK: the right hand up and out past the shoulder, fingers up and
	# forward (where EndSet.RAIN_HAND says the note leaves).
	# PT19-7 (PT19-6 REDO): solved on poses composed afresh (`_chain`, `fresh`):
	# on the stale cache the flick ended at his hip and the hold a hand's width
	# off the bundle. RAIN_HOLD now lays the right hand across the bundle's top
	# face from its right end (palm on the face, fingertips RAIN_TOP from the left
	# palm: the face's middle, as EndFlow tips the bundle), so the flick peels a
	# note off it; RAIN_FLICK swings the hand out to his right at chest height.
	_bend_into(bones, stand, 0.0)
	var pelvis: Vector3
	var rain_l: Vector3 = _chain(bones, "upperarm_l").origin
	var rain_r: Vector3 = _chain(bones, "upperarm_r").origin
	var rain_elbow: Vector3 = _chain(bones, "lowerarm_r").origin
	var rain_wrist: Vector3 = _chain(bones, "hand_r").origin
	var rain_reach: float = rain_r.distance_to(rain_elbow) + rain_elbow.distance_to(rain_wrist)
	var rain_finger: float = rain_wrist.distance_to(_chain(bones, "middle_01_r").origin) * (1.0 + RAIN_NOTE_TIP)
	var rain_stack: Vector3 = rain_l + (-sides["l"] * 0.3 - up * RAIN_STACK_DOWN + fwd * 0.62) * rain_reach
	var rain_left: Dictionary = {}
	_solve_arm(bones, "l", rain_stack, sides["l"] - up * 0.8, rain_left, _carry_hand_aim(fwd, sides["l"]), sides["l"],
		Vector3.UP, true)
	# Where that left palm is (the arm laid on the bones for the measure).
	for bone: String in rain_left:
		bones.set_bone_pose_rotation(bones.find_bone(bone), rain_left[bone])
	var rain_palm: Vector3 = (_chain(bones, "hand_l").origin + _chain(bones, "middle_01_l").origin) * 0.5
	var unit: float = rain_reach / RAIN_REACH_CM
	var face_n: Vector3 = (up * cos(deg_to_rad(RAIN_TILT_DEG)) + fwd * sin(deg_to_rad(RAIN_TILT_DEG))).normalized()
	var tip: Vector3 = rain_palm + (sides["r"] * RAIN_TOP.x + up * RAIN_TOP.y + fwd * RAIN_TOP.z) * unit
	# The fingers lie in the face's plane: toward his left and down its slope.
	var downslope: Vector3 = (fwd * cos(deg_to_rad(RAIN_TILT_DEG)) - up * sin(deg_to_rad(RAIN_TILT_DEG))).normalized()
	var hold_aim: Vector3 = (sides["l"] * 0.85 + downslope * 0.5).normalized()
	var hold_wrist: Vector3 = tip - hold_aim * rain_finger + face_n * RAIN_HAND_LIFT * unit
	var flick_wrist: Vector3 = rain_r + (sides["r"] * RAIN_FLICK.x + up * RAIN_FLICK.y + fwd * RAIN_FLICK.z) * rain_reach
	print("  rain: reach %.3f, palm %s, tip %s, hold wrist %s, flick wrist %s" % [rain_reach, rain_palm, tip,
		hold_wrist, flick_wrist])
	_bend_into(bones, stand, 0.0)
	for flick: bool in [false, true]:
		var rain: Dictionary = rain_left.duplicate()
		if flick:
			_solve_arm(bones, "r", flick_wrist, sides["r"] - up * 0.7, rain,
				(sides["r"] * 0.75 + fwd * 0.55 + up * 0.25).normalized(), Vector3.ZERO, Vector3.UP, true)
		else:
			_solve_arm(bones, "r", hold_wrist, sides["r"] - up * 0.7 - fwd * 0.2, rain, hold_aim, sides["r"],
				-face_n, true)
		poses["rain_flick" if flick else "rain_hold"] = rain

	# PT17-5. FAN_A / FAN_B (partial, the right arm): the hand beside the right
	# cheek, fingers up, flapping the fan in (A) and out (B) at the wrist.
	_bend_into(bones, stand, 0.0)
	var face: Vector3 = _at(bones, "Head")
	for out_flap: bool in [false, true]:
		var fan: Dictionary = {"partial": true}
		var aim: Vector3 = (up + fwd * 0.25 + sides["r"] * (0.55 if out_flap else -0.35)).normalized()
		_solve_arm(bones, "r", face + sides["r"] * 0.15 + fwd * 0.17 - up * 0.03, sides["r"] - up * 0.6, fan,
			aim, sides["r"], -fwd)
		poses["fan_b" if out_flap else "fan_a"] = fan
	# PIGGY_UP / PIGGY_DOWN: both hands up over the head and a little in front,
	# holding the pig between them (palms in) above her crown, not in front of
	# her head (PT17-5 redo: at face height it hid the head), its coin falling in
	# front of her, 8 cm apart in height: the shake.
	# PT18-3: held out in front of her chest at arm's length instead, palms on
	# its flanks 0.105 either side (was 0.075, a 26 cm pig held by its snout
	# and rump: both hands through it). Over the crown it went into her head:
	# her arms reach no higher than her crown (palms 160-162 cm on a 160 cm
	# body), so it can't clear it there. At chest height it stays under her
	# face from the camera and the coin falls clear of her (EndFlow sizes the
	# pig to the palms' gap).
	var chest: Vector3 = (_at(bones, "upperarm_l") + _at(bones, "upperarm_r")) * 0.5
	for low: bool in [false, true]:
		var piggy: Dictionary = {}
		for side: String in ["l", "r"]:
			var hand: Vector3 = chest + up * (-0.02 if low else 0.06) + fwd * 0.36 + sides[side] * 0.105
			_solve_arm(bones, side, hand, sides[side] - up * 0.6, piggy, (fwd + up * 0.35).normalized(),
				sides[side], -sides[side])
		poses["piggy_down" if low else "piggy_up"] = piggy
	# PT18-4, the photo's swagger poses (full: both arms). The right hand holding
	# the fan in front of the right side of the chest at shoulder height, fingers
	# up, the fan facing forward (PT17-5's show_fan); a hand on its hip, fingers
	# forward and down, the palm on the waist, the elbow out.
	_bend_into(bones, stand, 0.0)
	var shoulder_fan: Vector3 = _at(bones, "upperarm_r")
	var hips: Vector3 = _at(bones, "pelvis")
	var on_hip: Callable = func(side: String, into: Dictionary) -> void:
		_solve_arm(bones, side, hips + up * 0.09 + sides[side] * 0.19 - fwd * 0.02, sides[side] - fwd * 0.35 - up * 0.2,
			into, (fwd * 0.5 - up * 0.85).normalized(), sides[side], -sides[side])
	var photo_hips: Dictionary = {}
	on_hip.call("l", photo_hips)
	on_hip.call("r", photo_hips)
	poses["photo_hips"] = photo_hips
	# The fan held high: the right hand over the head and out a little.
	var photo_fan: Dictionary = {}
	on_hip.call("l", photo_fan)
	_solve_arm(bones, "r", shoulder_fan + (up * 0.9 + sides["r"] * 0.3 + fwd * 0.12) * reach, sides["r"] - fwd * 0.2,
		photo_fan, (up + fwd * 0.1).normalized(), sides["r"], -fwd)
	poses["photo_fan"] = photo_fan
	# Arms crossed: each hand on the other arm's upper arm in front of the chest,
	# the right forearm over the left.
	var across: Vector3 = (_at(bones, "upperarm_l") + _at(bones, "upperarm_r")) * 0.5 - up * 0.17
	var photo_cross: Dictionary = {}
	_solve_arm(bones, "l", across + fwd * 0.16 + sides["r"] * 0.11, sides["l"] - up * 0.7 + fwd * 0.2, photo_cross,
		(sides["r"] + up * 0.15).normalized())
	_solve_arm(bones, "r", across + fwd * 0.21 + sides["l"] * 0.11 + up * 0.04, sides["r"] - up * 0.7 + fwd * 0.2,
		photo_cross, (sides["l"] + up * 0.15).normalized())
	poses["photo_cross"] = photo_cross
	# The fan at the chest and the left hand out to his left, palm up.
	var photo_present: Dictionary = {}
	_solve_arm(bones, "r", shoulder_fan + fwd * 0.3 - up * 0.08 - sides["r"] * 0.02, sides["r"] - up, photo_present,
		(up + fwd * 0.15).normalized(), sides["r"], -fwd)
	_solve_arm(bones, "l", _at(bones, "upperarm_l") + (sides["l"] * 0.72 - up * 0.42 + fwd * 0.4) * reach,
		sides["l"] - up * 0.8, photo_present, _carry_hand_aim(fwd, sides["l"]), sides["l"])
	poses["photo_present"] = photo_present
	# LOUNGE (seated): both hands behind the head, elbows out to the sides.
	_bend_into(bones, sit, 0.0, true)
	var nape: Vector3 = _at(bones, "Head")
	var lounge: Dictionary = {}
	for side: String in ["l", "r"]:
		_solve_arm(bones, side, nape + up * 0.07 - fwd * 0.07 + sides[side] * 0.05,
			sides[side] + up * 0.35 + fwd * 0.15, lounge, (-sides[side] + up * 0.3).normalized())
	poses["lounge"] = lounge
	# PT19-6, the winners' daughter on her cash throne (`sit_cross`, seated).
	# CROSS_LEGS: the left leg as the sit has it; the right knee laid over the
	# left one (CROSS_KNEE over and ahead of it), its shin hanging down in front
	# of the left shin (CROSS_SHIN), the foot as at rest on it.
	_bend_into(bones, sit, 0.0, true)
	var cross: Dictionary = {}
	for bone: String in ["thigh_l", "calf_l", "foot_l", "ball_l"]:
		cross[bone] = bones.get_bone_pose_rotation(bones.find_bone(bone))
	# (All solved on poses composed afresh, `_chain`: the skeleton's cache still
	# held the standing pose here, which first put the knee level with the hip
	# and the thigh back into the throne.)
	var knee_l: Vector3 = _chain(bones, "calf_l").origin
	var cross_shin: Vector3 = up * CROSS_SHIN.y + fwd * CROSS_SHIN.z + sides["l"] * CROSS_SHIN.x
	var knee_r: Vector3 = _bent_leg(bones, "r", knee_l + up * CROSS_KNEE.y + fwd * CROSS_KNEE.z + sides["l"] * CROSS_KNEE.x,
		cross_shin, cross, (cross_shin.normalized() + fwd * CROSS_TOE_FWD).normalized())
	poses["cross_legs"] = cross
	# THRONE_FAN_A / _B: the right hand fanning beside her right cheek, as the
	# mom's fan_a / fan_b but on the seated body; the left hand resting palm
	# down on the crossed (right) knee, fingers forward.
	var seat_face: Vector3 = _chain(bones, "Head").origin
	var lap: Vector3 = knee_r + up * CROSS_HAND_OVER
	for out_flap: bool in [false, true]:
		var fan: Dictionary = {}
		# (PT19-7, PT19-6 REDO: the fingers tipped down over the kneecap, so the
		# palm lies on the knee rather than hovering at her waist.)
		_solve_arm(bones, "l", lap, sides["l"] * 0.8 - up * 0.3 - fwd * 0.3, fan,
			(fwd - sides["l"] * 0.1 - up * CROSS_HAND_DROOP).normalized(), sides["l"], -up, true)
		# (Further out and less tipped in than the mom's: her bigger head had the
		# fan 2.5 cm into it in the ending audit.)
		var aim: Vector3 = (up + fwd * 0.25 + sides["r"] * (0.55 if out_flap else -0.15)).normalized()
		_solve_arm(bones, "r", seat_face + sides["r"] * 0.21 + fwd * 0.2 - up * 0.03, sides["r"] - up * 0.6, fan,
			aim, sides["r"], -fwd, true)
		poses["throne_fan_b" if out_flap else "throne_fan_a"] = fan

	# The winners' son (bent by LEANS "skim"): a sidearm skim, the right hand
	# from the hip, drawn back and out, then flung forward low; the left arm
	# out for balance.
	_bend_into(bones, stand, 0.0, false, LEANS["skim"])
	pelvis = _at(bones, "pelvis")
	var shoulder_l: Vector3 = _at(bones, "upperarm_l")
	var skims: Dictionary[String, Array] = {
		"skim_hold": [pelvis + up * 0.12 + fwd * 0.25 + sides["r"] * 0.12, Vector3(0.4, -0.75, 0.15)],
		"skim_back": [pelvis + up * 0.15 - fwd * 0.25 + sides["r"] * 0.38, Vector3(0.45, -0.5, 0.35)],
		"skim_release": [pelvis + up * 0.12 + fwd * 0.45 + sides["r"] * 0.12, Vector3(0.55, -0.55, -0.1)],
	}
	for pose: String in skims:
		var table: Dictionary = {}
		_solve_arm(bones, "r", skims[pose][0], sides["r"] - up * 0.6, table, fwd)
		var aim: Vector3 = skims[pose][1]
		_solve_arm(bones, "l", shoulder_l + (sides["l"] * aim.x + up * aim.y + fwd * aim.z) * reach,
			sides["l"] - up * 0.6, table)
		poses[pose] = table

	# The winners' mom (on the jog's first frame): a stack on the left palm in
	# front of the chest; the right hand takes a bundle from it (HOLD) and flings
	# it out to the side (FLING).
	_bend_into(bones, library.get_animation(&"Jog_Fwd_Loop"), 0.0)
	shoulder_l = _at(bones, "upperarm_l")
	shoulder_r = _at(bones, "upperarm_r")
	var stack: Vector3 = shoulder_l + (-sides["l"] * 0.25 - up * 0.35 + fwd * 0.7) * reach
	for fling: bool in [false, true]:
		var feed: Dictionary = {}
		_solve_arm(bones, "l", stack, sides["l"] - up * 0.8, feed, _carry_hand_aim(fwd, sides["l"]), sides["l"])
		var hand: Vector3 = shoulder_r + (sides["r"] * 0.85 + up * 0.1 + fwd * 0.35) * reach if fling \
			else stack + sides["r"] * 0.1 + up * 0.06
		_solve_arm(bones, "r", hand, sides["r"] - up * 0.7, feed,
			(sides["r"] + fwd).normalized() if fling else (fwd - sides["r"] * 0.5).normalized())
		poses["feed_fling" if fling else "feed_hold"] = feed

## PT13-5: both clavicles turned so the shoulders rise by `degrees` (a sob's
## jerk), in the skeleton's current pose.
func _raise_clavicles(bones: Skeleton3D, sides: Dictionary[String, Vector3], degrees: float,
		toward: Vector3 = Vector3.UP, fresh: bool = false) -> void:
	for side: String in ["l", "r"]:
		var clav: int = bones.find_bone("clavicle_" + side)
		var parent: Basis = _global(bones, bones.get_bone_parent(clav), fresh).basis.orthonormalized()
		var now: Basis = _global(bones, clav, fresh).basis.orthonormalized()
		# (PT19-5: `toward` forward rolls the shoulders forward instead.)
		var axis: Vector3 = sides[side].cross(toward).normalized()
		var raised: Basis = Basis(axis, deg_to_rad(degrees)) * now
		bones.set_bone_pose_rotation(clav, (parent.inverse() * raised).get_rotation_quaternion())
	bones.force_update_all_bone_transforms()

## PT11-4: the bend axis per leaning bone, from the rest skeleton.
func _lean_setup(bones: Skeleton3D) -> void:
	bones.reset_bone_poses()
	var forward: Vector3 = _at(bones, "ball_l") - _at(bones, "foot_l")
	_forward = Vector3(forward.x, 0.0, forward.z).normalized()
	_bend_axis = Vector3.UP.cross(_forward).normalized()
	for bone: String in LEAN_SHARES:
		var index: int = bones.find_bone(bone)
		var parent: Basis = bones.get_bone_global_rest(bones.get_bone_parent(index)).basis.orthonormalized()
		_lean_axes[bone] = (parent.inverse() * _bend_axis).normalized()
	var head: int = bones.find_bone("Head")
	_head_yaw_axis = (bones.get_bone_global_rest(bones.get_bone_parent(head)).basis.orthonormalized().inverse()
		* Vector3.UP).normalized()
	# The body's right: the side of the right upper arm.
	var right: Vector3 = Vector3(signf(_at(bones, "upperarm_r").x - _at(bones, "pelvis").x), 0.0, 0.0)
	_right_turn = 1.0 if _forward.rotated(Vector3.UP, 0.5).dot(right) > 0.0 else -1.0
	print("lean: forward %s, bend axis %s, right %s, head turn sign %+.0f" % [_forward, _bend_axis, right, _right_turn])

## PT15-16 REDO: one leg made straight (knee locked) along `way` from the hip,
## on the skeleton's current pose: local rotations of thigh and calf into
## `table`; the foot and ball keep their rest turn on the straight shin.
func _straight_leg(bones: Skeleton3D, side: String, way: Vector3, table: Dictionary) -> void:
	var thigh: int = bones.find_bone("thigh_" + side)
	var calf: int = bones.find_bone("calf_" + side)
	var foot: int = bones.find_bone("foot_" + side)
	var hip: Vector3 = bones.get_bone_global_pose(thigh).origin
	var knee: Vector3 = bones.get_bone_global_pose(calf).origin
	var dir: Vector3 = way.normalized()
	var upper_global: Basis = Basis(Quaternion((knee - hip).normalized(), dir)) * bones.get_bone_global_pose(thigh).basis
	var lower_global: Basis = upper_global * bones.get_bone_rest(calf).basis
	var along: Vector3 = (lower_global * bones.get_bone_rest(foot).origin).normalized()
	lower_global = Basis(Quaternion(along, dir)) * lower_global
	var parent: Basis = bones.get_bone_global_pose(bones.get_bone_parent(thigh)).basis
	table["thigh_" + side] = (parent.inverse() * upper_global).get_rotation_quaternion()
	table["calf_" + side] = (upper_global.inverse() * lower_global).get_rotation_quaternion()
	for bone: String in ["foot_" + side, "ball_" + side]:
		table[bone] = bones.get_bone_rest(bones.find_bone(bone)).basis.get_rotation_quaternion()

## PT19-6: one leg bent at the knee on the skeleton's current pose: the thigh
## turned so the knee lies toward `knee_at` (its length kept), the shin along
## `shin` from there; local rotations of thigh and calf into `table`, the foot
## and ball at their rest turn on the shin. Returns where the knee ends.
## PT19-7: `toe` not zero turns the foot so its heel-to-ball line runs along it
## (pointed), the ball at its rest turn on the foot.
func _bent_leg(bones: Skeleton3D, side: String, knee_at: Vector3, shin: Vector3, table: Dictionary,
		toe: Vector3 = Vector3.ZERO) -> Vector3:
	var thigh: int = bones.find_bone("thigh_" + side)
	var calf: int = bones.find_bone("calf_" + side)
	var foot: int = bones.find_bone("foot_" + side)
	var thigh_now: Transform3D = _chain(bones, "thigh_" + side)
	var hip: Vector3 = thigh_now.origin
	var knee: Vector3 = _chain(bones, "calf_" + side).origin
	var dir: Vector3 = (knee_at - hip).normalized()
	var upper_global: Basis = Basis(Quaternion((knee - hip).normalized(), dir)) * thigh_now.basis
	var lower_global: Basis = upper_global * bones.get_bone_rest(calf).basis
	var along: Vector3 = (lower_global * bones.get_bone_rest(foot).origin).normalized()
	lower_global = Basis(Quaternion(along, shin.normalized())) * lower_global
	var parent: Basis = _chain(bones, bones.get_bone_name(bones.get_bone_parent(thigh))).basis
	table["thigh_" + side] = (parent.inverse() * upper_global).get_rotation_quaternion()
	table["calf_" + side] = (upper_global.inverse() * lower_global).get_rotation_quaternion()
	for bone: String in ["foot_" + side, "ball_" + side]:
		table[bone] = bones.get_bone_rest(bones.find_bone(bone)).basis.get_rotation_quaternion()
	if toe != Vector3.ZERO:
		var foot_global: Basis = lower_global * bones.get_bone_rest(foot).basis
		var heel_ball: Vector3 = (foot_global * bones.get_bone_rest(bones.find_bone("ball_" + side)).origin).normalized()
		foot_global = Basis(Quaternion(heel_ball, toe.normalized())) * foot_global
		table["foot_" + side] = (lower_global.inverse() * foot_global).get_rotation_quaternion()
	var placed: Vector3 = hip + dir * hip.distance_to(knee)
	print("  cross %s: hip %s, knee %s, ankle %s" % [side, hip, placed, placed + shin.normalized() * knee.distance_to(
		_chain(bones, "foot_" + side).origin)])
	return placed

## `turn` (a body bone's local rotation) bent forward by its share of `lean`
## (a LEANS entry) at `share` (0..1) through the clip.
func _leaned(bone: String, turn: Quaternion, lean: Array, share: float) -> Quaternion:
	if not LEAN_SHARES.has(bone):
		return turn
	var total: float = float(lean[0]) + float(lean[1]) * sin(share * TAU * float(lean[2]))
	var degrees: float = total * LEAN_SHARES[bone] + (float(lean[3]) if bone == "Head" else 0.0)
	return Quaternion(_lean_axes[bone], deg_to_rad(degrees)) * turn

## PT4-7 (PT4-6 REDO): in the carry poses the hand is tipped back at the wrist so
## the fingers point forward (a little inward) and only slightly up, palms under
## the bundle. With the hand straight along the forearm the fingers stood 3-6 cm
## up into the bundle's front face. Direction in skeleton space.
## PT10-10: palms up (see _palm_up_roll), the hand nearly level and turned in
## further, so the two hands make a flat shelf under the bundle.
const CARRY_HAND_RISE_DEG: float = 4.0
const CARRY_HAND_INWARD: float = 0.55

func _carry_hand_aim(forward: Vector3, outward: Vector3) -> Vector3:
	var flat: Vector3 = (forward - outward * CARRY_HAND_INWARD).normalized()
	var rise: float = deg_to_rad(CARRY_HAND_RISE_DEG)
	return (flat * cos(rise) + Vector3.UP * sin(rise)).normalized()

## Poses the body (not the arms) as `clip` at `t`: rotations only, which is all
## the arm IK needs to know where the shoulders and head are.
## `rest_fill` and `lean` as the CLIPS row of that name would apply them.
func _bend_into(bones: Skeleton3D, clip: Animation, t: float, rest_fill: bool = false,
		lean: Array = []) -> void:
	bones.reset_bone_poses()
	for bone: String in BONES:
		if not ARM_BONES.has(bone):
			var turn: Quaternion = _rotation_at(clip, bone, t)
			if rest_fill and _track(clip, bone, Animation.TYPE_ROTATION_3D) < 0:
				turn = _source_rest.get(bone, Quaternion.IDENTITY)
			if not lean.is_empty():
				turn = _leaned(bone, turn, lean, 0.0)
			bones.set_bone_pose_rotation(bones.find_bone(bone), turn)
	bones.force_update_all_bone_transforms()

## Two-bone IK for one arm on the skeleton's CURRENT pose (arms at rest): writes
## local rotations for clavicle (unchanged), upper arm, forearm and hand
## (unchanged, or turned so the fingers point along `hand_aim` when it is not
## zero) into `table`.
##
## PT10-10: `palm_outward` not zero (the arm's outward direction) also turns the
## palm to face up: most of the turn at the forearm (round its own length, so
## the wrist stays put), the rest at the hand round its aim.
func _solve_arm(bones: Skeleton3D, side: String, target: Vector3, pole: Vector3, table: Dictionary,
		hand_aim: Vector3 = Vector3.ZERO, palm_outward: Vector3 = Vector3.ZERO,
		palm_want: Vector3 = Vector3.UP, fresh: bool = false) -> void:
	var clav: int = bones.find_bone("clavicle_" + side)
	var upper: int = bones.find_bone("upperarm_" + side)
	var lower: int = bones.find_bone("lowerarm_" + side)
	var hand: int = bones.find_bone("hand_" + side)
	var shoulder: Transform3D = _global(bones, upper, fresh)
	var s: Vector3 = shoulder.origin
	var e: Vector3 = _global(bones, lower, fresh).origin
	var w: Vector3 = _global(bones, hand, fresh).origin
	var l1: float = s.distance_to(e)
	var l2: float = e.distance_to(w)
	var reach: Vector3 = target - s
	var d: float = clampf(reach.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var u: Vector3 = reach.normalized()
	var a: float = acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var v: Vector3 = (pole - u * pole.dot(u)).normalized()
	var elbow: Vector3 = s + l1 * (u * cos(a) + v * sin(a))
	var wrist: Vector3 = s + u * d
	var upper_global: Basis = Basis(Quaternion((e - s).normalized(), (elbow - s).normalized())) * shoulder.basis
	var clav_global: Basis = _global(bones, clav, fresh).basis
	var lower_rest: Transform3D = bones.get_bone_rest(lower)
	var lower_global: Basis = upper_global * lower_rest.basis
	var along: Vector3 = (lower_global * bones.get_bone_rest(hand).origin).normalized()
	lower_global = Basis(Quaternion(along, (wrist - elbow).normalized())) * lower_global
	var palm: Vector3 = Vector3.ZERO
	if hand_aim != Vector3.ZERO and palm_outward != Vector3.ZERO:
		palm = _palm_normal(bones, side, palm_outward)
		var fore_axis: Vector3 = (wrist - elbow).normalized()
		var best: float = -INF
		var best_deg: float = 0.0
		for step: int in 72:
			var deg: float = -180.0 + step * 5.0
			var rolled: Basis = Basis(fore_axis, deg_to_rad(deg)) * lower_global
			var up_dot: float = (_aimed_hand(bones, side, rolled, hand_aim) * palm).normalized().dot(palm_want)
			# A small cost per degree: of two near-equal rolls, the smaller twist.
			var score: float = up_dot - absf(deg) * 0.0004
			if score > best:
				best = score
				best_deg = deg
		lower_global = Basis(fore_axis, deg_to_rad(best_deg)) * lower_global
		print("  carry %s: forearm roll %+.0f deg, palm up %.2f" % [side, best_deg, best + absf(best_deg) * 0.0004])
	table["clavicle_" + side] = bones.get_bone_pose_rotation(clav)
	table["upperarm_" + side] = (clav_global.inverse() * upper_global).get_rotation_quaternion()
	table["lowerarm_" + side] = (upper_global.inverse() * lower_global).get_rotation_quaternion()
	table["hand_" + side] = bones.get_bone_rest(hand).basis.get_rotation_quaternion()
	if hand_aim != Vector3.ZERO:
		# The hand's length axis: wrist to the middle finger's first joint.
		var finger: int = bones.find_bone("middle_01_" + side)
		var axis_local: Vector3 = Vector3.UP if finger < 0 else bones.get_bone_rest(finger).origin.normalized()
		var hand_global: Basis = lower_global * bones.get_bone_rest(hand).basis
		var axis: Vector3 = (hand_global * axis_local).normalized()
		hand_global = Basis(Quaternion(axis, hand_aim.normalized())) * hand_global
		if palm != Vector3.ZERO:
			# What the forearm's 5-degree steps left: a roll round the aim.
			var aim: Vector3 = hand_aim.normalized()
			var now: Vector3 = hand_global * palm
			now = (now - aim * now.dot(aim)).normalized()
			var want: Vector3 = (palm_want - aim * aim.dot(palm_want)).normalized()
			var angle: float = now.signed_angle_to(want, aim)
			hand_global = Basis(aim, angle) * hand_global
			print("  carry %s: hand roll %+.0f deg" % [side, rad_to_deg(angle)])
		table["hand_" + side] = (lower_global.inverse() * hand_global).get_rotation_quaternion()

## The hand's global basis with the forearm at `lower_global` and the hand's
## length turned (shortest arc) to `hand_aim`, as _solve_arm does.
func _aimed_hand(bones: Skeleton3D, side: String, lower_global: Basis, hand_aim: Vector3) -> Basis:
	var hand: int = bones.find_bone("hand_" + side)
	var finger: int = bones.find_bone("middle_01_" + side)
	var axis_local: Vector3 = Vector3.UP if finger < 0 else bones.get_bone_rest(finger).origin.normalized()
	var hand_global: Basis = lower_global * bones.get_bone_rest(hand).basis
	var axis: Vector3 = (hand_global * axis_local).normalized()
	return Basis(Quaternion(axis, hand_aim.normalized())) * hand_global

## PT10-10: the palm's normal in the hand bone's own space: across the knuckles
## (pinky to index) crossed with the hand's length, on the side the thumb's tip
## curls toward. Also checked against the rest stance (arms hanging, palms in):
## both are printed so a rebuild shows if they disagree.
func _palm_normal(bones: Skeleton3D, side: String, outward: Vector3) -> Vector3:
	var hand: int = bones.find_bone("hand_" + side)
	var across: Vector3 = bones.get_bone_rest(bones.find_bone("index_01_" + side)).origin \
		- bones.get_bone_rest(bones.find_bone("pinky_01_" + side)).origin
	var length: Vector3 = bones.get_bone_rest(bones.find_bone("middle_01_" + side)).origin.normalized()
	var n: Vector3 = length.cross(across).normalized()
	var thumb: Transform3D = Transform3D.IDENTITY
	for bone: String in ["thumb_01_", "thumb_02_", "thumb_03_", "thumb_04_leaf_"]:
		var b: int = bones.find_bone(bone + side)
		if b >= 0:
			thumb = thumb * bones.get_bone_rest(b)
	var by_thumb: float = n.dot(thumb.origin.normalized())
	var by_rest: float = (bones.get_bone_global_rest(hand).basis.orthonormalized() * n).dot(-outward)
	print("  palm %s: thumb side %+.2f, faces in at rest %+.2f" % [side, by_thumb, by_rest])
	return n * (1.0 if by_thumb >= 0.0 else -1.0)

## Root travel per second of a root-motion clip, library metres.
func _travel(clip: Animation) -> float:
	var track: int = _track(clip, "root", Animation.TYPE_POSITION_3D)
	if track < 0 or clip.length <= 0.0:
		return 0.0
	var first: Vector3 = clip.position_track_interpolate(track, 0.0)
	var last: Vector3 = clip.position_track_interpolate(track, clip.length)
	return first.distance_to(last) / clip.length

func _rotation_at(clip: Animation, bone: String, t: float) -> Quaternion:
	var track: int = _track(clip, bone, Animation.TYPE_ROTATION_3D)
	return Quaternion.IDENTITY if track < 0 else clip.rotation_track_interpolate(track, t)

func _position_at(clip: Animation, bone: String, t: float) -> Vector3:
	var track: int = _track(clip, bone, Animation.TYPE_POSITION_3D)
	return Vector3.ZERO if track < 0 else clip.position_track_interpolate(track, t)

func _track(clip: Animation, bone: String, kind: Animation.TrackType) -> int:
	for i: int in clip.get_track_count():
		if clip.track_get_type(i) == kind and String(clip.track_get_path(i)).get_slice(":", 1) == bone:
			return i
	return -1

## Where a bone is in the skeleton's current pose (the rest pose unless _bend_into).
func _at(bones: Skeleton3D, bone: String) -> Vector3:
	return bones.get_bone_global_pose(bones.find_bone(bone)).origin

## PT19-5: a bone's global pose composed from the local poses, parent by
## parent (the Skeleton3D's own cache is not refreshed for a skeleton outside the
## tree once a pose is set after a read).
func _chain(bones: Skeleton3D, bone: String) -> Transform3D:
	var at: Transform3D = Transform3D.IDENTITY
	var index: int = bones.find_bone(bone)
	while index >= 0:
		at = bones.get_bone_pose(index) * at
		index = bones.get_bone_parent(index)
	return at

## A bone's global pose: composed afresh (`fresh`, PT19-5) or the skeleton's cache
## (what every pose before PT19-5 was solved on; kept so they do not change).
func _global(bones: Skeleton3D, index: int, fresh: bool) -> Transform3D:
	return _chain(bones, bones.get_bone_name(index)) if fresh else bones.get_bone_global_pose(index)

## Hip to ankle, rest pose.
func _leg(bones: Skeleton3D) -> float:
	return _at(bones, "thigh_l").distance_to(_at(bones, "calf_l")) \
		+ _at(bones, "calf_l").distance_to(_at(bones, "foot_l"))

func _read(path: String) -> Node:
	if not FileAccess.file_exists(path):
		push_error("missing %s (extract the Quaternius zips into autobuild/Incoming/x/, D10)" % path)
		return null
	var reader: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var failed: Error = reader.append_from_file(path, state)
	if failed != OK:
		push_error("could not read %s (%d)" % [path, failed])
		return null
	return reader.generate_scene(state)

func _find(root: Node, kind: String) -> Node:
	if root.is_class(kind):
		return root
	var found: Array[Node] = root.find_children("*", kind, true, false)
	return null if found.is_empty() else found[0]

## The path from `top` down to `node` (neither needs to be in the tree).
func _path_from(top: Node, node: Node) -> NodePath:
	var names: PackedStringArray = PackedStringArray()
	var walk: Node = node
	while walk != null and walk != top:
		names.insert(0, String(walk.name))
		walk = walk.get_parent()
	return NodePath("/".join(names))
