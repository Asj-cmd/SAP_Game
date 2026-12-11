class_name EndSet
extends Node3D
## The two sets of the match end sequence (PT6-11), built at the start of the
## sequence and freed when it ends. Never in LevelDef, collision or the sim;
## nothing here is read by a rule.
##
## SQUALOR (PT10-11, PT12-2), on the pavement in front of the losing family's own
## house, at the street kerb: they sit on their belongings (cardboard boxes, their
## old armchair), with their sofa (the teddy bear on it), the TV on a box, an open
## box, a metal bin with a small fire and instant-noodle cups about them, and a
## SOLD board on a tall post in their front lawn behind the railings. The street's
## own hydrant and mailbox (ExteriorBuilder) stand among them; the layout leaves
## their spots clear.
## LUXURY, on the winners' back lawn: a pool, two armchairs (a winner sits in
## one, cash on the other), a gold bathtub, two potted plants, two piles of cash
## bundles and a rain of bundles that lands on the lawn, never in the pool, and
## stays there.
##
## PT12-2: fewer, better props. Every piece of furniture, the boxes, the tub, the
## plants and the bin are Kenney Furniture Kit pieces (CC0, `res://art/props/kenney/`),
## placed from the tables SQUALOR_PROPS / LUXURY_PROPS (`props`, which the
## clipping test reads too), merged into this set's meshes in the colours below
## by their surface names (KENNEY_COLOURS, or a per-piece override). The pack has
## no pool, noodle cup or sign: the pool is one code-built mesh (chamfered coping,
## tiled inner wall, water under the coping), the cups and the sign stay small
## primitives.
##
## The set's own frame: origin at the middle of the family's row (at the feet),
## +Z toward the camera (SQUALOR: out of the lot to the road; LUXURY: out of the
## house's back wall), +X = UP x out. Every prop is placed in that frame, so the
## set is the same on both lots (the houses are point-symmetric).
## Static props are merged into one mesh per material; the fire, smoke and the
## cash rain move in `advance`. Colours are the constants below (one file).

enum Kind { SQUALOR, LUXURY }

## What each family member does, by slot (slot % 4: 0 dad, 1 mom, 2 daughter,
## 3 son; slot 3 only at 4v4), per set. PT13-5 (REVIEW): the figures move about.
## Losers: the dad sobs into his hands and slurps from a noodle cup on his box;
## the mom pitches the sofa to a car that pulls up at the kerb; the daughter
## toasts one noodle on a stick over the bin fire; the son rides the SOLD board
## down the road like a sledge. Winners: the dad runs, dives onto the cash pile
## and swims in it (the money angel); the mom jogs a lap round the pool flinging
## bundles out like bird seed; the daughter sweeps a cash cannon over everyone;
## the son skims bundles across the pool. Where they are is `pose_at` (a pure
## function of the scene's time), what they play `clip_at`.
const SQUALOR_ROLES: Array[StringName] = [&"noodle_sob", &"sell_sofa", &"toast_noodle", &"sign_sledge"]
const LUXURY_ROLES: Array[StringName] = [&"money_angel", &"victory_laps", &"cash_cannon", &"skim"]
## The drawn heights the pure paths and bundle plans assume per slot (STYLE.md
## §2.2: dad, mom, elder child, younger child).
const SLOT_HEIGHTS: Array[float] = [180.0, 176.0, 160.0, 145.0]
## Where each slot starts in the set's frame (x, z) and which way it faces
## (moving roles: `pose_at`).
## SQUALOR (PT10-11): the row along the pavement, the kerb's inner edge at
## SQUALOR_KERB; the street hydrant stands at SQUALOR_HYDRANT. PT13-5: the son
## starts on the road (his board, SLEDGE_*).
const SQUALOR_SPOTS: Array[Vector2] = [Vector2(60, 0), Vector2(-225, 30), Vector2(250, 0), Vector2(430, 150)]
const SQUALOR_FACES: Array[Vector2] = [Vector2(0.1, 1), Vector2(-0.8, 0.6), Vector2(-1, 0.25), Vector2(-1, 0)]
## Where the street is in the SQUALOR frame (GreyBoxMain places the frame from
## ExteriorBuilder's street): the railings' line, the kerb's inner edge, the
## hydrant and the mailbox (x, z). Props keep clear of them.
const SQUALOR_RAILING: float = -140.0
const SQUALOR_KERB: float = 66.0
const SQUALOR_HYDRANT: Vector2 = Vector2(-155.0, 50.0)
const SQUALOR_MAILBOX: Vector2 = Vector2(150.0, -78.0)
## The SOLD board: its post's foot (x, z: in the front lawn behind the railings),
## how far below the pavement the lawn is, the post's height, the board's size
## and how far the board's bottom clears the railings' piers (232 over the lawn).
const SOLD_FOOT: Vector2 = Vector2(-90.0, -235.0)
const SOLD_LAWN_DROP: float = 12.0
const SOLD_POST: float = 372.0
const SOLD_BOARD: Vector2 = Vector2(170.0, 92.0)
const SOLD_BOARD_BOTTOM: float = 250.0
## LUXURY (PT13-5): the dad's run start, the mom's lap start (the right side's
## near end), the daughter's spot, the son's spot on the far coping's middle
## near its left end, skimming along the pool (the redo: on the pool's left end
## the push-in cut him off).
## PT14-3: the dad's lane (and his bed pile) 60 back from PT13-5's -40, so his
## arms swept out on the pile stay clear of the mom's flinging arm on the lap's
## far side (it reaches 90 to her right, toward the house).
## PT14-4 (REVIEW): the dad's lane and bed moved to the pool's right, past x 480
## and back by the house's corner (z -350); he runs in from the right (-x), so
## the mom's lap (LAP_START) never passes between the camera and him.
## PT14-4 redo (REVIEW): the daughter 390,-40 -> 190,-80 (in front of plant_r):
## at 390 she stood on the camera's line to the lying dad and hid his middle; at
## 190 she is ~15 degrees right of the shot's middle and he starts at ~22
## (camera 580-700 out).
const LUXURY_SPOTS: Array[Vector2] = [Vector2(835, -350), Vector2(347, 412), Vector2(190, -80), Vector2(-220, 178)]
const LUXURY_FACES: Array[Vector2] = [Vector2(-1, 0), Vector2(0, -1), Vector2(-1, 0.35), Vector2(1, 0.35)]

## PT13-5: the losers' street. The road's top in the set frame (the set's origin
## is the pavement's top), the car that pulls up by the mom (the street's
## sedan): its lane (middle, z), its front's x at the start, how far it drives
## before it stops, and when; its size when the model is missing.
const ROAD_Y: float = ExteriorBuilder.ROAD_LIFT - ExteriorBuilder.PAVEMENT_RISE
const CAR_MODEL: String = "res://art/props/kenney/car_sedan.glb"
const CAR_SIZE: Vector3 = Vector3(180.0, 145.0, 450.0)
const CAR_LANE: float = 170.0
const CAR_FROM: float = -430.0
## (Redo: it stops with its driver's door by the mom, not just its nose in shot.)
const CAR_DRIVE: float = 330.0
const CAR_STOP_AT: float = 3.0
## The son's ride: the board's lane (z), where it starts (x), its speed down the
## road (-x), when it loops back (off shot, after the shot ends), its thickness.
const SLEDGE_LANE: float = 150.0
const SLEDGE_FROM: float = 430.0
## (PT14-4: doubling the speed runs the board into the stopped car; kept.)
const SLEDGE_SPEED: float = 100.0
const SLEDGE_LOOP: float = 8.0
const SLEDGE_THICK: float = 3.0
## PT14-4 (REVIEW): he sits ON the board leaning back like a sledger, knees
## up, feet forward: the `sit` clip tipped SLEDGE_PITCH degrees about his side
## axis at the feet (the crouch pitched him head first off the board's front).
## Measured tipped (tools/end_pose_probe.gd --pitch=-52, at 145 tall): his
## lowest vertex (a heel; the seat 5.7 above it) this share of his height below
## his origin, his pelvis this share behind it; his pelvis rides over the
## board's middle. The board's white face and word stand SLEDGE_FACE over its top.
const SLEDGE_PITCH: float = -52.0
const SLEDGE_FEET: float = 0.1014
const SLEDGE_SEAT_BACK: float = 0.2938
const SLEDGE_FACE: float = 1.0
## His drawn body tipped (cm at 145 tall, his heading's space: x left, y up, z
## ahead, about his feet; measured over the clip), for the clearance test.
const SLEDGE_BODY: AABB = AABB(Vector3(-21.6, -14.7, -111.6), Vector3(40.5, 90.0, 118.1))
## The winners' mom: her lap round the pool, LAP_MARGIN outside the coping,
## corners LAP_RADIUS round, LAP_SPEED along it (from LUXURY_SPOTS[1], up the
## right side, across the far side, down the left side: she never crosses in
## front of the camera in the shot's 6 s), LAP_START cm along it at the scene's
## start (the redo: at 222 from 0 she was off shot on the left side by 9 s; now
## she is on the far side). The jog clip's no-slide speed at the model's size
## (figure_anims.json `feed` / `jog` stride_speed).
const LAP_MARGIN: float = 45.0
const LAP_RADIUS: float = 70.0
## PT14-4: she starts on the far side just left of the dad's bed on screen
## (x 151) and runs away from him (-x), slower (190 -> 140) so the shot's 6 s end
## on the left side, before the near side in front of the camera.
const LAP_SPEED: float = 140.0
const LAP_START: float = 460.0
const JOG_STRIDE: float = 524.8
## Her bundles leave the right hand at these times of the feed clip (its two
## flings per stride, FEED_EVERY long), from about here (shares of her height:
## right, up, forward), flung out to her right (outside the lap) and back,
## fluttering down for FEED_FLIGHT.
const FEED_EVERY: float = 0.933
const FEED_RELEASES: Array[float] = [0.2, 0.667]
const FEED_HAND: Vector3 = Vector3(0.36, 0.72, 0.12)
const FEED_THROW: Vector2 = Vector2(100.0, -30.0)
const FEED_FLIGHT: float = 0.8
## PT14-3: her drawn reach while she flings: her right arm goes this far out to
## her right (measured: 89 at the fling), this high (cm at 176 tall). Her
## running body is a FIGURE_RADIUS square. Nothing that rests on the lawn
## (rain, flung bundles) comes to rest within LAP_KEEP of her lap's line.
const FEED_REACH: float = 90.0
const FEED_ARM_Y: Vector2 = Vector2(95.0, 135.0)
const LAP_KEEP: float = 55.0
## PT14-3 (REVIEW): the winners' dad runs, dives and lands on his belly on the
## bed pile. Stands ANGEL_WAIT, runs to ANGEL_TAKEOFF_X (x; his lane is
## LUXURY_SPOTS[0].y) in ANGEL_RUN, then flies ANGEL_JUMP: his pelvis on an arc
## from ANGEL_TAKEOFF_HIP (share of height: on his toes, leaning) up ANGEL_ARC
## over the straight line (about 60 above his standing hips) and down onto the
## pile, the body straight, arms overhead (the `angel` clip held at
## ANGEL_POSE_AT) and pitching forward from ANGEL_PITCH0 degrees to face down.
## He lands with his belly ANGEL_REST over the top layer, his origin ANGEL_BACK
## behind the pile's middle, and sweeps his arms there (`angel` played forward
## and back between ANGEL_POSE_AT and ANGEL_SWEEP_TO, ANGEL_SWEEP_TIME each way:
## overhead to out wide, the money angel). No bounce (D2).
const ANGEL_WAIT: float = 0.25
const ANGEL_RUN: float = 0.55
const ANGEL_TAKEOFF_X: float = 685.0
const ANGEL_JUMP: float = 0.65
const ANGEL_ARC: float = 63.0
const ANGEL_TAKEOFF_HIP: float = 0.472
const ANGEL_PITCH0: float = 20.0
const ANGEL_POSE_AT: float = 0.4
const ANGEL_SWEEP_TO: float = 0.8
const ANGEL_SWEEP_TIME: float = 0.8
const ANGEL_REST: float = 0.5
## (PT14-4: 15 -> 20 with the longer bed, so pelvis to knees lie on its top
## layer; only the shins pass its end.)
const ANGEL_BACK: float = 20.0
## Measured on the dad in the `angel` clip (tools/end_pose_probe.gd), his own
## space (x left, y up, z ahead; the clip lays him face down about his origin),
## cm at 180 tall: his pelvis joint at ANGEL_POSE_AT; his belly, the lowest
## point inside the top layer's width over the whole sweep; his toes (the
## lower ball joint) at ANGEL_POSE_AT.
const ANGEL_PELVIS: Vector3 = Vector3(0.0, -15.1, -9.0)
const ANGEL_BELLY: float = 35.4
const ANGEL_TOES: Vector3 = Vector3(0.0, -20.3, -97.6)
## His drawn body as boxes (same space, cm at 180). Diving (ANGEL_POSE_AT):
## torso and head, legs, arms overhead. Lying, over the whole sweep: the body
## with the arms inside 42 either side (lowest: the belly), and each arm out
## past 42 (it dips to -40.2 only out there, over the bottom layer or the lawn).
const ANGEL_DIVE_BODY: Array[AABB] = [
	AABB(Vector3(-22.3, -35.3, -5.0), Vector3(37.9, 57.8, 104.5)),
	AABB(Vector3(-23.1, -33.1, -98.2), Vector3(39.6, 37.6, 101.9)),
	AABB(Vector3(-33.1, -34.1, 42.7), Vector3(64.3, 41.8, 71.0)),
]
const ANGEL_LYING_BODY: Array[AABB] = [
	AABB(Vector3(-42.0, -35.4, -98.6), Vector3(84.0, 74.4, 217.0)),
	AABB(Vector3(42.0, -40.2, 34.0), Vector3(59.0, 57.3, 76.0)),
	AABB(Vector3(-101.0, -40.2, 34.0), Vector3(59.0, 57.3, 76.0)),
]
## The winners' daughter: her heading sweeps CANNON_SWEEP degrees either side
## of her face every CANNON_SWEEP_TIME; a bundle leaves the muzzle (shares of
## her height: right, up, forward) every CANNON_EVERY from CANNON_FIRST, at
## CANNON_RANGES (cycled; a shot that would land on a prop tries the others)
## in CANNON_FLIGHT, an arc CANNON_ARC high. Into the water: it sinks.
const CANNON_SWEEP: float = 40.0
const CANNON_SWEEP_TIME: float = 2.4
const CANNON_EVERY: float = 0.45
const CANNON_FIRST: float = 0.3
const CANNON_MUZZLE: Vector3 = Vector3(0.05, 0.5, 0.62)
const CANNON_RANGES: Array[float] = [330.0, 260.0, 390.0, 300.0, 220.0]
const CANNON_FLIGHT: float = 0.8
const CANNON_ARC: float = 70.0
## The winners' son: one skim every SKIM_EVERY (the clip's length), the bundle
## leaving his hand (shares: right, up, forward) at SKIM_RELEASE, then hopping
## SKIM_HOPS across the water (length cm, seconds, apex cm; the first from the
## hand down to the water), then sinking for SKIM_SINK.
const SKIM_EVERY: float = 1.2
const SKIM_RELEASE: float = 0.48
const SKIM_HAND: Vector3 = Vector3(0.14, 0.5, 0.3)
const SKIM_HOPS: Array[Vector3] = [Vector3(150.0, 0.36, 10.0), Vector3(125.0, 0.28, 22.0),
	Vector3(95.0, 0.22, 13.0), Vector3(60.0, 0.16, 6.0)]
const SKIM_SINK: float = 0.4
## The next bundle shows in his hand again this far into the throw.
const SKIM_RELOAD: float = 0.95
## A sinking bundle goes this far under the water and is gone.
const SINK_DEPTH: float = 30.0
## The baked cash bundle's size (cm), the default for footprints and plans.
const BUNDLE_SIZE: Vector3 = Vector3(44.0, 17.1, 26.4)
## PT14-3: bundles in a pile stand PILE_GAP apart side by side (no random
## turn), and each layer's bottom LAYER_GAP over the one below, so no two touch.
const PILE_GAP: float = 1.0
const LAYER_GAP: float = 0.5

## Colours (albedo, roughness, metallic).
const COLOURS: Dictionary[StringName, Array] = {
	&"cardboard": [Color(0.62, 0.46, 0.29), 0.9, 0.0],
	&"tape": [Color(0.76, 0.64, 0.45), 0.6, 0.0],
	&"chrome": [Color(0.62, 0.63, 0.64), 0.4, 0.6],
	&"steel": [Color(0.36, 0.38, 0.41), 0.45, 0.7],
	&"dark": [Color(0.1, 0.1, 0.1), 0.8, 0.0],
	&"bin": [Color(0.42, 0.43, 0.42), 0.55, 0.5],
	&"ash": [Color(0.16, 0.14, 0.13), 1.0, 0.0],
	&"wood": [Color(0.42, 0.3, 0.19), 0.85, 0.0],
	&"white": [Color(0.94, 0.93, 0.9), 0.6, 0.0],
	&"red": [Color(0.74, 0.12, 0.1), 0.6, 0.0],
	&"blanket": [Color(0.33, 0.38, 0.5), 0.95, 0.0],
	&"noodle": [Color(0.93, 0.83, 0.5), 0.8, 0.0],
	# PT12-2 redo: the coping read pure white and the water a flat glaring blue
	# slab in the sun; warmer grey stone, deeper rougher water.
	&"stone": [Color(0.72, 0.69, 0.63), 0.85, 0.0],
	&"water": [Color(0.1, 0.38, 0.5), 0.35, 0.0],
	&"teak": [Color(0.55, 0.38, 0.22), 0.7, 0.0],
	&"cushion": [Color(0.96, 0.95, 0.9), 0.85, 0.0],
	&"gold": [Color(1.0, 0.8, 0.32), 0.25, 0.65],
	&"foam": [Color(0.98, 0.98, 0.97), 0.9, 0.0],
	&"shades": [Color(0.04, 0.04, 0.05), 0.15, 0.2],
	&"leaf": [Color(0.28, 0.42, 0.22), 0.8, 0.0],
	&"pot": [Color(0.86, 0.84, 0.8), 0.5, 0.0],
	# PT10-11: the losers' furniture, faded.
	&"armchair": [Color(0.45, 0.37, 0.3), 0.95, 0.0],
	&"sofa": [Color(0.5, 0.44, 0.27), 0.95, 0.0],
	&"shade": [Color(0.9, 0.85, 0.72), 0.85, 0.0],
	&"bear": [Color(0.58, 0.41, 0.25), 1.0, 0.0],
	&"screen": [Color(0.12, 0.13, 0.13), 0.3, 0.0],
	# PT12-2: the pool's tiled inner wall, and the drink.
	&"tile": [Color(0.78, 0.88, 0.9), 0.35, 0.0],
	&"glass": [Color(0.85, 0.9, 0.88), 0.1, 0.0],
	&"drink": [Color(0.95, 0.62, 0.2), 0.3, 0.0],
}
## PT10-11: per-piece surface colours for the losers' furniture (over KENNEY_COLOURS).
const NO_COLOURS: Dictionary[String, StringName] = {}
const SHABBY_ARMCHAIR: Dictionary[String, StringName] = {"fabric": &"armchair", "wood": &"wood"}
const SHABBY_SOFA: Dictionary[String, StringName] = {"fabric": &"sofa", "wood": &"wood"}
const SHABBY_TV: Dictionary[String, StringName] = {"screen": &"screen", "wood": &"wood"}
const SHABBY_BEAR: Dictionary[String, StringName] = {"fabric": &"bear", "screen": &"dark"}
const SHABBY_BIN: Dictionary[String, StringName] = {"steel": &"bin", "painted": &"ash"}

## PT12-2: the props of each set, in the set's frame. Each row: the Kenney
## `file`; `at` (x, z) its base centre, `y` how high its base is, `turn`
## (degrees about UP); its size: `scale` (of the imported size), `width` (x, cm,
## kept in proportion), `size` (cm, stretched) or `seat` (the armchair's seat
## height, cm); `colours` per surface (else KENNEY_COLOURS); `on` names an earlier
## row it rests on (then `at` / `y` / `turn` are relative to it and `y` is a
## share of its height).
const SQUALOR_PROPS: Array[Dictionary] = [
	{"name": "sofa", "file": "sofa", "at": Vector2(-385, -80), "turn": 6.0, "width": 170.0, "colours": SHABBY_SOFA},
	{"name": "bear", "file": "bear", "on": "sofa", "at": Vector2(45, 4), "y": 0.42, "turn": -20.0, "scale": 1.0,
		"colours": SHABBY_BEAR},
	{"name": "tv_box", "file": "cardboard_box", "at": Vector2(-185, -88), "turn": -8.0, "size": Vector3(62, 48, 54)},
	{"name": "tv", "file": "tv_vintage", "on": "tv_box", "at": Vector2(0, 2), "y": 1.0, "turn": -6.0, "scale": 0.8,
		"colours": SHABBY_TV},
	{"name": "open_box", "file": "cardboard_box_open", "at": Vector2(410, -84), "turn": 12.0,
		"size": Vector3(52.0 * 37.2 / 21.3, 40, 46)},
	{"name": "bin", "file": "trashcan", "at": Vector2(168, 40), "turn": 10.0, "scale": 1.0, "colours": SHABBY_BIN},
]
const LUXURY_PROPS: Array[Dictionary] = [
	{"name": "spare_chair", "file": "lounge_chair", "at": Vector2(-470, -90), "turn": 18.0, "seat": 40.0},
	{"name": "plant_l", "file": "potted_plant", "at": Vector2(-250, -170), "scale": 1.3},
	{"name": "plant_r", "file": "potted_plant", "at": Vector2(250, -200), "scale": 1.3},
]
## The cash piles on the winners' lawn (x, z, turn degrees, bottom layer count,
## layers) and the one on the spare armchair's seat. PT12-2: two piles (the third
## and the two stacks on the pool's rim are gone).
## PT13-5: the first is the dad's "bed" (he dives onto it, its long side along
## his run, x), the second moved off the mom's lap.
## PT14-3: both moved back with the dad's lane (the bed 10 left, clear of the
## right plant).
## PT14-4 (REVIEW): the bed 5 long (`base`, along his length) x 4 wide (`wide`),
## so he lies on it chest to knees, beside the pool past x 480 with his lane.
const LUXURY_PILES: Array[Dictionary] = [
	{"name": "bed", "at": Vector2(500, -350), "turn": 0.0, "base": 5, "wide": 4, "layers": 2},
	{"at": Vector2(-110, -205), "turn": -20.0, "base": 3, "layers": 2},
	# PT13-5: one bundle (a 2 x 2 pile of the real 44 cm bundles hung off the
	# seat; the test had measured it with a toy bundle size).
	{"on": "spare_chair", "base": 1, "layers": 1},
]
## How near a figure's middle may come to a prop it does not use (its drawn
## body's half width, about), for the clipping test and the layout.
const FIGURE_RADIUS: float = 24.0
## The noodle cups on the pavement (x, z), and one tipped over in the gutter.
const CUPS: Array[Vector2] = [Vector2(-110, 42), Vector2(225, 55), Vector2(-40, 50)]

## PT7-5: the Kenney pieces, and which colour above each of their surface names
## (the names import_asset.gd gave them, see each .source.json) takes.
const KENNEY_DIR: String = "res://art/props/kenney/"
const KENNEY_COLOURS: Dictionary[String, StringName] = {
	"cardboard": &"cardboard", "cardboard_dark": &"tape",
	"fabric": &"cushion", "wood": &"teak",
	"enamel": &"gold", "steel": &"gold",
	"plant": &"leaf", "painted": &"pot",
}
## The open box's flaps reach out this many times its body's width.
const OPEN_BOX_SPREAD: float = 37.2 / 21.3
## The armchair (lounge_chair.glb): its seat at this share of its height, the
## back cushion's front this share of its depth behind its middle, the seat
## cushion running from there to its front edge (0.8 of the depth).
const CHAIR_SEAT_SHARE: float = 0.5
const CHAIR_BACK_SHARE: float = 0.3
const CHAIR_CUSHION_SHARE: float = 0.8
## The bathtub (bathtub.glb): rim and inside floor as shares of its height.
const TUB_RIM_SHARE: float = 35.0 / 42.0
const TUB_FLOOR_SHARE: float = 9.0 / 42.0
## A sitting body (the `sit` clip): the buttocks this share of the drawn height
## below and behind the hip joints; the seat's front edge at the knees. Used with
## the figure's measured hips/knees (`dress_role`'s `sit`), or with the defaults
## below when nothing was measured.
const SIT_BUTT_SHARE: float = 0.05
const SIT_DEFAULT_HIP: Vector3 = Vector3(0.0, 0.29, -0.23)
const SIT_DEFAULT_KNEE: Vector3 = Vector3(0.0, 0.29, -0.06)
const SIT_DEFAULT_LIFT: float = 0.029
## The box the losers' dad sits on is this wide.
const SEAT_BOX_WIDTH: float = 52.0
const FLAME_COLOURS: Array[Color] = [Color(1.0, 0.42, 0.08), Color(1.0, 0.62, 0.12),
	Color(1.0, 0.82, 0.3), Color(0.98, 0.5, 0.1)]
## PT10-11: the smoke puffs read as brown balls against the brick in both
## frames (also after the redo made them lighter), so none are drawn; set
## SMOKE_PUFFS to 2 to bring them back.
const SMOKE_COLOUR: Color = Color(0.74, 0.73, 0.72, 0.3)
const SMOKE_PUFFS: int = 0

## The gold tub's rim (a winner stands in it).
const LUXURY_TUB_RIM: float = 52.0

## The cash rain: how many bundles, over what box (set frame), how fast. PT10-11:
## each bundle falls once from RAIN_LOW .. RAIN_LOW + RAIN_SPREAD high (at the
## start of the winners' shot, EndSequence.SPLIT), turns flat over its last
## RAIN_SETTLE and stays on the lawn. Bundles are only dropped over open lawn:
## never over the pool and its coping, a prop, a pile or a family spot (each
## grown by RAIN_CLEAR; `rain_lands_clear`).
const RAIN_COUNT: int = 54
const RAIN_HALF_X: float = 480.0
const RAIN_Z: Vector2 = Vector2(-160.0, 380.0)
const RAIN_LOW: float = 220.0
const RAIN_SPREAD: float = 950.0
const RAIN_SPEED: float = 170.0
const RAIN_SETTLE: float = 40.0
const RAIN_CLEAR: float = 45.0
## The roles' seats and tub kept clear of the rain are sized for this tall a body
## (the tallest: they are biggest for it).
const RAIN_ROLE_HEIGHT: float = 180.0
## The pool, in the LUXURY frame: its middle, the water's size, the coping's
## height over the lawn and width, the chamfer on its edges, and how far the
## water lies under the coping's top (PT12-2: one mesh, `_pool`).
const POOL_AT: Vector3 = Vector3(0.0, 0.0, 300.0)
const POOL_SIZE: Vector2 = Vector2(540.0, 210.0)
const POOL_RIM: float = 10.0
const POOL_EDGE: float = 32.0
const POOL_CHAMFER: float = 3.0
const POOL_WATER_DROP: float = 7.0

## The Kenney meshes read so far, by file (the props tables are resolved more
## than once per build).
static var _mesh_cache: Dictionary[String, Mesh] = {}

var kind: Kind = Kind.SQUALOR
## Per slot (0..3): {at: Vector3 world feet, face: Vector3 world direction, role}.
var spots: Array[Dictionary] = []

var _materials: Dictionary[StringName, StandardMaterial3D] = {}
var _tools: Dictionary[StringName, SurfaceTool] = {}
var _flames: Array[MeshInstance3D] = []
var _smoke: Array[MeshInstance3D] = []
var _rain: MultiMeshInstance3D = null
## Per rain bundle: (x, z, speed share, start height share) and its tumble axis.
var _rain_seeds: Array[Vector4] = []
var _rain_axes: Array[Vector3] = []
var _bundle_mesh: Mesh = null
var _bundle_material: Material = null
var _bundle_size: Vector3 = BUNDLE_SIZE
var _font: Font = null
var _sign_text: String = "SOLD"
## PT13-5: how many slots the family has (the son's things only at 4), the
## car, the son's board, and the bundles in flight (`flyers`) drawn by `_flyers`.
var _slots: int = 4
var _car: MeshInstance3D = null
var _car_length: float = CAR_SIZE.z
var _sledge: Node3D = null
var _flyer_plan: Array[Dictionary] = []
var _flyers: MultiMeshInstance3D = null

## A set of `kind` for a family whose row middle (feet) is `centre` and whose
## camera side is `out` (see the frame above). `bundle_mesh` / `bundle_material`
## draw the cash (may be null: then a plain green box). `font` and `sign_text`
## dress the losers' sign. `slots` is the family's size (PT13-5: the son's
## board, skims and so on only when slot 3 is there).
static func build(set_kind: Kind, centre: Vector3, out: Vector3, bundle_mesh: Mesh,
		bundle_material: Material, font: Font = null, sign_text: String = "SOLD", slots: int = 4) -> EndSet:
	var made: EndSet = EndSet.new()
	made.kind = set_kind
	made._slots = slots
	made.name = "EndSet%s" % ("Squalor" if set_kind == Kind.SQUALOR else "Luxury")
	var z: Vector3 = Vector3(out.x, 0.0, out.z).normalized()
	var x: Vector3 = Vector3.UP.cross(z)
	made.transform = Transform3D(Basis(x, Vector3.UP, z), centre)
	made._bundle_mesh = bundle_mesh
	made._bundle_material = bundle_material
	if bundle_mesh != null:
		made._bundle_size = bundle_mesh.get_aabb().size
	made._font = font
	made._sign_text = sign_text
	var roles: Array[StringName] = SQUALOR_ROLES if set_kind == Kind.SQUALOR else LUXURY_ROLES
	var places: Array[Vector2] = SQUALOR_SPOTS if set_kind == Kind.SQUALOR else LUXURY_SPOTS
	var faces: Array[Vector2] = SQUALOR_FACES if set_kind == Kind.SQUALOR else LUXURY_FACES
	for i: int in roles.size():
		var face: Vector3 = made.transform.basis * Vector3(faces[i].x, 0.0, faces[i].y).normalized()
		made.spots.append({"at": made.transform * Vector3(places[i].x, 0.0, places[i].y),
			"face": face, "role": roles[i]})
	if set_kind == Kind.SQUALOR:
		made._squalor()
	else:
		made._luxury()
	made._finish()
	return made

## The clip a role mostly plays (PT13-5; the dad's run and dive first play
## others, `clip_at`). Every one loops and moves.
static func clip_for(role: StringName) -> StringName:
	match role:
		&"noodle_sob":
			return &"noodle_sob"
		&"sell_sofa":
			return &"pitch"
		&"toast_noodle":
			return &"toast"
		&"sign_sledge":
			return &"sit"
		&"money_angel":
			return &"angel"
		&"victory_laps":
			return &"feed"
		&"cash_cannon":
			return &"cannon"
		&"skim":
			return &"skim"
	return &"idle"

## True for a role that sits on a seat fitted to the body's `sit` clip (the
## losers' dad on his box); its own clip is a sitting one.
static func sits(role: StringName) -> bool:
	return role == &"noodle_sob"

## True for a role whose figure the sequence moves every frame (`pose_at`); a
## sitting role stays where `dress_role` put it.
static func moves(role: StringName) -> bool:
	return not sits(role)

## PT13-5: what a role's figure plays `t` seconds into its scene, for a figure
## `height` tall: {clip, at (seconds into the clip, not wrapped)}. The dad's
## run plays the jog at the speed that keeps his feet from sliding, his dive
## (PT14-3) the swim held straight with the arms overhead, then on the pile the
## swim's arms swept forward and back (the money angel); the mom's jog follows her
## lap's speed the same way.
static func clip_at(role: StringName, t: float, height: float) -> Dictionary:
	var scale: float = height / 180.0
	match role:
		&"money_angel":
			if t < ANGEL_WAIT:
				return {"clip": &"idle", "at": 0.0}
			if t < ANGEL_WAIT + ANGEL_RUN:
				var speed: float = absf(ANGEL_TAKEOFF_X - LUXURY_SPOTS[0].x) / ANGEL_RUN
				return {"clip": &"jog", "at": (t - ANGEL_WAIT) * speed / (JOG_STRIDE * scale)}
			var since: float = t - (ANGEL_WAIT + ANGEL_RUN + ANGEL_JUMP)
			if since < 0.0:
				return {"clip": &"angel", "at": ANGEL_POSE_AT}
			# Forward and back over the sweep (a triangle in time, no sine).
			var leg: float = fposmod(since / ANGEL_SWEEP_TIME, 2.0)
			var share: float = leg if leg <= 1.0 else 2.0 - leg
			return {"clip": &"angel", "at": lerpf(ANGEL_POSE_AT, ANGEL_SWEEP_TO, share)}
		&"victory_laps":
			return {"clip": &"feed", "at": t * LAP_SPEED / (JOG_STRIDE * scale)}
	return {"clip": clip_for(role), "at": t}

## PT13-5: where a role's figure is `t` seconds into its scene (set frame: the
## feet, facing +Z of the basis), for a figure `height` tall. Pure: every
## machine draws the same thing, and a skip just stops the clock. A sitting
## role: its standing spot (`dress_role` raises it onto the seat).
static func pose_at(role: StringName, t: float, height: float) -> Transform3D:
	match role:
		&"victory_laps":
			var lap: Array[Vector2] = lap_point(LAP_START + t * LAP_SPEED)
			return _stand(lap[0], lap[1], 0.0)
		&"money_angel":
			return _angel_pose(t, height)
		&"cash_cannon":
			var turn: float = _heading(LUXURY_FACES[2]) + deg_to_rad(CANNON_SWEEP) * sin(TAU * t / CANNON_SWEEP_TIME)
			return Transform3D(Basis(Vector3.UP, turn), Vector3(LUXURY_SPOTS[2].x, 0.0, LUXURY_SPOTS[2].y))
		&"skim":
			return _stand(LUXURY_SPOTS[3], LUXURY_FACES[3], POOL_RIM)
		&"sell_sofa":
			# She turns to the car's driver as it comes, a little toward the
			# camera so she is not in profile.
			var driver: Vector2 = Vector2(car_front(t) - CAR_SIZE.z * 0.4, CAR_LANE)
			var to_car: Vector2 = (driver - SQUALOR_SPOTS[1]).normalized()
			return _stand(SQUALOR_SPOTS[1], (to_car + Vector2(0.0, 0.6)).normalized(), 0.0)
		&"sign_sledge":
			var face: Vector2 = SQUALOR_FACES[3].normalized()
			var feet: Vector2 = sledge_at(t) + face * height * SLEDGE_SEAT_BACK
			var upright: Transform3D = _stand(feet, face, ROAD_Y + SLEDGE_THICK + SLEDGE_FACE + height * SLEDGE_FEET)
			return Transform3D(upright.basis * Basis(Vector3.RIGHT, deg_to_rad(SLEDGE_PITCH)), upright.origin)
	for set_kind: Kind in [Kind.SQUALOR, Kind.LUXURY]:
		var roles: Array[StringName] = SQUALOR_ROLES if set_kind == Kind.SQUALOR else LUXURY_ROLES
		var slot: int = roles.find(role)
		if slot >= 0:
			var places: Array[Vector2] = SQUALOR_SPOTS if set_kind == Kind.SQUALOR else LUXURY_SPOTS
			var faces: Array[Vector2] = SQUALOR_FACES if set_kind == Kind.SQUALOR else LUXURY_FACES
			return _stand(places[slot], faces[slot], 0.0)
	return Transform3D.IDENTITY

static func _heading(face: Vector2) -> float:
	return atan2(face.x, face.y)

static func _stand(at: Vector2, face: Vector2, y: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _heading(face)), Vector3(at.x, y, at.y))

## The son's board's middle (x, z) `t` into the scene, sliding down the road.
static func sledge_at(t: float) -> Vector2:
	return Vector2(SLEDGE_FROM - SLEDGE_SPEED * fmod(maxf(t, 0.0), SLEDGE_LOOP), SLEDGE_LANE)

## PT14-3: the winners' dad `t` into the scene: stands, runs along his lane,
## dives (his pelvis on a rising and falling arc, the straight body pitching
## forward about it from ANGEL_PITCH0 to face down), then lies on the bed pile:
## the `angel` clip itself lays the body face down, so at the landing the dive's
## pitch is gone and the two meet.
static func _angel_pose(t: float, height: float) -> Transform3D:
	var start: Vector2 = LUXURY_SPOTS[0]
	var upright: Basis = Basis(Vector3.UP, _heading(LUXURY_FACES[0]))
	var takeoff: Vector3 = Vector3(ANGEL_TAKEOFF_X, 0.0, start.y)
	if t < ANGEL_WAIT:
		return Transform3D(upright, Vector3(start.x, 0.0, start.y))
	if t < ANGEL_WAIT + ANGEL_RUN:
		var run: float = (t - ANGEL_WAIT) / ANGEL_RUN
		return Transform3D(upright, Vector3(start.x, 0.0, start.y).lerp(takeoff, run))
	var lying: Transform3D = angel_lying(height)
	if t < ANGEL_WAIT + ANGEL_RUN + ANGEL_JUMP:
		var u: float = (t - ANGEL_WAIT - ANGEL_RUN) / ANGEL_JUMP
		var tilt: Basis = upright * Basis(Vector3.RIGHT, -deg_to_rad(90.0 - lerpf(ANGEL_PITCH0, 90.0, u)))
		var hip: Vector3 = ANGEL_PELVIS * (height / 180.0)
		var from: Vector3 = takeoff + Vector3.UP * height * ANGEL_TAKEOFF_HIP
		var pelvis: Vector3 = from.lerp(lying * hip, u) + Vector3.UP * ANGEL_ARC * 4.0 * u * (1.0 - u)
		return Transform3D(tilt, pelvis - tilt * hip)
	return lying

## Where the dad lies on his bed (set frame): facing his run, ANGEL_BACK behind
## the pile's middle, his belly ANGEL_REST over its top.
static func angel_lying(height: float) -> Transform3D:
	var top: Vector3 = bed_top()
	var face: Vector2 = LUXURY_FACES[0].normalized()
	return Transform3D(Basis(Vector3.UP, _heading(LUXURY_FACES[0])),
		top + Vector3(-face.x * ANGEL_BACK, ANGEL_REST + ANGEL_BELLY * height / 180.0, -face.y * ANGEL_BACK))

## The top middle of the dad's bed pile (set frame).
static func bed_top() -> Vector3:
	var row: Dictionary = LUXURY_PILES[0]
	var flat: Vector2 = row["at"]
	return Vector3(flat.x, pile_height(int(row["layers"]), BUNDLE_SIZE), flat.y)

## PT14-3: how tall a pile of `layers` layers of `bundle` is.
static func pile_height(layers: int, bundle: Vector3) -> float:
	return bundle.y * layers + LAYER_GAP * (layers - 1)

## PT14-3: where each bundle of a pile goes, in the pile's own frame (its base
## centre at the origin): the bundle's bottom middle. `base` (along x) x `wide`
## (along z; 0 = `base`, PT14-4) on the bottom layer, each layer one smaller
## each way and centred, PILE_GAP apart side by side, LAYER_GAP between layers,
## none turned.
static func pile_bundles(base: int, layers: int, bundle: Vector3, wide: int = 0) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var count: int = base
	var across: int = wide if wide > 0 else base
	for layer: int in layers:
		if count <= 0 or across <= 0:
			break
		for i: int in count:
			for j: int in across:
				out.append(Vector3((i - (count - 1) * 0.5) * (bundle.x + PILE_GAP),
					layer * (bundle.y + LAYER_GAP), (j - (across - 1) * 0.5) * (bundle.z + PILE_GAP)))
		count -= 1
		across -= 1
	return out

## PT14-3: the drawn body of role's figure `t` into its scene, `height` tall,
## as footprints (`footprints` form, with bottom / top) in the set frame. The
## winners' dad: his measured boxes while he dives and lies on the pile (a
## FIGURE_RADIUS square before); the winners' mom: her square and her flinging
## arm out to her right; the losers' son: his crouch on the board; the winners'
## daughter: her square and the cannon to its muzzle; any other: its square.
static func role_body(role: StringName, t: float, height: float) -> Array[Dictionary]:
	var pose: Transform3D = pose_at(role, t, height)
	var s: float = height / 180.0
	var yaw: Basis = Basis(Vector3.UP, atan2(pose.basis.z.x, pose.basis.z.z))
	var square: AABB = AABB(Vector3(-FIGURE_RADIUS, 0.0, -FIGURE_RADIUS), Vector3(FIGURE_RADIUS * 2.0, height, FIGURE_RADIUS * 2.0))
	var out: Array[Dictionary] = []
	match role:
		&"money_angel":
			if t >= ANGEL_WAIT + ANGEL_RUN:
				var lying: bool = t >= ANGEL_WAIT + ANGEL_RUN + ANGEL_JUMP
				yaw = Basis(Vector3.UP, _heading(LUXURY_FACES[0]))
				for box: AABB in (ANGEL_LYING_BODY if lying else ANGEL_DIVE_BODY):
					out.append(body_box(String(role), pose, yaw, AABB(box.position * s, box.size * s)))
				return out
		&"victory_laps":
			out.append(body_box(String(role), pose, yaw, square))
			out.append(body_box("fling", pose, yaw, AABB(Vector3(-FEED_REACH, FEED_ARM_Y.x * height / 176.0, -12.0),
				Vector3(FEED_REACH, (FEED_ARM_Y.y - FEED_ARM_Y.x) * height / 176.0, 24.0))))
			return out
		&"sign_sledge":
			# Measured already tipped, in his heading's space.
			var k: float = height / 145.0
			out.append(body_box(String(role), Transform3D(yaw, pose.origin), yaw,
				AABB(SLEDGE_BODY.position * k, SLEDGE_BODY.size * k)))
			return out
		&"cash_cannon":
			out.append(body_box(String(role), pose, yaw, square))
			var muzzle: Vector3 = Vector3(-CANNON_MUZZLE.x, CANNON_MUZZLE.y, CANNON_MUZZLE.z) * height
			out.append(body_box("cannon", pose, yaw, AABB(Vector3(muzzle.x - 10.0, muzzle.y - 10.0, 0.0),
				Vector3(20.0, 20.0, muzzle.z + 5.0))))
			return out
	out.append(body_box(String(role), Transform3D(yaw, pose.origin), yaw, square))
	return out

## Box `box` of a figure posed at `pose` (it may be pitched about its own side
## axis) as a footprint square to its heading `yaw`, bottom / top from its
## corners.
static func body_box(what: String, pose: Transform3D, yaw: Basis, box: AABB) -> Dictionary:
	var low: Vector3 = Vector3(INF, INF, INF)
	var high: Vector3 = -low
	for i: int in 8:
		var world: Vector3 = pose * box.get_endpoint(i)
		var rel: Vector3 = Vector3((world - pose.origin).dot(yaw.x), world.y, (world - pose.origin).dot(yaw.z))
		low = low.min(rel)
		high = high.max(rel)
	var middle: Vector3 = pose.origin + yaw.x * (low.x + high.x) * 0.5 + yaw.z * (low.z + high.z) * 0.5
	middle.y = (low.y + high.y) * 0.5
	return _footprint(what, yaw, middle, high - low, low.y)

## PT14-3: how far `at` (LUXURY frame, x/z) is from the line the mom's lap runs
## along (`lap_point`'s rounded rectangle), either side.
static func lap_gap(at: Vector2) -> float:
	var half: Vector2 = POOL_SIZE * 0.5 + Vector2.ONE * (POOL_EDGE + LAP_MARGIN)
	var inner: Vector2 = half - Vector2.ONE * LAP_RADIUS
	var q: Vector2 = Vector2(absf(at.x - POOL_AT.x), absf(at.y - POOL_AT.z)) - inner
	var outside: float = Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0)
	return absf(outside - LAP_RADIUS)

## The mom's lap: the point `s` cm along it (wrapping) and the way she runs
## there, [at (x, z), direction]. A rounded rectangle LAP_MARGIN outside the
## pool's coping, from the right side's near end, up the right side (-z),
## across the far side (-x), down the left side, across the near side.
static func lap_point(s: float) -> Array[Vector2]:
	var half: Vector2 = POOL_SIZE * 0.5 + Vector2.ONE * (POOL_EDGE + LAP_MARGIN)
	var r: float = LAP_RADIUS
	var centre: Vector2 = Vector2(POOL_AT.x, POOL_AT.z)
	var side_x: float = (half.y - r) * 2.0
	var side_z: float = (half.x - r) * 2.0
	var arc: float = PI * 0.5 * r
	var total: float = (side_x + side_z + arc * 2.0) * 2.0
	var left: float = fposmod(s, total)
	# Each leg: a straight from `from` along `dir`, then a quarter turn to the
	# left (seen from above, +y up: x right, z toward the camera).
	var legs: Array[Array] = [
		[Vector2(half.x, half.y - r), Vector2(0, -1), side_x],
		[Vector2(half.x - r, -half.y), Vector2(-1, 0), side_z],
		[Vector2(-half.x, -half.y + r), Vector2(0, 1), side_x],
		[Vector2(-half.x + r, half.y), Vector2(1, 0), side_z],
	]
	for leg: Array in legs:
		var from: Vector2 = leg[0]
		var dir: Vector2 = leg[1]
		var length: float = leg[2]
		if left <= length:
			return [centre + from + dir * left, dir]
		left -= length
		if left <= arc + 0.001:
			# A quarter turn about a pivot inside the corner: in (x, z) every
			# turn of this loop is a negative `rotated` (+x toward -z).
			var a: float = left / r
			var next: Vector2 = dir.rotated(-PI * 0.5)
			var pivot: Vector2 = from + dir * length + next * r
			return [centre + pivot + (-next * r).rotated(-a), dir.rotated(-a).normalized()]
		left -= arc
	return [centre + Vector2(half.x, half.y - r), Vector2(0, -1)]

## The losers' car: its front's x `t` into the scene (it slows to a stop by
## the mom at CAR_STOP_AT and stays).
static func car_front(t: float) -> float:
	var u: float = clampf(t / CAR_STOP_AT, 0.0, 1.0)
	return CAR_FROM + CAR_DRIVE * (1.0 - (1.0 - u) * (1.0 - u))

## Its ground footprint (`footprints` form) `t` into the scene; it drives +x.
static func car_footprint(t: float, size: Vector3 = CAR_SIZE) -> Dictionary:
	var middle: Vector3 = Vector3(car_front(t) - size.z * 0.5, ROAD_Y + size.y * 0.5, CAR_LANE)
	return _footprint("car", Basis(Vector3.UP, PI * 0.5), middle, size, ROAD_Y)

## The son's board's footprint `t` into the scene (it slides under him).
static func sledge_footprint(t: float) -> Dictionary:
	var at: Vector2 = sledge_at(t)
	return _footprint("sledge", Basis(Vector3.UP, PI * 0.5), Vector3(at.x, ROAD_Y + SLEDGE_THICK * 0.5, at.y),
		Vector3(SOLD_BOARD.y, SLEDGE_THICK, SOLD_BOARD.x), ROAD_Y)

## Where the bin fire's flames are (set frame): the noodle's target.
static func fire_point() -> Vector3:
	for prop: Dictionary in props(Kind.SQUALOR):
		if prop["name"] == "bin":
			var at: Vector3 = (prop["at"] as Transform3D).origin
			return at + Vector3.UP * ((prop["size"] as Vector3).y + 16.0)
	return Vector3(168.0, 88.0, 40.0)

## Builds what a member's role needs around it and returns where its figure
## goes (world): a closed cardboard box to sit on (the losers' dad), an armchair
## to sit in (a winner), a gold tub to stand in (raised onto its floor). `stand`
## is where it would stand, `height` its drawn height, `sit` (sitting roles) the
## figure measured in its `sit` clip, in `stand`'s space: {hip, knee (the joints'
## middles), lift (how far the clip sinks its feet below the standing pose)};
## empty: the SIT_DEFAULT_* shares. Any other role: `stand` unchanged.
func dress_role(role: StringName, stand: Transform3D, height: float, sit: Dictionary = {}) -> Transform3D:
	var local: Transform3D = transform.affine_inverse() * stand
	var placed: Transform3D = stand
	var prop: Dictionary = role_prop(role, height, sit)
	if prop.is_empty():
		return placed
	var at: Transform3D = Transform3D(local.basis, local.origin + local.basis.z * float(prop["ahead"]))
	var size: Vector3 = prop["size"]
	match role:
		&"noodle_sob":
			_box_prop(at, size, 0.0)
	placed = Transform3D(stand.basis, stand.origin + Vector3.UP * float(prop["lift"]))
	_finish()
	return placed

## PT12-2: the prop a role's figure uses (sits on, stands in), in its standing
## spot's space: {file, ahead (its base centre this far along the body's facing),
## size (cm), lift (how far the figure is raised onto it)}; empty for a role
## with none. `height` / `sit` as in `dress_role`. One rule for the builder and
## the clipping test.
static func role_prop(role: StringName, height: float, sit: Dictionary = {}) -> Dictionary:
	match role:
		&"noodle_sob":
			var seat: Vector3 = seat_for(sit, height)
			var lift: float = float(sit.get("lift", height * SIT_DEFAULT_LIFT))
			var depth: float = seat.z - seat.y
			return {"file": "cardboard_box", "ahead": seat.y + depth * 0.5,
				"size": Vector3(SEAT_BOX_WIDTH, seat.x, depth), "lift": lift}
	return {}

## PT12-2: the set's props resolved from its table: per row {name, file, at
## (Transform3D, base centre, set frame), size (cm), colours}. Rows whose file
## is missing are left out (and so are rows resting on them).
static func props(set_kind: Kind) -> Array[Dictionary]:
	var rows: Array[Dictionary] = SQUALOR_PROPS if set_kind == Kind.SQUALOR else LUXURY_PROPS
	var placed: Dictionary[String, Dictionary] = {}
	var out: Array[Dictionary] = []
	for row: Dictionary in rows:
		var natural: Vector3 = kenney_size(row["file"])
		if natural.y <= 0.0:
			continue
		var size: Vector3 = natural * float(row.get("scale", 1.0))
		if row.has("width"):
			size = natural * (float(row["width"]) / natural.x)
		elif row.has("size"):
			size = row["size"]
		elif row.has("seat"):
			size = natural * (float(row["seat"]) / (natural.y * CHAIR_SEAT_SHARE))
		var flat: Vector2 = row.get("at", Vector2.ZERO)
		var turn: Basis = Basis(Vector3.UP, deg_to_rad(float(row.get("turn", 0.0))))
		var at: Transform3D = Transform3D(turn, Vector3(flat.x, float(row.get("y", 0.0)), flat.y))
		if row.has("on"):
			if not placed.has(row["on"]):
				continue
			var under: Dictionary = placed[row["on"]]
			var top: float = (under["size"] as Vector3).y * float(row.get("y", 0.0))
			at = (under["at"] as Transform3D) * Transform3D(turn, Vector3(flat.x, top, flat.y))
		var made: Dictionary = {"name": row["name"], "file": row["file"], "at": at, "size": size,
			"colours": row.get("colours", NO_COLOURS)}
		placed[row["name"]] = made
		out.append(made)
	return out

## PT12-2: where the cash piles go: per pile {at (Transform3D, its base centre,
## set frame: the lawn, or the top of the seat it rests on), base, layers}.
static func piles(set_kind: Kind) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if set_kind != Kind.LUXURY:
		return out
	var found: Dictionary[String, Dictionary] = {}
	for prop: Dictionary in props(set_kind):
		found[prop["name"]] = prop
	for row: Dictionary in LUXURY_PILES:
		var at: Transform3D
		if row.has("on"):
			if not found.has(row["on"]):
				continue
			var seat: Dictionary = found[row["on"]]
			var size: Vector3 = seat["size"]
			# On the seat cushion's middle (its front 0.8 from the back cushion).
			at = (seat["at"] as Transform3D) * Transform3D(Basis(),
				Vector3(0.0, size.y * CHAIR_SEAT_SHARE, size.z * 0.1))
		else:
			var flat: Vector2 = row["at"]
			at = Transform3D(Basis(Vector3.UP, deg_to_rad(float(row.get("turn", 0.0)))), Vector3(flat.x, 0.0, flat.y))
		out.append({"name": String(row.get("name", "pile")), "at": at, "base": int(row["base"]),
			"wide": int(row.get("wide", row["base"])), "layers": int(row["layers"])})
	return out

## PT12-2: the ground footprints of everything standing in a set (set frame):
## per thing {name, centre (x, z), half (x, z, in its own turn), turn (radians
## about UP), bottom, top}. The props, the piles (`bundle` is one bundle's
## size), the pool with its coping (LUXURY) and the SOLD post (SQUALOR, only
## below `slots` 4: PT14-3, at 4v4 the son rides the board and the post is gone
## too). The roles' own seats / tub are not in it (`role_prop`).
static func footprints(set_kind: Kind, bundle: Vector3 = BUNDLE_SIZE, slots: int = 4) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for prop: Dictionary in props(set_kind):
		var mesh: Mesh = _kenney_mesh(prop["file"])
		var box: AABB = mesh.get_aabb()
		var size: Vector3 = prop["size"]
		var stretch: Vector3 = size / box.size
		var at: Transform3D = prop["at"]
		var middle: Vector3 = at * (box.get_center() * stretch)
		out.append(_footprint(prop["name"], at.basis, middle, size, at.origin.y + box.position.y * stretch.y))
	for pile: Dictionary in piles(set_kind):
		var at: Transform3D = pile["at"]
		var base: int = int(pile["base"])
		var across: Vector3 = Vector3((bundle.x + PILE_GAP) * base - PILE_GAP, pile_height(int(pile["layers"]), bundle),
			(bundle.z + PILE_GAP) * int(pile["wide"]) - PILE_GAP)
		out.append(_footprint(pile["name"], at.basis, at.origin + Vector3.UP * across.y * 0.5, across, at.origin.y))
	if set_kind == Kind.LUXURY:
		var outer: Vector2 = POOL_SIZE + Vector2(POOL_EDGE, POOL_EDGE) * 2.0
		out.append(_footprint("pool", Basis(), POOL_AT + Vector3.UP * POOL_RIM * 0.5,
			Vector3(outer.x, POOL_RIM, outer.y), 0.0))
	elif slots < 4:
		out.append(_footprint("sold_post", Basis(), Vector3(SOLD_FOOT.x, SOLD_POST * 0.5 - SOLD_LAWN_DROP, SOLD_FOOT.y),
			Vector3(9.0, SOLD_POST, 9.0), -SOLD_LAWN_DROP))
	return out

static func _footprint(what: String, basis: Basis, middle: Vector3, size: Vector3, bottom: float) -> Dictionary:
	var ahead: Vector3 = basis * Vector3.BACK
	return {"name": what, "centre": Vector2(middle.x, middle.z), "half": Vector2(size.x, size.z) * 0.5,
		"turn": atan2(ahead.x, ahead.z), "bottom": bottom, "top": bottom + size.y}

## How far `point` (x, z) is outside footprint `box` (negative: inside).
static func outside_by(box: Dictionary, point: Vector2) -> float:
	var rel: Vector2 = (point - (box["centre"] as Vector2)).rotated(float(box["turn"]))
	var half: Vector2 = box["half"]
	var over: Vector2 = Vector2(absf(rel.x) - half.x, absf(rel.y) - half.y)
	if over.x <= 0.0 and over.y <= 0.0:
		return maxf(over.x, over.y)
	return Vector2(maxf(over.x, 0.0), maxf(over.y, 0.0)).length()

## A sitting body's seat in its standing spot's space: x the seat's top, y its
## back edge, z its front edge (along the body's facing, +z), from `sit` (see
## `dress_role`) or the default shares.
static func seat_for(sit: Dictionary, height: float) -> Vector3:
	var hip: Vector3 = sit.get("hip", SIT_DEFAULT_HIP * height)
	var knee: Vector3 = sit.get("knee", SIT_DEFAULT_KNEE * height)
	var lift: float = float(sit.get("lift", height * SIT_DEFAULT_LIFT))
	var back: float = hip.z - height * SIT_BUTT_SHARE
	var front: float = maxf(knee.z, back + height * 0.15)
	return Vector3(hip.y + lift - height * SIT_BUTT_SHARE, back, front)

## Moves the fire, smoke, cash rain, the car, the son's board and the flying
## bundles to `t` seconds into the sequence.
func advance(t: float) -> void:
	var local: float = t if kind == Kind.SQUALOR else t - EndSequence.SPLIT
	if _car != null:
		_car.position = Vector3(car_front(local) - _car_length * 0.5, ROAD_Y, CAR_LANE)
	if _sledge != null:
		var at: Vector2 = sledge_at(local)
		_sledge.position = Vector3(at.x, ROAD_Y, at.y)
	if _flyers != null:
		var lift: Vector3 = Vector3.UP * -_bundle_aabb_bottom()
		for i: int in _flyer_plan.size():
			var now: Dictionary = flyer_at(_flyer_plan[i], local)
			var at: Transform3D = Transform3D(Basis(), Vector3(0.0, -10000.0, 0.0))
			if now["shown"]:
				at = now["at"]
				at.origin += lift
			_flyers.multimesh.set_instance_transform(i, at)
	for i: int in _flames.size():
		var flame: MeshInstance3D = _flames[i]
		var base: Vector3 = flame.get_meta(&"base")
		var flicker: float = 0.72 + 0.22 * sin(t * (11.0 + i * 2.3) + i * 1.9) \
			+ 0.12 * sin(t * (23.0 + i * 3.1) + i)
		flame.scale = Vector3(1.0 + 0.12 * sin(t * 17.0 + i), flicker, 1.0 + 0.1 * cos(t * 13.0 + i))
		flame.position = base + Vector3(2.0 * sin(t * 9.0 + i * 2.0), 0.0, 2.0 * cos(t * 7.0 + i))
	for cloud: MeshInstance3D in _smoke:
		var cycle: float = fmod(t * 0.5 + float(cloud.get_meta(&"phase")), 1.0)
		cloud.position = cloud.get_meta(&"base") + Vector3(10.0 * sin(t * 1.3 + cycle * 3.0), cycle * 110.0, 0.0)
		cloud.scale = Vector3.ONE * (0.6 + cycle * 1.1)
		cloud.transparency = clampf(cycle * 1.1, 0.0, 1.0)
	if _rain != null:
		var since: float = maxf(t - EndSequence.SPLIT, 0.0)
		var rest: float = -_bundle_aabb_bottom()
		for i: int in _rain_seeds.size():
			var drop: Vector4 = _rain_seeds[i]
			var start: float = RAIN_LOW + drop.w * RAIN_SPREAD
			var y: float = maxf(start - since * RAIN_SPEED * (0.8 + 0.4 * drop.z), rest)
			var spin: Quaternion = Quaternion(_rain_axes[i], since * (3.0 + 4.0 * drop.z) + drop.w * TAU)
			# Lying flat once down, turned about UP only; eased in over RAIN_SETTLE.
			var flat: Quaternion = Quaternion(Vector3.UP, drop.w * TAU * 3.0)
			var settle: float = clampf(1.0 - (y - rest) / RAIN_SETTLE, 0.0, 1.0)
			_rain.multimesh.set_instance_transform(i, Transform3D(Basis(spin.slerp(flat, settle)),
				Vector3(drop.x, y, drop.y)))

## PT13-5: every bundle that flies in a set's scene (LUXURY: the mom's flings,
## the daughter's cannon, the son's skims; only for the slots the family has),
## each {legs: [[t0, t1, from, to, apex], ...] (scene seconds; set-frame points
## where the bundle's bottom is; a parabola `apex` over the straight line),
## sink (it ends in the water and goes under), skim (it skips flat, spinning),
## axis / turn (its tumble axis, its turn lying flat), who}. A bundle that
## would land on a prop, a pile or a figure's place is not thrown (`landing`).
static func flyers(set_kind: Kind, slots: int = 4) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if set_kind != Kind.LUXURY:
		return out
	var keep: Array[Dictionary] = footprints(Kind.LUXURY)
	keep.append_array(role_body(&"money_angel", EndSequence.LENGTH, SLOT_HEIGHTS[0]))
	var shot: float = EndSequence.LENGTH - EndSequence.SPLIT
	var water: float = POOL_RIM - POOL_WATER_DROP
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1305
	var aim: Callable = func(pose: Transform3D, share: Vector3, height: float) -> Vector3:
		# Right is -X of a figure's basis (it faces +Z).
		return pose.origin - pose.basis.x * share.x * height + Vector3.UP * share.y * height \
			+ pose.basis.z * share.z * height
	if slots > 1:
		var height: float = SLOT_HEIGHTS[1]
		var rate: float = LAP_SPEED / (JOG_STRIDE * height / 180.0)
		var cycle: int = 0
		while (cycle * FEED_EVERY) / rate < shot:
			for release: float in FEED_RELEASES:
				var t0: float = (cycle * FEED_EVERY + release) / rate
				if t0 > shot - 0.3:
					continue
				var pose: Transform3D = pose_at(&"victory_laps", t0, height)
				var from: Vector3 = aim.call(pose, FEED_HAND, height)
				var right: Vector3 = -pose.basis.x
				var to: Vector3 = from + right * (FEED_THROW.x + rng.randf_range(-15.0, 15.0)) \
					+ pose.basis.z * FEED_THROW.y
				var where: int = landing(Vector2(to.x, to.z), keep)
				if where == 0:
					continue
				to.y = water if where == 2 else 0.0
				out.append(_flyer("mom", [[t0, t0 + FEED_FLIGHT, from, to, 25.0]], where == 2, false, rng))
			cycle += 1
	if slots > 2:
		var height: float = SLOT_HEIGHTS[2]
		var k: int = 0
		while CANNON_FIRST + k * CANNON_EVERY <= shot - 0.3:
			var t0: float = CANNON_FIRST + k * CANNON_EVERY
			var pose: Transform3D = pose_at(&"cash_cannon", t0, height)
			var muzzle: Vector3 = aim.call(pose, CANNON_MUZZLE, height)
			var ahead: Vector3 = Vector3(pose.basis.z.x, 0.0, pose.basis.z.z).normalized()
			for i: int in CANNON_RANGES.size():
				var to: Vector3 = muzzle + ahead * CANNON_RANGES[(k + i) % CANNON_RANGES.size()]
				var where: int = landing(Vector2(to.x, to.z), keep)
				if where != 0:
					to.y = water if where == 2 else 0.0
					out.append(_flyer("daughter", [[t0, t0 + CANNON_FLIGHT, muzzle, to, CANNON_ARC]], where == 2,
						false, rng))
					break
			k += 1
	if slots > 3:
		var height: float = SLOT_HEIGHTS[3]
		var k: int = 0
		while k * SKIM_EVERY + SKIM_RELEASE <= shot - 0.3:
			var t0: float = k * SKIM_EVERY + SKIM_RELEASE
			var pose: Transform3D = pose_at(&"skim", t0, height)
			var ahead: Vector3 = Vector3(pose.basis.z.x, 0.0, pose.basis.z.z).normalized()
			var point: Vector3 = aim.call(pose, SKIM_HAND, height)
			var at: float = t0
			var legs: Array = []
			for hop: Vector3 in SKIM_HOPS:
				var next: Vector3 = Vector3(point.x, water, point.z) + ahead * hop.x
				legs.append([at, at + hop.y, point, next, hop.z])
				point = next
				at += hop.y
			out.append(_flyer("son", legs, true, true, rng))
			k += 1
	return out

static func _flyer(who: String, legs: Array, sink: bool, skim: bool, rng: RandomNumberGenerator) -> Dictionary:
	var axis: Vector3 = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
	return {"who": who, "legs": legs, "sink": sink, "skim": skim,
		"axis": axis.normalized() if axis.length() > 0.01 else Vector3.RIGHT, "turn": rng.randf() * TAU}

## Where flyer `plan` is `t` into the scene: {shown, at (Transform3D: the
## bundle's bottom middle, set frame)}. Not shown before it is thrown or once it
## has sunk.
static func flyer_at(plan: Dictionary, t: float) -> Dictionary:
	var legs: Array = plan["legs"]
	var first: Array = legs[0]
	var start: float = float(first[0])
	if t < start:
		return {"shown": false}
	var flat: Basis = Basis(Vector3.UP, float(plan["turn"]))
	var skim: bool = plan["skim"]
	for n: int in legs.size():
		var leg: Array = legs[n]
		if t > float(leg[1]):
			continue
		var u: float = clampf((t - float(leg[0])) / maxf(float(leg[1]) - float(leg[0]), 0.001), 0.0, 1.0)
		var at: Vector3 = (leg[2] as Vector3).lerp(leg[3], u) + Vector3.UP * float(leg[4]) * 4.0 * u * (1.0 - u)
		if skim:
			return {"shown": true, "at": Transform3D(Basis(Vector3.UP, float(plan["turn"]) + (t - start) * 9.0), at)}
		var tumble: Quaternion = Quaternion(plan["axis"], (t - start) * 7.0)
		if n == legs.size() - 1:
			# Eased flat over the last 30 % of the fall.
			tumble = tumble.slerp(flat.get_rotation_quaternion(), clampf((u - 0.7) / 0.3, 0.0, 1.0))
		return {"shown": true, "at": Transform3D(Basis(tumble), at)}
	var last: Array = legs[legs.size() - 1]
	var since: float = t - float(last[1])
	var rest: Vector3 = last[3]
	if plan["sink"]:
		if since > SKIM_SINK:
			return {"shown": false}
		return {"shown": true, "at": Transform3D(flat, rest + Vector3.DOWN * SINK_DEPTH * since / SKIM_SINK)}
	return {"shown": true, "at": Transform3D(flat, rest)}

## Where a bundle landing at `at` (LUXURY frame, x/z) ends: 2 in the water (a
## bundle's half length inside it), 1 on open lawn (`rain_lands_clear` with
## `keep_clear`), 0 on something (not thrown).
static func landing(at: Vector2, keep_clear: Array[Dictionary]) -> int:
	var half: Vector2 = POOL_SIZE * 0.5 - Vector2.ONE * BUNDLE_SIZE.x * 0.5
	if absf(at.x - POOL_AT.x) < half.x and absf(at.y - POOL_AT.z) < half.y:
		return 2
	return 1 if rain_lands_clear(at, keep_clear) else 0

## The places a landing bundle keeps away from (LUXURY frame): the dad's run
## (start, middle, takeoff), the daughter's and the son's spots. PT14-3: the
## mom's lap is kept clear too (`rain_lands_clear`, LAP_KEEP), and the lying
## dad's body by the callers' footprints (`role_body`).
static func keep_clear_points() -> Array[Vector2]:
	var start: Vector2 = LUXURY_SPOTS[0]
	return [start, Vector2((start.x + ANGEL_TAKEOFF_X) * 0.5, start.y), Vector2(ANGEL_TAKEOFF_X, start.y),
		LUXURY_SPOTS[2], LUXURY_SPOTS[3]]

## Sunglasses for a head (PT6-11, every winner): two dark lenses, a bridge and
## two arms, sized from `head` (the head's width). Origin between the lenses,
## lenses facing +Z, arms back along -Z.
static func sunglasses(head: float) -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "Sunglasses"
	var lens: Vector3 = Vector3(head * 0.36, head * 0.2, head * 0.05)
	for side: float in [-1.0, 1.0]:
		made._box(&"shades", lens, Transform3D(Basis(), Vector3(side * head * 0.22, 0.0, 0.0)))
		made._box(&"shades", Vector3(head * 0.035, head * 0.05, head * 0.62),
			Transform3D(Basis(), Vector3(side * head * 0.42, head * 0.04, -head * 0.3)))
	made._box(&"shades", Vector3(head * 0.12, head * 0.04, head * 0.04),
		Transform3D(Basis(), Vector3(0.0, head * 0.05, 0.0)))
	made._finish()
	return made

## An instant-noodle cup (for a hand), base at the origin.
static func noodle_cup() -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "NoodleCup"
	made._cup(Transform3D.IDENTITY)
	made._finish()
	return made

## PT13-5: the winners' daughter's cash cannon, `length` long: a steel tube
## along +Z from its back end at the origin, a wider ring at the muzzle, a
## dark bore in it and a grip under the back.
static func cash_cannon(length: float) -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "CashCannon"
	var along: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	made._cylinder(&"steel", 6.5, 7.5, length, Transform3D(along, Vector3(0.0, 0.0, length * 0.5)))
	made._cylinder(&"steel", 9.0, 9.0, 7.0, Transform3D(along, Vector3(0.0, 0.0, length - 3.5)))
	made._cylinder(&"dark", 5.0, 5.0, 1.0, Transform3D(along, Vector3(0.0, 0.0, length + 0.1)))
	made._cylinder(&"dark", 8.0, 8.0, 1.0, Transform3D(along, Vector3(0.0, 0.0, -0.4)))
	made._box(&"dark", Vector3(4.0, 12.0, 5.0), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-15.0)),
		Vector3(0.0, -10.0, 6.0)))
	made._finish()
	return made

## PT13-5: the losers' daughter's toasting stick, `length` long along +Z from
## the hand at the origin, one noodle hanging off its tip.
static func noodle_stick(length: float) -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "NoodleStick"
	var along: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	made._cylinder(&"wood", 0.5, 0.8, length, Transform3D(along, Vector3(0.0, 0.0, length * 0.5)))
	# The noodle: draped over the tip, a short end and a longer one hanging.
	made._cylinder(&"noodle", 0.45, 0.45, 5.0, Transform3D(Basis(Vector3.BACK, deg_to_rad(12.0)),
		Vector3(0.6, -2.0, length - 1.0)))
	made._cylinder(&"noodle", 0.45, 0.45, 10.0, Transform3D(Basis(Vector3.BACK, deg_to_rad(-8.0)),
		Vector3(-0.8, -4.5, length - 0.4)))
	made._finish()
	return made

## PT13-5: `count` bundles of cash stacked (the winners' mom's stack, the son's
## next skim), the bottom one's base centre at the origin.
static func cash_stack(bundle_mesh: Mesh, count: int) -> Node3D:
	var made: Node3D = Node3D.new()
	made.name = "CashStack"
	var size: Vector3 = bundle_mesh.get_aabb().size if bundle_mesh != null else BUNDLE_SIZE
	var bottom: float = bundle_mesh.get_aabb().position.y if bundle_mesh != null else -BUNDLE_SIZE.y * 0.5
	for i: int in count:
		var view: MeshInstance3D = MeshInstance3D.new()
		if bundle_mesh != null:
			view.mesh = bundle_mesh
		else:
			var box: BoxMesh = BoxMesh.new()
			box.size = BUNDLE_SIZE
			view.mesh = box
		view.position = Vector3(0.0, (size.y + LAYER_GAP) * i - bottom, 0.0)
		view.rotation = Vector3(0.0, 0.12 * sin(i * 2.3), 0.0)
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		made.add_child(view)
	return made

# ---- the two sets ----

func _squalor() -> void:
	_place_props()
	# The fire in the bin (the Kenney trash can, from the table), at the kerb
	# between the dad's box and the armchair: small cones out of its top.
	var bin_at: Vector3 = Vector3(168.0, 0.0, 40.0)
	var bin_top: float = 72.0
	for prop: Dictionary in props(kind):
		if prop["name"] == "bin":
			bin_at = (prop["at"] as Transform3D).origin
			bin_top = bin_at.y + (prop["size"] as Vector3).y
	var heights: Array[float] = [44.0, 34.0, 28.0, 38.0]
	var offsets: Array[Vector2] = [Vector2(0, 0), Vector2(7, 5), Vector2(-6, 6), Vector2(-3, -7)]
	for i: int in 4:
		var flame: MeshInstance3D = MeshInstance3D.new()
		var cone: CylinderMesh = CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 9.0 - i * 1.0
		cone.height = heights[i]
		cone.radial_segments = 7
		cone.rings = 1
		flame.mesh = cone
		var fire: StandardMaterial3D = StandardMaterial3D.new()
		fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fire.albedo_color = FLAME_COLOURS[i % FLAME_COLOURS.size()]
		flame.material_override = fire
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var base: Vector3 = Vector3(bin_at.x + offsets[i].x, bin_top - 3.0 + heights[i] * 0.5, bin_at.z + offsets[i].y)
		flame.position = base
		flame.set_meta(&"base", base)
		add_child(flame)
		_flames.append(flame)
	# SMOKE_PUFFS soft grey puffs rising over it, out of step (none, see above).
	var puff: SphereMesh = SphereMesh.new()
	puff.radius = 16.0
	puff.height = 28.0
	puff.radial_segments = 12
	puff.rings = 6
	var smoke: StandardMaterial3D = StandardMaterial3D.new()
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.albedo_color = SMOKE_COLOUR
	smoke.roughness = 1.0
	for i: int in SMOKE_PUFFS:
		var cloud: MeshInstance3D = MeshInstance3D.new()
		cloud.mesh = puff
		cloud.material_override = smoke
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloud.set_meta(&"base", bin_at + Vector3(0.0, bin_top + 43.0, 0.0))
		cloud.set_meta(&"phase", i * 0.5)
		cloud.position = cloud.get_meta(&"base")
		add_child(cloud)
		_smoke.append(cloud)

	# Noodle cups on the pavement, one tipped over in the gutter.
	for at: Vector2 in CUPS:
		_cup(Transform3D(Basis(), Vector3(at.x, 0.0, at.y)))
	_cup(Transform3D(Basis(Vector3.FORWARD, deg_to_rad(90.0)), Vector3(95.0, -5.0, SQUALOR_KERB + 30.0)))
	# SOLD on a tall post in their front lawn, behind the railings, its board
	# above the railings and the family's heads, facing the street. PT13-5:
	# with a son (4v4) the board is off the post: he rides it down the road.
	# PT14-3: and no empty post is left behind.
	var riding: bool = _slots >= 4
	if not riding:
		_sign(Vector3(SOLD_FOOT.x, -SOLD_LAWN_DROP, SOLD_FOOT.y))
	else:
		_sledge = _sledge_board()
		add_child(_sledge)
	# PT13-5: the car the mom pitches the sofa to (the street's sedan).
	var car_mesh: Mesh = ExteriorBuilder.street_model(CAR_MODEL)
	if car_mesh != null:
		var theme: ArtTheme = ArtTheme.current()
		var colours: Array[Color] = theme.car_colours
		var paint: SurfaceTool = SurfaceTool.new()
		paint.begin(Mesh.PRIMITIVE_TRIANGLES)
		var glass: SurfaceTool = SurfaceTool.new()
		glass.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Facing +x, the way it drives.
		ExteriorBuilder.append_street_model(car_mesh, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO),
			colours[1 % colours.size()] if not colours.is_empty() else Color(0.6, 0.6, 0.6), theme, paint, glass)
		var built: ArrayMesh = ArrayMesh.new()
		paint.set_material(ExteriorBuilder.street_material(&"street_paint", theme))
		paint.commit(built)
		glass.set_material(ExteriorBuilder.street_material(&"street_glass", theme))
		glass.commit(built)
		_car = MeshInstance3D.new()
		_car.name = "Car"
		_car.mesh = built
		_car.layers = WorldBackdrop.OUTDOOR_LAYER
		_car_length = car_mesh.get_aabb().size.z
		add_child(_car)

## PT13-5: the SOLD board as the son's sledge: lying flat (its long side along
## x), the word on top, readable from the camera side. Base at the origin.
func _sledge_board() -> Node3D:
	var board: Node3D = Node3D.new()
	board.name = "Sledge"
	var parts: Array[Array] = [[&"red", Vector3(SOLD_BOARD.x, SLEDGE_THICK, SOLD_BOARD.y), SLEDGE_THICK * 0.5],
		[&"white", Vector3(SOLD_BOARD.x - 12.0, 0.6, SOLD_BOARD.y - 12.0), SLEDGE_THICK + 0.3]]
	for part: Array in parts:
		var box: BoxMesh = BoxMesh.new()
		box.size = part[1]
		var view: MeshInstance3D = MeshInstance3D.new()
		view.mesh = box
		view.material_override = _material(part[0])
		view.position = Vector3.UP * float(part[2])
		board.add_child(view)
	var words: Label3D = Label3D.new()
	words.text = _sign_text
	words.font_size = 160
	words.pixel_size = 0.26
	words.outline_size = 0
	words.modulate = COLOURS[&"red"][0]
	if _font != null:
		words.font = _font
	words.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	words.position = Vector3.UP * (SLEDGE_THICK + 0.8)
	words.double_sided = false
	board.add_child(words)
	return board

func _luxury() -> void:
	_pool()
	_place_props()
	for pile: Dictionary in piles(kind):
		_pile(pile["at"], int(pile["base"]), int(pile["layers"]), int(pile["wide"]))
	# The rain.
	_rain = MultiMeshInstance3D.new()
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _bundle_mesh if _bundle_mesh != null else _plain_bundle()
	many.instance_count = RAIN_COUNT
	_rain.multimesh = many
	if _bundle_material != null:
		_rain.material_override = _bundle_material
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 6011
	var keep_clear: Array[Dictionary] = footprints(kind, _bundle_size)
	keep_clear.append_array(role_footprints(kind, RAIN_ROLE_HEIGHT))
	keep_clear.append_array(role_body(&"money_angel", EndSequence.LENGTH, SLOT_HEIGHTS[0]))
	var tries: int = 0
	while _rain_seeds.size() < RAIN_COUNT and tries < RAIN_COUNT * 50:
		tries += 1
		var x: float = rng.randf_range(-RAIN_HALF_X, RAIN_HALF_X)
		var z: float = rng.randf_range(RAIN_Z.x, RAIN_Z.y)
		var speed: float = rng.randf()
		var start: float = rng.randf()
		var axis: Vector3 = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if not rain_lands_clear(Vector2(x, z), keep_clear):
			continue
		_rain_seeds.append(Vector4(x, z, speed, start))
		_rain_axes.append(axis.normalized() if axis.length() > 0.01 else Vector3.UP)
	_rain.multimesh.instance_count = _rain_seeds.size()
	# PT13-5: the bundles the winners fling, fire and skim (`flyers`), one
	# multimesh; each is parked out of sight until it is thrown and once sunk.
	_flyer_plan = flyers(kind, _slots)
	if not _flyer_plan.is_empty():
		_flyers = MultiMeshInstance3D.new()
		_flyers.name = "Flyers"
		var flying: MultiMesh = MultiMesh.new()
		flying.transform_format = MultiMesh.TRANSFORM_3D
		flying.mesh = _bundle_mesh if _bundle_mesh != null else _plain_bundle()
		flying.instance_count = _flyer_plan.size()
		_flyers.multimesh = flying
		if _bundle_material != null:
			_flyers.material_override = _bundle_material
		_flyers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The parked ones are far below: never cull the lot by its huge AABB.
		_flyers.custom_aabb = AABB(Vector3(-1500.0, -100.0, -1500.0), Vector3(3000.0, 1600.0, 3000.0))
		add_child(_flyers)
	advance(0.0)

## Every prop of this set's table (`props`), merged into its meshes.
func _place_props() -> void:
	for prop: Dictionary in props(kind):
		_kenney(prop["file"], prop["size"], prop["at"], prop["colours"])

## PT12-2: the role props (`role_prop`) of every slot of a set, as footprints in
## the set's frame (`footprints`), for a figure `height` tall in the defaults'
## sitting pose; each also names its `slot`.
static func role_footprints(set_kind: Kind, height: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var roles: Array[StringName] = SQUALOR_ROLES if set_kind == Kind.SQUALOR else LUXURY_ROLES
	var places: Array[Vector2] = SQUALOR_SPOTS if set_kind == Kind.SQUALOR else LUXURY_SPOTS
	var faces: Array[Vector2] = SQUALOR_FACES if set_kind == Kind.SQUALOR else LUXURY_FACES
	for slot: int in roles.size():
		var prop: Dictionary = role_prop(roles[slot], height)
		if prop.is_empty():
			continue
		var face: Vector2 = faces[slot].normalized()
		var basis: Basis = Basis(Vector3.UP, atan2(face.x, face.y))
		var size: Vector3 = prop["size"]
		var foot: Vector3 = Vector3(places[slot].x, 0.0, places[slot].y) + basis.z * float(prop["ahead"])
		var made: Dictionary = _footprint(String(roles[slot]), basis, foot + Vector3.UP * size.y * 0.5, size, 0.0)
		made["slot"] = slot
		out.append(made)
	return out

## True when a rain bundle dropped at `at` (LUXURY frame, x/z) lands on open
## lawn: RAIN_CLEAR outside every footprint in `keep_clear` (`footprints`: the
## pool and its coping, the props, the piles, the roles' seats and tub) and
## RAIN_CLEAR + FIGURE_RADIUS from every family place (`keep_clear_points`),
## and LAP_KEEP off the mom's lap (PT14-3: she never runs through cash).
static func rain_lands_clear(at: Vector2, keep_clear: Array[Dictionary]) -> bool:
	if lap_gap(at) < LAP_KEEP:
		return false
	for box: Dictionary in keep_clear:
		if outside_by(box, at) < RAIN_CLEAR:
			return false
	for spot: Vector2 in keep_clear_points():
		if at.distance_to(spot) < RAIN_CLEAR + FIGURE_RADIUS:
			return false
	return true

# ---- props ----

## A cardboard box `size` big, its base centre at `at`; `open` > 0 lifts flaps.
func _carton(at: Transform3D, size: Vector3, open: float) -> void:
	_box(&"cardboard", size, at * Transform3D(Basis(), Vector3(0.0, size.y * 0.5, 0.0)))
	if open > 0.0:
		for side: float in [-1.0, 1.0]:
			var hinge: Transform3D = at * Transform3D(Basis(), Vector3(side * size.x * 0.5, size.y, 0.0))
			var flap: Transform3D = hinge * Transform3D(Basis(Vector3.BACK, side * deg_to_rad(-55.0)), Vector3.ZERO)
			_box(&"cardboard", Vector3(size.x * 0.48, 1.2, size.z * 0.96),
				flap * Transform3D(Basis(), Vector3(side * size.x * 0.24, 0.0, 0.0)))
	else:
		_box(&"tape", Vector3(size.x * 0.14, 0.6, size.z + 0.4), at * Transform3D(Basis(), Vector3(0.0, size.y + 0.3, 0.0)))

## A cardboard box with a body `size` big, its base centre at `at`: the Kenney
## box (open: flaps out, `open` > 0), or the primitive carton without the file.
func _box_prop(at: Transform3D, size: Vector3, open: float) -> void:
	var file: String = "cardboard_box_open" if open > 0.0 else "cardboard_box"
	var spread: Vector3 = Vector3(size.x * OPEN_BOX_SPREAD, size.y, size.z) if open > 0.0 else size
	if not _kenney(file, spread, at):
		_carton(at, size, open)

## The size of Kenney piece `file` as imported (cm); ZERO when it is not there.
static func kenney_size(file: String) -> Vector3:
	var mesh: Mesh = _kenney_mesh(file)
	return mesh.get_aabb().size if mesh != null else Vector3.ZERO

static func _kenney_mesh(file: String) -> Mesh:
	if _mesh_cache.has(file):
		return _mesh_cache[file]
	var path: String = KENNEY_DIR + file + ".glb"
	if file == "" or not ResourceLoader.exists(path):
		return null
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return null
	var made: Node = scene.instantiate()
	var view: MeshInstance3D = made as MeshInstance3D
	if view == null:
		var found: Array[Node] = made.find_children("*", "MeshInstance3D", true, false)
		view = found[0] as MeshInstance3D if not found.is_empty() else null
	var mesh: Mesh = view.mesh if view != null else null
	made.free()
	_mesh_cache[file] = mesh
	return mesh

## Kenney piece `file` stretched to `size` (its base centre at `at`, its front
## +Z), merged into this set's meshes surface by surface in `colours`, else
## KENNEY_COLOURS (an unlisted name: cardboard). False when the file is not there.
func _kenney(file: String, size: Vector3, at: Transform3D,
		colours: Dictionary[String, StringName] = NO_COLOURS) -> bool:
	var mesh: Mesh = _kenney_mesh(file)
	if mesh == null:
		return false
	var natural: Vector3 = mesh.get_aabb().size
	var stretch: Vector3 = Vector3(size.x / maxf(natural.x, 0.01), size.y / maxf(natural.y, 0.01),
		size.z / maxf(natural.z, 0.01))
	for surface: int in mesh.get_surface_count():
		var material: Material = mesh.surface_get_material(surface)
		var named: String = material.resource_name if material != null else ""
		var key: StringName = colours.get(named, KENNEY_COLOURS.get(named, &"cardboard"))
		_append_stretched(key, mesh.surface_get_arrays(surface), stretch, at)
	return true

## An instant-noodle cup, base centre at `at`.
func _cup(at: Transform3D) -> void:
	_cylinder(&"white", 5.2, 4.0, 11.0, at * Transform3D(Basis(), Vector3(0.0, 5.5, 0.0)))
	_cylinder(&"red", 4.9, 4.6, 3.0, at * Transform3D(Basis(), Vector3(0.0, 6.5, 0.0)))
	_cylinder(&"noodle", 5.0, 5.0, 0.8, at * Transform3D(Basis(), Vector3(0.0, 10.8, 0.0)))

## The SOLD board (PT10-11) on a tall estate-agent post, its foot at `foot`: an
## arm from the post's top, the board hanging from it on two short rods, its
## bottom SOLD_BOARD_BOTTOM over the foot (clear of the railings), facing +Z.
func _sign(foot: Vector3) -> void:
	var board_size: Vector2 = SOLD_BOARD
	_box(&"wood", Vector3(9.0, SOLD_POST, 9.0), Transform3D(Basis(), foot + Vector3(0.0, SOLD_POST * 0.5, 0.0)))
	var reach: float = board_size.x + 16.0
	var arm_y: float = SOLD_POST - 10.0
	_box(&"wood", Vector3(reach, 8.0, 8.0), Transform3D(Basis(), foot + Vector3(reach * 0.5, arm_y, 0.0)))
	var middle_x: float = 12.0 + board_size.x * 0.5
	var board: Vector3 = foot + Vector3(middle_x, SOLD_BOARD_BOTTOM + board_size.y * 0.5, 0.0)
	_box(&"red", Vector3(board_size.x, board_size.y, 2.5), Transform3D(Basis(), board))
	_box(&"white", Vector3(board_size.x - 12.0, board_size.y - 12.0, 2.9), Transform3D(Basis(), board + Vector3(0.0, 0.0, 0.4)))
	var hang: float = arm_y - 4.0 - (SOLD_BOARD_BOTTOM + board_size.y)
	for side: float in [-1.0, 1.0]:
		_box(&"chrome", Vector3(1.0, hang, 1.0), Transform3D(Basis(), foot + Vector3(middle_x + side * board_size.x * 0.38,
			SOLD_BOARD_BOTTOM + board_size.y + hang * 0.5, 0.0)))
	var words: Label3D = Label3D.new()
	words.text = _sign_text
	words.font_size = 160
	words.pixel_size = 0.3
	words.outline_size = 0
	words.modulate = COLOURS[&"red"][0]
	if _font != null:
		words.font = _font
	words.position = board + Vector3(0.0, 0.0, 2.2)
	words.double_sided = false
	add_child(words)

## PT12-2: the pool as one clean piece (no boxes): a stone coping around the
## water, POOL_EDGE wide and POOL_RIM over the lawn, its outer and inner top
## edges chamfered, mitred at the corners; under its inner edge a light tiled
## wall going down past the water, which lies POOL_WATER_DROP under the coping.
func _pool() -> void:
	var water: float = POOL_RIM - POOL_WATER_DROP
	var c: float = POOL_CHAMFER
	var e: float = POOL_EDGE
	# The cross-section from the lawn outside, over the top, down to the water:
	# (how far out from the water's edge, height).
	var stone: Array[Vector2] = [Vector2(e, 0.0), Vector2(e, POOL_RIM - c), Vector2(e - c, POOL_RIM),
		Vector2(c, POOL_RIM), Vector2(0.0, POOL_RIM - c)]
	var tile: Array[Vector2] = [Vector2(0.0, POOL_RIM - c), Vector2(0.0, water - 2.0)]
	for part: Array in [[&"stone", stone], [&"tile", tile]]:
		var profile: Array[Vector2] = []
		profile.assign(part[1])
		for i: int in profile.size() - 1:
			_pool_band(part[0], profile[i], profile[i + 1])
	var half: Vector2 = POOL_SIZE * 0.5
	var corners: Array[Vector3] = [Vector3(-half.x, water, -half.y), Vector3(half.x, water, -half.y),
		Vector3(half.x, water, half.y), Vector3(-half.x, water, half.y)]
	for i: int in corners.size():
		corners[i] += POOL_AT
	_quad(&"water", corners[0], corners[1], corners[2], corners[3], Vector3.UP)

## One band of the pool's cross-section, from profile point `p` to `q` (out from
## the water's edge, height), all the way round, mitred at the corners.
func _pool_band(key: StringName, p: Vector2, q: Vector2) -> void:
	var outwards: Array[Vector3] = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
	var signs: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var along: Vector2 = q - p
	var flat_normal: Vector2 = Vector2(along.y, -along.x).normalized()
	for side: int in 4:
		var a: Vector2 = signs[side]
		var b: Vector2 = signs[(side + 1) % 4]
		var corner: Callable = func(s: Vector2, at: Vector2) -> Vector3:
			var half: Vector2 = POOL_SIZE * 0.5 + Vector2(at.x, at.x)
			return POOL_AT + Vector3(s.x * half.x, at.y, s.y * half.y)
		var normal: Vector3 = (outwards[side] * flat_normal.x + Vector3.UP * flat_normal.y).normalized()
		_quad(key, corner.call(a, p), corner.call(b, p), corner.call(b, q), corner.call(a, q), normal)

## A flat quad (two triangles) facing `normal`, wound for Godot's front faces.
func _quad(key: StringName, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	var tool: SurfaceTool = _tool(key)
	for tri: Array in [[a, b, c], [a, c, d]]:
		var p0: Vector3 = tri[0]
		var p1: Vector3 = tri[1]
		var p2: Vector3 = tri[2]
		if (p1 - p0).cross(p2 - p0).dot(normal) > 0.0:
			var swap: Vector3 = p1
			p1 = p2
			p2 = swap
		for point: Vector3 in [p0, p1, p2]:
			tool.set_normal(normal)
			tool.add_vertex(point)

## PT12-2: a tumbler with an orange drink in it (for the armchair winner's
## hand), base at the origin.
static func drink() -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "Drink"
	# Opaque: the juice is the body, a pale glass rim above it and a thick base.
	made._cylinder(&"glass", 3.1, 3.1, 1.2, Transform3D(Basis(), Vector3(0.0, 0.6, 0.0)))
	made._cylinder(&"drink", 3.45, 3.1, 7.6, Transform3D(Basis(), Vector3(0.0, 5.0, 0.0)))
	made._cylinder(&"glass", 3.6, 3.45, 2.2, Transform3D(Basis(), Vector3(0.0, 9.9, 0.0)))
	made._finish()
	return made

## The gold bathtub, its centre at `at`, long way along Z, rim at `rim`.
func _tub(at: Transform3D, rim: float) -> void:
	var body: Transform3D = at * Transform3D(Basis().scaled(Vector3(1.0, 1.0, 1.9)), Vector3(0.0, rim * 0.5 + 8.0, 0.0))
	_cylinder_scaled(&"gold", 42.0, 36.0, rim - 16.0, body)
	_cylinder_scaled(&"gold", 45.0, 45.0, 6.0, at * Transform3D(Basis().scaled(Vector3(1.0, 1.0, 1.85)), Vector3(0.0, rim - 2.0, 0.0)))
	_cylinder_scaled(&"foam", 40.0, 40.0, 3.0, at * Transform3D(Basis().scaled(Vector3(1.0, 1.0, 1.85)), Vector3(0.0, rim - 1.0, 0.0)))
	# Bubbles on the foam, and four gold feet.
	for b: Vector3 in [Vector3(-20, 0, 40), Vector3(18, 0, 52), Vector3(-8, 0, -50), Vector3(24, 0, -30), Vector3(-26, 0, -10)]:
		_sphere(&"foam", 10.0, at * Transform3D(Basis(), b + Vector3(0.0, rim + 2.0, 0.0)))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_sphere(&"gold", 8.0, at * Transform3D(Basis(), Vector3(sx * 30.0, 6.0, sz * 60.0)))

## A pile of bundles (`pile_bundles`): `base` x `base` on the bottom layer,
## `layers` high, each layer one smaller, its base centre at `at`.
func _pile(at: Transform3D, base: int, layers: int, wide: int = 0) -> void:
	var placed: Array[Transform3D] = []
	for bottom: Vector3 in pile_bundles(base, layers, _bundle_size, wide):
		placed.append(at * Transform3D(Basis(), bottom))
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _bundle_mesh if _bundle_mesh != null else _plain_bundle()
	many.instance_count = placed.size()
	var lift: Vector3 = Vector3(0.0, -_bundle_aabb_bottom(), 0.0)
	for i: int in placed.size():
		many.set_instance_transform(i, placed[i] * Transform3D(Basis(), lift))
	var drawn: MultiMeshInstance3D = MultiMeshInstance3D.new()
	drawn.multimesh = many
	if _bundle_material != null:
		drawn.material_override = _bundle_material
	add_child(drawn)

func _bundle_aabb_bottom() -> float:
	return _bundle_mesh.get_aabb().position.y if _bundle_mesh != null else -_bundle_size.y * 0.5

func _plain_bundle() -> Mesh:
	var box: BoxMesh = BoxMesh.new()
	box.size = _bundle_size
	var green: StandardMaterial3D = StandardMaterial3D.new()
	green.albedo_color = Color(0.45, 0.6, 0.4)
	box.material = green
	return box

# ---- merging ----

func _material(key: StringName) -> StandardMaterial3D:
	if not _materials.has(key):
		var spec: Array = COLOURS[key]
		var made: StandardMaterial3D = StandardMaterial3D.new()
		made.albedo_color = spec[0]
		made.roughness = spec[1]
		made.metallic = spec[2]
		_materials[key] = made
	return _materials[key]

func _tool(key: StringName) -> SurfaceTool:
	if not _tools.has(key):
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = tool
	return _tools[key]

func _box(key: StringName, size: Vector3, at: Transform3D) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	_tool(key).append_from(box, 0, at)

func _cylinder(key: StringName, top: float, bottom: float, height: float, at: Transform3D) -> void:
	var tube: CylinderMesh = CylinderMesh.new()
	tube.top_radius = top
	tube.bottom_radius = bottom
	tube.height = height
	tube.radial_segments = 16
	tube.rings = 1
	_tool(key).append_from(tube, 0, at)

## A cylinder squashed by a scale in `at` (the tub's oval): the scale goes into
## the mesh's radius per axis instead, so the normals stay unit length.
func _cylinder_scaled(key: StringName, top: float, bottom: float, height: float, at: Transform3D) -> void:
	var stretch: Vector3 = at.basis.get_scale()
	var tube: CylinderMesh = CylinderMesh.new()
	tube.top_radius = top
	tube.bottom_radius = bottom
	tube.height = height
	tube.radial_segments = 20
	tube.rings = 1
	_append_stretched(key, tube.surface_get_arrays(0), stretch, Transform3D(at.basis.orthonormalized(), at.origin))

## One surface's `arrays` scaled per axis by `stretch` (normals kept unit length,
## which `append_from` with a scaled transform would not), then placed by `at`.
func _append_stretched(key: StringName, arrays: Array, stretch: Vector3, at: Transform3D) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i: int in points.size():
		points[i] = points[i] * stretch
		if i < normals.size():
			normals[i] = (normals[i] / stretch).normalized()
	arrays[Mesh.ARRAY_VERTEX] = points
	if not normals.is_empty():
		arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	var squashed: ArrayMesh = ArrayMesh.new()
	squashed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_tool(key).append_from(squashed, 0, at)

func _sphere(key: StringName, radius: float, at: Transform3D) -> void:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 10
	ball.rings = 5
	_tool(key).append_from(ball, 0, at)

## Commits every material's merged geometry as one mesh instance each.
func _finish() -> void:
	for key: StringName in _tools:
		var mesh: ArrayMesh = _tools[key].commit()
		if mesh.get_surface_count() == 0:
			continue
		var drawn: MeshInstance3D = MeshInstance3D.new()
		drawn.mesh = mesh
		drawn.material_override = _material(key)
		drawn.name = String(key)
		add_child(drawn)
	_tools.clear()
