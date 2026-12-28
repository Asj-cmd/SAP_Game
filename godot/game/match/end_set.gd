class_name EndSet
extends Node3D
## The two sets of the match end sequence (PT6-11), built at the start of the
## sequence and freed when it ends. Never in LevelDef, collision or the sim;
## nothing here is read by a rule.
##
## SQUALOR (PT10-11, PT12-2, PT15-15), on the pavement in front of the losing
## family's own house, at the street kerb: they sit on cardboard boxes among their
## belongings, with their sofa (the teddy bear on it), the TV on a box, an open
## box, a metal bin with a fire in it (a drawn flame and smoke, `fire.gdshader` /
## `smoke.gdshader`) and instant-noodle cups about them, and a SOLD board on a
## tall post in their front lawn behind the railings. The street's own hydrant
## and mailbox (ExteriorBuilder) stand among them; the layout leaves their spots
## clear.
## LUXURY, on the winners' back lawn: a pool, two armchairs (a winner sits in
## one, cash on the other), a throne of stacked cash bundles (PT19-6, replacing
## the gold bathtub), two potted plants, two piles of cash bundles and the notes
## the son flicks off his bundle, piling up round his feet.
##
## PT12-2: fewer, better props. Every piece of furniture, the boxes, the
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

## The roles of a set, one per member of a whole family (index = slot at 4v4: 0
## dad, 1 mom, 2 daughter, 3 son); `roles_for` says which a smaller family plays.
## PT17-5 (REVIEW, replacing PT15-15's roles; autobuild/ENDING_STORYBOARD.md): a
## gag for every member, two per shot (EndSequence.SHOTS: shot A the adults,
## shot B the kids). The gag belongs to the SLOT, whichever body plays it (Kid
## Swap). Losers: the dad sobs into both hands on his box, his noodle cup beside
## him, a tag "DAD - OFFERS" on him (L-A); the mom runs a yard sale behind a table
## of their things with price tags (L-A); the daughter shakes an empty piggy bank
## upside down until one coin falls out (L-B); the son toasts one noodle over the
## bin fire (L-B). Winners: the dad on his back on the cash pile doing the money
## angel (W-A); the mom fans herself with a fan of notes, a small smug dance (W-A);
## the daughter sits on a throne of stacked cash bundles, legs crossed, shades
## on, fanning herself with a fan of notes (W-B; PT19-6, replacing the gold tub);
## the son makes it rain, flicking single notes off the fat bundle in his other
## hand, which flutter down and pile up round his feet (W-B; PT18-4, PT19-6).
## Then every winner stands in a row for the family photo (PHOTO_ROLES). Where
## they are is `pose_at` (a pure function of the scene's time), what they play `clip_at`.
const SQUALOR_ROLES: Array[StringName] = [&"noodle_sob", &"yard_sale", &"piggy_shake", &"toast_noodle"]
const LUXURY_ROLES: Array[StringName] = [&"money_angel", &"fan_dance", &"throne", &"make_rain"]
## The family photo: every winner in a row in front of their house, facing the
## camera (PHOTO_SPOTS by slot). PT18-4 (REVIEW): each in its own swagger pose,
## its role (and clip) by slot: the dad's hands on his hips, the mom's fan held
## high, the daughter's arms crossed, the son presenting the cash pyramid
## (PHOTO_PYRAMID) beside him, his fan at his chest. PHOTO_FANS hold a fan.
const PHOTO_ROLES: Array[StringName] = [&"photo_hips", &"photo_fan", &"photo_cross", &"photo_present"]
const PHOTO_FANS: Array[StringName] = [&"photo_fan", &"photo_present"]
const PHOTO_SPOTS: Array[Vector2] = [Vector2(0, -300), Vector2(95, -300), Vector2(-90, -300), Vector2(185, -300)]
const PHOTO_FACE: Vector2 = Vector2(0, 1)
## PT18-4: the photo's cash pyramid, only in the photo: PHOTO_PYRAMID_LAYERS rows
## of bundles (4-3-2-1, each row PHOTO_PYRAMID_DEEP bundles deep), its base's
## middle PHOTO_PYRAMID_GAP right of the rightmost member in the row (the son at
## 4v4: set x 306; PT18-4 round 1: at 2v2 it stood 2 m from the mom) and at
## PHOTO_PYRAMID_Z, in front of the dad's bed pile; turned so the bundles' "100"
## reads upright from the camera.
const PHOTO_PYRAMID_GAP: float = 121.0
const PHOTO_PYRAMID_Z: float = -262.0
const PHOTO_PYRAMID_LAYERS: int = 4
const PHOTO_PYRAMID_DEEP: int = 2
## The drawn heights the pure paths and bundle plans assume per slot (STYLE.md
## §2.2: dad, mom, elder child, younger child).
const SLOT_HEIGHTS: Array[float] = [180.0, 176.0, 160.0, 145.0]
## Where each role (by index) is in the set's frame (x, z) and which way it
## faces (moving roles: `pose_at`).
## SQUALOR (PT10-11): the row along the pavement, the kerb's inner edge at
## SQUALOR_KERB; the street hydrant stands at SQUALOR_HYDRANT. PT17-5: the dad on
## his box, the mom behind the sale table (`sale_table`) left of him; the son at
## the bin, the daughter right of him, all facing the road but the son.
const SQUALOR_SPOTS: Array[Vector2] = [Vector2(60, 0), Vector2(-95, -60), Vector2(365, 12), Vector2(250, 0)]
const SQUALOR_FACES: Array[Vector2] = [Vector2(0.1, 1), Vector2(0, 1), Vector2(-0.25, 1), Vector2(-1, 0.25)]
## Where the street is in the SQUALOR frame (GameMain places the frame from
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
## PT17-7: 185 (was 250): the L-A shot cut the board's top off, SOLD unread.
const SOLD_BOARD_BOTTOM: float = 185.0
## LUXURY (PT17-5): the dad's old lane (his bed pile, LUXURY_PILES[0], is where
## he lies: `angel_lying`), the mom beside his head fanning herself, the
## daughter on her cash throne (where the gold tub stood; PT19-6: turned to face
## W-B's camera, it was -x), the son on the lawn by the fence side (+x). PT18-4:
## he faces W-B's camera (was the fence), flicking notes toward it.
const LUXURY_SPOTS: Array[Vector2] = [Vector2(835, -350), Vector2(330, -330), Vector2(760, 230), Vector2(860, 40)]
const LUXURY_FACES: Array[Vector2] = [Vector2(-1, 0), Vector2(0.35, 1), Vector2(-0.92, -0.4), Vector2(-1, 0.2)]
## PT17-5: the boundary fence in the LUXURY frame (measured: the set's +x is the
## way to the fence for both families, the houses are point-symmetric): its line
## (x) and how high a bundle must be to clear it.
const FENCE_X: float = 1690.0
const FENCE_CLEAR: float = 170.0
## PT18-4 / PT19-6 (REVIEW): the winners' son makes it rain. Every RAIN_EVERY
## from RAIN_FIRST (the `make_rain` clip's flicks) his right hand picks a note off
## the top of the bundle in his left (RAIN_GRAB seconds before: the note rides
## his fingers from the bundle, `grab`) and flicks it out to his right; it pops
## up RAIN_POP in RAIN_POP_TIME, then flutters down for its own fall time
## (RAIN_FALL_MIN..MAX), spinning, swaying and rocking, and lands flat round his
## feet: inside RAIN_PILE_RADIUS of a point RAIN_PILE_SIDE to his right and
## RAIN_PILE_AHEAD in front, never nearer his middle than RAIN_FEET_CLEAR. Each
## note's randomness is a hash of the match seed and its number (`note_rand`),
## so every machine and a replay draw the same rain. A note that lands on others
## lies RAIN_NOTE_STEP over the highest one it overlaps (RAIN_NOTE_OVERLAP), so
## the pile grows. A pure function of the scene's time (`flyer_at`).
## RAIN_HAND (shares of his height, right / up / forward) is where the flick
## leaves when the skeleton was not measured (EndFlow measures it: `set_rain_hands`).
## PT19-7 (PT19-6 REDO): the clip's hold now lays the right fingertips on the
## bundle's top face and the flick ends out to his right at chest height (both
## were solved on a stale skeleton before: the hand hung at his hip); the
## fallbacks follow those fingertips, and the pile moved out (RAIN_PILE_SIDE 38
## -> 48, RAIN_FEET_CLEAR 32 -> 42: a note lay across his right shoe).
const RAIN_EVERY: float = 0.3
const RAIN_FIRST: float = 0.12
const RAIN_GRAB: float = 0.12
const RAIN_HAND: Vector3 = Vector3(0.34, 0.7, 0.15)
const RAIN_GRAB_HAND: Vector3 = Vector3(0.06, 0.72, 0.23)
const RAIN_POP: float = 8.0
const RAIN_POP_TIME: float = 0.15
const RAIN_FALL_MIN: float = 1.3
const RAIN_FALL_MAX: float = 2.0
const RAIN_PILE_SIDE: float = 48.0
const RAIN_PILE_AHEAD: float = 24.0
const RAIN_PILE_RADIUS: float = 24.0
const RAIN_FEET_CLEAR: float = 42.0
const RAIN_NOTE_OVERLAP: float = 13.0
const RAIN_NOTE_STEP: float = 0.3
## A thrown note: NOTE_SIZE, this thin, lying flat a hair over the lawn.
const RAIN_NOTE_LIFT: float = 0.4
## PT19-6 (REVIEW): the winners' daughter's throne of stacked cash bundles (the
## gameplay bundle, `throne_bundles`), where the gold tub stood, fitted to her
## sitting body like the losers' box: the seat block THRONE_SEAT_ACROSS bundles
## side by side (long side front to back), its front edge THRONE_SEAT_FRONT
## behind her knees, its top her seat height (a thinner top layer makes up the
## rest); a back of THRONE_BACK_LAYERS layers of THRONE_SEAT_ACROSS bundles
## behind it with a stepped crest (two, then one); an arm of bundles either
## side, THRONE_ARM_OVER over the seat.
const THRONE_SEAT_ACROSS: int = 3
const THRONE_SEAT_FRONT: float = 5.0
const THRONE_BACK_LAYERS: int = 5
const THRONE_ARM_OVER: float = 18.0
## PT18-4 (REVIEW): the winners' dad's bling (`gold_chains`, `gold_watch`, the big
## `sunglasses`), on him in W-A and the photo. BLING_CHAINS per chain (cm at 180
## tall): half width, depth of the U, its lowest point over the long one's;
## BLING_CHEST_BACK how far the ends bend back with the chest; BLING_LENS how much
## bigger his lenses are; BLING_WRIST the watch band's radius.
const BLING_CHAINS: Array[Vector3] = [Vector3(9.0, 17.0, 0.0), Vector3(7.0, 11.0, 6.0)]
const BLING_CHEST_BACK: float = 5.0
const BLING_LENS: float = 1.6
const BLING_WRIST: float = 3.3
## PT18-4 round 1: a chain link's thickness (cm; 0.9 did not read with him lying down in W-A).
const BLING_LINK: float = 1.5
## The fan of notes (the winners' mom, every winner in the photo): NOTE_FAN
## notes each NOTE_SIZE (cm), spread NOTE_SPREAD degrees, pinned at the bottom.
const NOTE_FAN: int = 5
const NOTE_SIZE: Vector2 = Vector2(15.6, 7.0)
const NOTE_SPREAD: float = 70.0
## The losers' daughter's piggy bank (body length cm; PT19-5 the Sketchfab model
## PIGGY_MODEL) and its coins: PT19-5 COIN_COUNT gold coins (COIN_MODEL, COIN_SIZE
## across, COIN_THICK thick, shiny metal COIN_METAL / COIN_ROUGH) leave the slot
## COIN_EVERY apart from COIN_AT seconds into her shot (L-B), each spinning as it
## falls, bouncing twice off the pavement (COIN_BOUNCE of its speed kept each
## time) and coming to rest flat (`coin_pose`). It was one flat yellow disc.
const PIGGY_MODEL: String = "sketchfab/piggy_bank"
const PIGGY_LENGTH: float = 26.0
const PIGGY_SMALLEST: float = 18.0
const COIN_MODEL: String = "sketchfab/coin_gold"
const COIN_COUNT: int = 5
const COIN_AT: float = 0.75
const COIN_EVERY: float = 0.35
const COIN_SIZE: float = 7.0
const COIN_THICK: float = 0.6
const COIN_METAL: float = 0.9
const COIN_ROUGH: float = 0.3
const COIN_GRAVITY: float = 981.0
const COIN_BOUNCE: float = 0.35
## The yard sale's price tags (text, where on the set: a point in front of the
## piece it hangs on, set frame) and the sign leaning on the table. Words come
## from words.cfg (`Words`), these are the fallbacks.
## PT19-2: on the microwave's front, the toaster's front and the floor lamp's pole.
const SALE_TAGS: Array[Dictionary] = [
	{"key": &"end_tag_microwave", "text": "10", "at": Vector3(-128.0, 92.0, 28.5)},
	{"key": &"end_tag_toaster", "text": "2", "at": Vector3(-55.0, 85.0, 13.5)},
	{"key": &"end_tag_lamp", "text": "5", "at": Vector3(-210.0, 100.0, -26.5)},
]
const SALE_SIGN_AT: Vector3 = Vector3(-95.0, 0.0, 40.0)
const SALE_SIGN: Vector2 = Vector2(76.0, 30.0)
## PT15-16 REDO (REVIEW): the winners' dad lies on his BACK on the bed pile
## doing the money angel (the `angel` clip: the standing body, arms swept from
## his sides to over his head and back, legs opening and closing, every
## 1.6 s, a loop). He is laid face up, his head toward his facing
## (LUXURY_FACES[0]), his feet ANGEL_FEET behind the pile's middle (the heels
## just past the top layer's end, the back of his head at its other end), his
## back ANGEL_REST over the top layer. PT14-3's run and dive (face down, the
## swim clip) were never on screen after PT15-15 and are gone; ANGEL_TAKEOFF_X
## is kept as the lane the rain keeps clear.
const ANGEL_TAKEOFF_X: float = 685.0
## PT17-7 round 2: -2.5 (was 0.5). A level side frame showed a gap of lawn
## between his back and the pile: the bundle's box top is its fanned top notes'
## corners, its back is ~1 cm off the measure, so he now sinks 2.5 cm into the
## loose top notes (his arms at most 1 cm past their flat top).
const ANGEL_REST: float = -2.5
const ANGEL_FEET: float = 95.5
## Measured on the dad in the `angel` clip (tools/end_pose_probe.gd --pitch=-90,
## over the whole sweep), cm at 180 tall, in his STANDING space (x left, y up
## from the soles, z ahead): the deepest point behind him inside 40 either side
## of his middle (his back, and his arms near the shoulders), which rests on
## the pile.
const ANGEL_BACK_DEPTH: float = 36.3
## His drawn body as boxes (same space), over the whole sweep: the body with
## the arms inside 42 either side (lowest: the back), the legs (feet out to 55
## at the widest), and each arm out past 42 (it is 3 cm deeper only out there,
## over the bottom layer or the lawn).
const ANGEL_LYING_BODY: Array[AABB] = [
	AABB(Vector3(-42.0, -1.7, -36.3), Vector3(84.0, 194.2, 45.3)),
	# PT17-7: re-measured with ANGEL_HIP_BACK 15 (legs as low as his back).
	AABB(Vector3(-55.0, -1.7, -35.0), Vector3(102.0, 91.5, 37.4)),
	AABB(Vector3(42.0, 61.0, -39.3), Vector3(64.0, 132.0, 32.4)),
	AABB(Vector3(-106.0, 61.0, -39.3), Vector3(64.0, 132.0, 32.4)),
]
## A sinking bundle goes this far under the water and is gone.
const SINK_DEPTH: float = 30.0
const SINK_TIME: float = 0.4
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
	&"black_plastic": [Color(0.05, 0.05, 0.05), 0.5, 0.0],
	&"grey_plastic": [Color(0.32, 0.33, 0.34), 0.6, 0.0],
	# PT17-5: the piggy bank, its coin, the tags' card and ink.
	&"pink": [Color(0.93, 0.6, 0.66), 0.45, 0.0],
	&"pink_dark": [Color(0.78, 0.42, 0.5), 0.6, 0.0],
	&"card": [Color(0.97, 0.95, 0.86), 0.9, 0.0],
	# PT17-7: the coin (PT19-5: only if its model is missing).
	&"coin": [Color(1.0, 0.78, 0.28), 0.35, 0.15],
	# PT18-3: the dad's tears (`_material` adds a faint glow of the same colour,
	# so a drop in his shadow stays pale blue).
	&"tear": [Color(0.66, 0.86, 1.0), 0.08, 0.0],
}
## PT15-15: set colours drawn with the house's furniture materials instead
## (PT15-12's oak and linen, ArtTheme `by_source_name`), so the winners' lounge
## chair matches the house's realistic look.
const THEME_DRESSED: Dictionary[StringName, String] = {&"teak": "wood", &"cushion": "fabric"}
## PT10-11: per-piece surface colours for the losers' furniture (over KENNEY_COLOURS).
const NO_COLOURS: Dictionary[String, StringName] = {}
const SHABBY_ARMCHAIR: Dictionary[String, StringName] = {"fabric": &"armchair", "wood": &"wood"}
const SHABBY_SOFA: Dictionary[String, StringName] = {"fabric": &"sofa", "wood": &"wood"}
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
	# PT17-5: the yard sale, priced (SALE_TAGS). PT19-2 (REVIEW): the Sketchfab
	# folding table (in the old table's footprint), their microwave and toaster on
	# it, the floor lamp beside it, a box under it and a pile of boxes behind.
	{"name": "sale_table", "file": "sketchfab/folding_table", "at": Vector2(-95, 0), "size": Vector3(150, 74, 66)},
	{"name": "microwave", "file": "sketchfab/microwave_sf", "on": "sale_table", "at": Vector2(-35, 2), "y": 1.0,
		"turn": 8.0, "scale": 1.0},
	{"name": "toaster", "file": "sketchfab/toaster_sf", "on": "sale_table", "at": Vector2(40, 4), "y": 1.0,
		"turn": -12.0, "scale": 1.0},
	{"name": "floor_lamp", "file": "sketchfab/floor_lamp", "at": Vector2(-210, -30), "scale": 1.0},
	{"name": "box_under", "file": "sketchfab/cardboard_box", "at": Vector2(-130, -6), "turn": 10.0, "scale": 1.0},
	{"name": "boxes", "file": "sketchfab/cardboard_boxes", "at": Vector2(-235, -108), "turn": 8.0, "scale": 0.6},
	{"name": "open_box", "file": "cardboard_box_open", "at": Vector2(410, -84), "turn": 12.0,
		"size": Vector3(52.0 * 37.2 / 21.3, 40, 46)},
	{"name": "bin", "file": "trashcan", "at": Vector2(168, 40), "turn": 10.0, "scale": 1.0, "colours": SHABBY_BIN},
]
const LUXURY_PROPS: Array[Dictionary] = [
	{"name": "spare_chair", "file": "lounge_chair", "at": Vector2(-470, -90), "turn": 18.0, "seat": 40.0},
	{"name": "plant_l", "file": "potted_plant", "at": Vector2(-250, -170), "scale": 1.3},
	# PT17-7: moved out of the photo's frame (it stood under the page's stamp).
	{"name": "plant_r", "file": "potted_plant", "at": Vector2(-400, -300), "scale": 1.3},
	# PT19-6: the gold tub is gone; the daughter's cash throne is her role's prop
	# (`role_prop`, `throne_bundles`).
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
	# PT17-7: 6 long (was 5): his heels hung past the far end, in the air.
	# PT17-7 round 1: turned 180 (same footprint) so the bundles' "100" reads upright
	# from the W-A camera, not "OOL".
	# The extra bundle grows it away from the mom (x 522, was 500), so the end by
	# her fan dance stays where it was.
	{"name": "bed", "at": Vector2(522, -350), "turn": 180.0, "base": 6, "wide": 4, "layers": 2},
	# PT17-7 round 1: 160 (was -20, the same footprint): "100" upright in the photo.
	{"at": Vector2(-110, -205), "turn": 160.0, "base": 3, "layers": 2},
	# PT13-5: one bundle (a 2 x 2 pile of the real 44 cm bundles hung off the
	# seat; the test had measured it with a toy bundle size).
	{"on": "spare_chair", "base": 1, "layers": 1},
]
## How near a figure's middle may come to a prop it does not use (its drawn
## body's half width, about), for the clipping test and the layout.
const FIGURE_RADIUS: float = 24.0
## The noodle cups on the pavement (x, z), and one tipped over in the gutter.
const CUPS: Array[Vector2] = [Vector2(-5, 58), Vector2(225, 55), Vector2(305, 64)]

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
## PT18-3: the crying dad's "DAD - OFFERS" card hangs on a string from his neck
## (`neck_tag`): the card's top NECK_TAG_DROP under the string's knot at the
## front of his neck, the two strands from the card's holes, NECK_TAG_STRING thick.
const NECK_TAG_DROP: float = 10.0
const NECK_TAG_STRING: float = 0.35
## PT18-3 (REVIEW, D2: the end sequence only): his tears, TEAR_COUNT pale-blue
## drops (`tear`, TEAR_RADIUS round) leaving from under his right hand one every
## TEAR_EVERY seconds, each falling for TEAR_FALL under TEAR_GRAVITY (cm/s²) and
## then gone (it reaches his lap), alternately TEAR_SPREAD either side. A pure
## function of the scene's time (`tear_at`).
const TEAR_COUNT: int = 4
const TEAR_EVERY: float = 0.16
const TEAR_FALL: float = 0.32
const TEAR_GRAVITY: float = 520.0
const TEAR_RADIUS: float = 1.3
const TEAR_SPREAD: float = 1.8
## PT15-15 (REVIEW): the bin fire, two flames drawn by `fire.gdshader` on quads
## that turn about UP to face the camera (size cm, offset from the bin's middle
## (x, z), noise seed), their feet FIRE_SINK inside the bin's rim, and one smoke
## plume (`smoke.gdshader`) rising from SMOKE_LIFT over the rim. Each runs on its
## own clock (D2: in the end sequence only). Replaces the cones and puffs.
const FIRE_SHADER: String = "res://game/art/fire.gdshader"
const SMOKE_SHADER: String = "res://game/art/smoke.gdshader"
const FIRE_FLAMES: Array[Dictionary] = [
	{"size": Vector2(40.0, 62.0), "at": Vector2(0.0, 0.0), "seed": 0.0},
	{"size": Vector2(30.0, 46.0), "at": Vector2(7.0, 5.0), "seed": 3.7},
]
const FIRE_SINK: float = 6.0
const SMOKE_SIZE: Vector2 = Vector2(90.0, 210.0)
const SMOKE_LIFT: float = 30.0
## How long the winners' set runs before the front page (its scene's length,
## every shot played: W-A, W-B and the photo).
const WIN_SCENE: float = EndSequence.PAGE_AT - EndSequence.WIN_AT

## Open lawn (`rain_lands_clear`, the thrown notes' landings): RAIN_CLEAR outside the
## pool and its coping, every prop, pile and family spot. PT17-5: the cash rain
## itself is gone (not in the storyboard; it fell through W-A's lens).
const RAIN_CLEAR: float = 45.0
## The roles' seats (the box, the throne) kept clear are sized for this tall a body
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
## PT17-5 (LUXURY): per slot, where it stands for the family photo (same form).
var photo_spots: Array[Dictionary] = []
## PT18-4 (LUXURY): the photo's cash pyramid, hidden until the photo.
var photo_pyramid_node: MultiMeshInstance3D = null
## PT18-5 (PT18-4 REDO): the set's bundle piles (`piles`), which EndFlow hides
## while the photo row is up (cut off at the frame's edges, they crowded the
## pyramid).
var pile_nodes: Array[MultiMeshInstance3D] = []

var _materials: Dictionary[StringName, Material] = {}
var _tools: Dictionary[StringName, SurfaceTool] = {}
var _bundle_mesh: Mesh = null
var _bundle_material: Material = null
var _bundle_size: Vector3 = BUNDLE_SIZE
var _font: Font = null
var _sign_text: String = "SOLD"
## PT13-5: how many slots the family has (`roles_for`), and the bundles in
## flight (`flyers`) drawn by `_flyers`.
var _slots: int = 4
var _flyer_plan: Array[Dictionary] = []
var _flyers: MultiMeshInstance3D = null
## PT19-6: the match seed the son's notes are drawn from (`note_rand`).
## PT30-3 (EndStage): pieces this place leaves out, and the SOLD post's foot and size.
var _without: Array[StringName] = []
var _sold_foot: Vector3 = Vector3(SOLD_FOOT.x, -SOLD_LAWN_DROP, SOLD_FOOT.y)
var _sold_scale: float = 1.0
var _seed: int = 0

## A set of `kind` for a family whose row middle (feet) is `centre` and whose
## camera side is `out` (see the frame above). `bundle_mesh` / `bundle_material`
## draw the cash (may be null: then a plain green box). `font` and `sign_text`
## dress the losers' sign. `slots` is the family's size (PT13-5: the son's
## board, skims and so on only when slot 3 is there). `seed_value` is the
## match's seed (PT19-6: the son's notes).
static func build(set_kind: Kind, centre: Vector3, out: Vector3, bundle_mesh: Mesh,
		bundle_material: Material, font: Font = null, sign_text: String = "SOLD", slots: int = 4,
		seed_value: int = 0, place: Dictionary = {}) -> EndSet:
	var made: EndSet = EndSet.new()
	made._without.assign(place.get("without", []))
	made.kind = set_kind
	made._slots = slots
	made._seed = seed_value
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
	for i: int in roles_for(slots):
		var face: Vector3 = made.transform.basis * Vector3(faces[i].x, 0.0, faces[i].y).normalized()
		made.spots.append({"at": made.transform * Vector3(places[i].x, 0.0, places[i].y),
			"face": face, "role": roles[i]})
		if set_kind == Kind.LUXURY:
			var photo: Transform3D = made.transform * photo_pose(i)
			made.photo_spots.append({"at": photo.origin, "face": photo.basis.z, "role": PHOTO_ROLES[clampi(i, 0, PHOTO_ROLES.size() - 1)]})
	if place.has("sold_at"):
		made._sold_foot = made.transform.affine_inverse() * (place["sold_at"] as Vector3)
		made._sold_scale = float(place["sold_scale"])
	if set_kind == Kind.SQUALOR:
		made._squalor()
	else:
		made._luxury()
	made._finish()
	return made

## PT17-5 (REVIEW): which role (an index into SQUALOR_ROLES / LUXURY_ROLES, the
## slot's own gag) each slot of a family of `slots` plays: the roster's seats
## 0..slots-1, every one its own gag. A member not in the roster drops out with
## its gag (EndSequence.plan drops a shot nobody is left in). 1v1: the dad.
static func roles_for(slots: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in clampi(slots, 1, 4):
		out.append(i)
	return out

## The drawn height the plans assume for role index `role` (its slot's,
## SLOT_HEIGHTS). `_slots` is kept for the callers.
static func role_height(role: int, _slots: int = 4) -> float:
	return SLOT_HEIGHTS[clampi(role, 0, SLOT_HEIGHTS.size() - 1)]

## PT15-15: how far into its role a figure is `local` seconds into its set's
## scene. PT15-16: every role starts at 0.
static func role_time(_role: StringName, local: float) -> float:
	return local

## The clip a role plays (a loop that moves; PT17-5 adds fan_dance, piggy,
## lounge and show_fan, `tools/build_figure_anims.gd`).
static func clip_for(role: StringName) -> StringName:
	match role:
		&"noodle_sob":
			return &"noodle_sob"
		&"yard_sale":
			return &"pitch"
		&"piggy_shake":
			return &"piggy"
		&"toast_noodle":
			return &"toast"
		&"money_angel":
			return &"angel"
		&"fan_dance":
			return &"fan_dance"
		&"throne":
			return &"sit_cross"
		&"make_rain":
			return &"make_rain"
		&"photo_hips", &"photo_fan", &"photo_cross", &"photo_present":
			return role
	return &"idle"

## True for a role that sits on a seat fitted to the body's `sit` clip (the
## losers' dad on his box, PT19-6 the winners' daughter on her cash throne); its
## own clip is a sitting one.
static func sits(role: StringName) -> bool:
	return role == &"noodle_sob" or role == &"throne"

## True for a role whose figure the sequence places every frame (`pose_at`); a
## sitting role stays where `dress_role` put it.
static func moves(role: StringName) -> bool:
	return not sits(role) and not is_photo(role)

## PT18-4: true for a role that stands in the family photo (PHOTO_ROLES).
static func is_photo(role: StringName) -> bool:
	return PHOTO_ROLES.has(role)

## PT18-4: the photo's cash pyramid (set frame), each bundle's bottom middle:
## rows of PHOTO_PYRAMID_LAYERS, PHOTO_PYRAMID_LAYERS - 1, ... 1 bundles side by
## side along x, every row PHOTO_PYRAMID_DEEP deep, PILE_GAP / LAYER_GAP apart.
static func photo_pyramid(bundle: Vector3 = BUNDLE_SIZE, slots: int = 4) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var right: float = -INF
	for slot: int in roles_for(slots):
		right = maxf(right, PHOTO_SPOTS[slot].x)
	var at: Vector2 = Vector2(right + PHOTO_PYRAMID_GAP, PHOTO_PYRAMID_Z)
	for layer: int in PHOTO_PYRAMID_LAYERS:
		var count: int = PHOTO_PYRAMID_LAYERS - layer
		for i: int in count:
			for j: int in PHOTO_PYRAMID_DEEP:
				out.append(Vector3(at.x + (i - (count - 1) * 0.5) * (bundle.x + PILE_GAP),
					layer * (bundle.y + LAYER_GAP),
					at.y + (j - (PHOTO_PYRAMID_DEEP - 1) * 0.5) * (bundle.z + PILE_GAP)))
	return out

## What a role's figure plays `t` seconds into its scene: {clip, at (seconds
## into the clip, not wrapped)}. Nobody walks or runs in the PT17-5 ending (a
## figure that did would take FigureAnimator.rate_for); every role plays its
## clip from the scene's start. `_height` is kept for the callers.
static func clip_at(role: StringName, t: float, _height: float = 180.0) -> Dictionary:
	return {"clip": clip_for(role), "at": t}

## PT17-5: where winner `slot` stands for the family photo (set frame).
static func photo_pose(slot: int) -> Transform3D:
	return _stand(PHOTO_SPOTS[clampi(slot, 0, PHOTO_SPOTS.size() - 1)], PHOTO_FACE, 0.0)

## PT13-5: where a role's figure is `t` seconds into its scene (set frame: the
## feet, facing +Z of the basis), for a figure `height` tall. Pure: every
## machine draws the same thing, and a skip just stops the clock. A sitting
## role: its standing spot (`dress_role` raises it onto the seat).
static func pose_at(role: StringName, _t: float, height: float) -> Transform3D:
	match role:
		&"money_angel":
			return angel_lying(height)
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

## PT15-16 REDO: where the dad lies on his bed (set frame), whatever the time:
## on his back (his front, the body's +Z, up), his head (the body's +Y) toward
## his facing, his soles ANGEL_FEET behind the pile's middle, his back
## ANGEL_REST over its top.
static func angel_lying(height: float) -> Transform3D:
	var s: float = height / 180.0
	var head: Vector3 = Vector3(LUXURY_FACES[0].x, 0.0, LUXURY_FACES[0].y).normalized()
	var lying: Basis = Basis(head.cross(Vector3.UP), head, Vector3.UP)
	return Transform3D(lying, bed_top() - head * ANGEL_FEET * s + Vector3.UP * (ANGEL_REST + ANGEL_BACK_DEPTH * s))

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
## arm out to her right; any other: its square.
static func role_body(role: StringName, t: float, height: float) -> Array[Dictionary]:
	var pose: Transform3D = pose_at(role, t, height)
	var s: float = height / 180.0
	var yaw: Basis = Basis(Vector3.UP, atan2(pose.basis.z.x, pose.basis.z.z))
	var square: AABB = AABB(Vector3(-FIGURE_RADIUS, 0.0, -FIGURE_RADIUS), Vector3(FIGURE_RADIUS * 2.0, height, FIGURE_RADIUS * 2.0))
	var out: Array[Dictionary] = []
	match role:
		&"money_angel":
			yaw = Basis(Vector3.UP, _heading(LUXURY_FACES[0]))
			for box: AABB in ANGEL_LYING_BODY:
				out.append(body_box(String(role), pose, yaw, AABB(box.position * s, box.size * s)))
			return out
	out.append(body_box(String(role), Transform3D(yaw, pose.origin), yaw, square))
	return out

## Box `box` of a figure posed at `pose` (it may be tilted) as a footprint
## square to its heading `yaw`, bottom / top from its corners.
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

## Where the bin fire's flames are (set frame): the noodle's target.
static func fire_point() -> Vector3:
	for prop: Dictionary in props(Kind.SQUALOR):
		if prop["name"] == "bin":
			var at: Vector3 = (prop["at"] as Transform3D).origin
			return at + Vector3.UP * ((prop["size"] as Vector3).y + 16.0)
	return Vector3(168.0, 88.0, 40.0)

## Builds what a member's role needs around it and returns where its figure
## goes (world): a closed cardboard box to sit on (the losers' dad) or PT19-6 a
## throne of cash bundles (the winners' daughter), fitted to the body and raised
## onto it (`sits`). `stand`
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
	if role == &"throne":
		_throne(Transform3D(local.basis.orthonormalized(), local.origin), seat_for(sit, height))
	elif sits(role):
		_box_prop(at, size, 0.0)
	placed = Transform3D(stand.basis, stand.origin + Vector3.UP * float(prop["lift"]))
	_finish()
	return placed

## PT19-6: the bundles of the cash throne for a body whose seat (`seat_for`, in
## its standing spot's space: x the seat's top, z its front edge) is `seat`, in
## that space (+z its facing, +x its left): each bundle's bottom middle and turn,
## with a y scale on a top layer thinner than a whole bundle (`bundle` is one
## bundle's size, its long side along x). The seat block, the back with its
## stepped crest, and an arm either side (THRONE_*); PILE_GAP / LAYER_GAP apart.
static func throne_bundles(seat: Vector3, bundle: Vector3 = BUNDLE_SIZE) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var along: Basis = Basis(Vector3.UP, PI * 0.5)
	var front: float = seat.z - THRONE_SEAT_FRONT
	var middle_z: float = front - bundle.x * 0.5
	var pitch: float = bundle.z + PILE_GAP
	var seat_half: float = (pitch * THRONE_SEAT_ACROSS - PILE_GAP) * 0.5
	# The seat block: turned bundles (long side front to back), side by side.
	for i: int in THRONE_SEAT_ACROSS:
		var x: float = (i - (THRONE_SEAT_ACROSS - 1) * 0.5) * pitch
		for layer: Vector2 in stack_layers(seat.x, bundle.y):
			out.append(Transform3D(along.scaled_local(Vector3(1.0, layer.y, 1.0)), Vector3(x, layer.x, middle_z)))
	# The arms: one turned bundle wide either side, THRONE_ARM_OVER over the seat.
	for side: float in [-1.0, 1.0]:
		var x: float = side * (seat_half + PILE_GAP + bundle.z * 0.5)
		for layer: Vector2 in stack_layers(seat.x + THRONE_ARM_OVER, bundle.y):
			out.append(Transform3D(along.scaled_local(Vector3(1.0, layer.y, 1.0)), Vector3(x, layer.x, middle_z)))
	# The back: THRONE_SEAT_ACROSS bundles side by side (long side across), behind
	# the seat and the arms, THRONE_BACK_LAYERS high, then two and one on top.
	var back_z: float = front - bundle.x - PILE_GAP - bundle.z * 0.5
	var step: float = bundle.y + LAYER_GAP
	var rows: Array[int] = []
	for layer: int in THRONE_BACK_LAYERS:
		rows.append(THRONE_SEAT_ACROSS)
	rows.append_array([2, 1])
	# Turned half round, so the bundles' print reads upright from the front.
	var facing: Basis = Basis(Vector3.UP, PI)
	for layer: int in rows.size():
		for i: int in rows[layer]:
			var x: float = (i - (rows[layer] - 1) * 0.5) * (bundle.x + PILE_GAP)
			out.append(Transform3D(facing, Vector3(x, layer * step, back_z)))
	return out

## PT19-6: a column of bundle layers `thick` thick whose top is at `top`: per
## layer (bottom, y scale), whole layers LAYER_GAP apart, the last one thinned
## to end at `top` (never thinner than 3 cm: a whole layer fewer instead).
static func stack_layers(top: float, thick: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var pitch: float = thick + LAYER_GAP
	var whole: int = maxi(int(floor((top - 3.0 + LAYER_GAP) / pitch)), 0)
	for k: int in whole:
		out.append(Vector2(k * pitch, 1.0))
	var bottom: float = whole * pitch
	if top - bottom > 0.5:
		out.append(Vector2(bottom, (top - bottom) / thick))
	return out

## PT19-6: the throne's footprint in the standing spot's space: [back z, front
## z, half width, height] for `seat` (`throne_bundles`).
static func throne_extent(seat: Vector3, bundle: Vector3 = BUNDLE_SIZE) -> Array[float]:
	var front: float = seat.z - THRONE_SEAT_FRONT
	var back: float = front - bundle.x - PILE_GAP - bundle.z
	var half: float = ((bundle.z + PILE_GAP) * THRONE_SEAT_ACROSS - PILE_GAP) * 0.5 + PILE_GAP + bundle.z
	half = maxf(half, ((bundle.x + PILE_GAP) * THRONE_SEAT_ACROSS - PILE_GAP) * 0.5)
	var tall: float = (THRONE_BACK_LAYERS + 2) * (bundle.y + LAYER_GAP) - LAYER_GAP
	return [back, front, half, tall]

## PT12-2: the prop a role's figure uses (sits on, stands in), in its standing
## spot's space: {file, ahead (its base centre this far along the body's facing),
## size (cm), lift (how far the figure is raised onto it)}; empty for a role
## with none. `height` / `sit` as in `dress_role`. One rule for the builder and
## the clipping test.
static func role_prop(role: StringName, height: float, sit: Dictionary = {}) -> Dictionary:
	if not sits(role):
		return {}
	var seat: Vector3 = seat_for(sit, height)
	var lift: float = float(sit.get("lift", height * SIT_DEFAULT_LIFT))
	if role == &"throne":
		var extent: Array[float] = throne_extent(seat)
		return {"file": "throne", "ahead": (extent[0] + extent[1]) * 0.5,
			"size": Vector3(extent[2] * 2.0, extent[3], extent[1] - extent[0]), "lift": lift}
	var depth: float = seat.z - seat.y
	return {"file": "cardboard_box", "ahead": seat.y + depth * 0.5,
		"size": Vector3(SEAT_BOX_WIDTH, seat.x, depth), "lift": lift}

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
## size), the pool with its coping (LUXURY) and the SOLD post (SQUALOR; PT15-15:
## at every size again, `slots` is kept for the callers). The roles' own seats
## are not in it (`role_prop`).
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
	else:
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

## Moves the flying bundles to `scene` seconds into this
## set's scene (EndSequence.scene_time; the fire and smoke move by themselves).
## Only called while this set is on screen.
func advance(scene: float) -> void:
	var local: float = scene
	if _flyers != null:
		for i: int in _flyer_plan.size():
			var now: Dictionary = flyer_at(_flyer_plan[i], local)
			var at: Transform3D = Transform3D(Basis(), Vector3(0.0, -10000.0, 0.0))
			if now["shown"]:
				at = now["at"]
			_flyers.multimesh.set_instance_transform(i, at)

## PT17-5 / PT18-4: everything that flies in a set's scene: the single notes
## the winners' son flicks off his bundle (LUXURY, only when slot 3 plays,
## `roles_for`), each {legs: [[t0, t1, from, to, 0]] (scene seconds; set-frame
## points where the note's middle is: it leaves his flicking hand at t0 and lies
## flat at `to` from t1), grab (where it was picked off the bundle, RAIN_GRAB
## before t0), flutter (true), fall (its fall time), side (the sway's
## direction), sway / sway_hz, spin (radians a second about UP), sink (false),
## gone (false: it lies on the lawn), skim (false), axis / turn (its rock axis,
## its turn lying flat), who ("rain")}.
## PT19-6: its randomness from `seed` (the match's) and its number
## (`note_rand`); `hand` / `grab` are the flick's and the pick's points (set
## frame) when EndFlow measured them on the son's skeleton, else RAIN_HAND /
## RAIN_GRAB_HAND. Notes landing on earlier ones lie on top of them (the pile).
static func flyers(set_kind: Kind, slots: int = 4, seed_value: int = 0, hand: Vector3 = Vector3.INF,
		grab: Vector3 = Vector3.INF) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if set_kind != Kind.LUXURY or not roles_for(slots).has(3):
		return out
	var height: float = role_height(3)
	var pose: Transform3D = pose_at(&"make_rain", 0.0, height)
	var ahead: Vector3 = Vector3(pose.basis.z.x, 0.0, pose.basis.z.z).normalized()
	# His right (a figure's right is -X of its basis; it faces +Z).
	var right: Vector3 = ahead.cross(Vector3.UP)
	var from: Vector3 = hand if hand != Vector3.INF else rain_hand(pose, height)
	var pick: Vector3 = grab if grab != Vector3.INF else rain_hand(pose, height, RAIN_GRAB_HAND)
	var feet: Vector3 = Vector3(pose.origin.x, 0.0, pose.origin.z)
	var centre: Vector3 = feet + right * RAIN_PILE_SIDE + ahead * RAIN_PILE_AHEAD
	var k: int = 0
	while RAIN_FIRST + k * RAIN_EVERY <= WIN_SCENE - 0.3:
		var r: Callable = func(salt: int) -> float:
			return note_rand(seed_value, k, salt)
		var t0: float = RAIN_FIRST + k * RAIN_EVERY
		var fall: float = lerpf(RAIN_FALL_MIN, RAIN_FALL_MAX, r.call(0))
		var angle: float = TAU * r.call(1)
		var to: Vector3 = centre + (right * cos(angle) + ahead * sin(angle)) * RAIN_PILE_RADIUS * sqrt(r.call(2))
		var off: Vector3 = to - feet
		if off.length() < RAIN_FEET_CLEAR:
			to = feet + (off.normalized() if off.length() > 0.01 else right) * RAIN_FEET_CLEAR
		to.y = RAIN_NOTE_LIFT
		var axis: Vector3 = Vector3(r.call(3) - 0.5, r.call(4) - 0.5, r.call(5) - 0.5)
		var spin: float = lerpf(2.5, 6.0, r.call(6)) * (1.0 if r.call(7) < 0.5 else -1.0)
		out.append({"who": "rain", "legs": [[t0, t0 + RAIN_POP_TIME + fall, from, to, 0.0]], "grab": pick,
			"sink": false, "skim": false, "gone": false, "flutter": true, "fall": fall,
			"axis": axis.normalized() if axis.length() > 0.05 else Vector3.RIGHT, "turn": TAU * r.call(8),
			"side": right.rotated(Vector3.UP, lerpf(-0.8, 0.8, r.call(9))), "sway": lerpf(5.0, 12.0, r.call(10)),
			"sway_hz": lerpf(1.0, 1.7, r.call(11)), "spin": spin})
		k += 1
	# The pile: in the order they land, each note lies RAIN_NOTE_STEP over the
	# highest earlier one it overlaps.
	var order: Array[int] = []
	for i: int in out.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		var ta: float = float((out[a]["legs"] as Array)[0][1])
		var tb: float = float((out[b]["legs"] as Array)[0][1])
		return ta < tb or (ta == tb and a < b))
	var levels: Dictionary[int, int] = {}
	for i: int in order:
		var leg: Array = (out[i]["legs"] as Array)[0]
		var at: Vector3 = leg[3]
		var level: int = 0
		for j: int in levels:
			var other: Vector3 = ((out[j]["legs"] as Array)[0] as Array)[3]
			if Vector2(at.x, at.z).distance_to(Vector2(other.x, other.z)) < RAIN_NOTE_OVERLAP:
				level = maxi(level, levels[j] + 1)
		levels[i] = level
		leg[3] = Vector3(at.x, RAIN_NOTE_LIFT + RAIN_NOTE_STEP * level, at.z)
	return out

## PT19-6: a number in [0, 1) from the match seed, a note's number and a salt
## (which of its random choices), the same on every machine (an integer hash,
## never `randf`).
static func note_rand(seed_value: int, index: int, salt: int) -> float:
	var x: int = (seed_value ^ ((index + 1) * 0x9E3779B) ^ ((salt + 1) * 0x7FEB352D)) & 0xFFFFFFFF
	for i: int in 2:
		x = (((x >> 16) ^ x) * 0x45D9F3B) & 0xFFFFFFFF
	x = ((x >> 16) ^ x) & 0xFFFFFFFF
	return float(x) / 4294967296.0

## PT18-4: where a thrown note leaves the son's right hand (set frame), for him
## posed at `pose`, `height` tall (`shares`, RAIN_HAND by default: right / up /
## forward; right is -X of a figure's basis, it faces +Z).
static func rain_hand(pose: Transform3D, height: float, shares: Vector3 = RAIN_HAND) -> Vector3:
	return pose.origin - pose.basis.x * shares.x * height + Vector3.UP * shares.y * height \
		+ pose.basis.z * shares.z * height

## PT19-6: the notes' flick and pick points measured on the son's skeleton (set
## frame), so each note leaves his real fingers: the plan is drawn again.
func set_rain_hands(hand: Vector3, grab: Vector3) -> void:
	if _flyers == null:
		return
	_flyer_plan = flyers(kind, _slots, _seed, hand, grab)

## PT18-4 / PT19-6: a fluttering note `s` seconds after it left `from` for `to`:
## a small pop up RAIN_POP while it drifts out, then down at a steady rate over
## its own fall time, swaying along `side`, spinning about UP and rocking about
## `axis`, all dying away as it settles; flat on landing and after.
static func _flutter(plan: Dictionary, from: Vector3, to: Vector3, s: float) -> Transform3D:
	var fall: float = float(plan.get("fall", RAIN_FALL_MAX))
	var total: float = RAIN_POP_TIME + fall
	var u: float = clampf(s / total, 0.0, 1.0)
	var drift: Vector3 = from.lerp(to, 1.0 - (1.0 - u) * (1.0 - u))
	var y: float
	if s < RAIN_POP_TIME:
		var r: float = s / RAIN_POP_TIME
		y = from.y + RAIN_POP * (1.0 - (1.0 - r) * (1.0 - r))
	else:
		y = lerpf(from.y + RAIN_POP, to.y, clampf((s - RAIN_POP_TIME) / fall, 0.0, 1.0))
	# The sway, spin and rock die away over the last 15 % of the flight; the
	# spin's angle is the rate's integral, so it stops without a jump.
	var calm: float = total * 0.85
	var settle: float = 1.0 - smoothstep(calm, total, s)
	var turned: float = minf(s, calm)
	if s > calm:
		var x: float = minf(s, total) - calm
		turned += x - x * x / (2.0 * (total - calm))
	var sway: Vector3 = (plan["side"] as Vector3) * float(plan.get("sway", 10.0)) \
		* sin(s * TAU * float(plan.get("sway_hz", 1.4))) * settle
	var spin: Basis = Basis(Vector3.UP, float(plan["turn"]) + turned * float(plan.get("spin", 4.0)))
	var rock: Basis = Basis(plan["axis"], 0.9 * sin(s * TAU * float(plan.get("sway_hz", 1.4))) * settle)
	return Transform3D(rock * spin, Vector3(drift.x, y, drift.z) + sway)


## Where flyer `plan` is `t` into the scene: {shown, at (Transform3D: the
## bundle's bottom middle, set frame)}. Not shown before it is thrown, nor once
## it has sunk or (`gone`) landed.
static func flyer_at(plan: Dictionary, t: float) -> Dictionary:
	var legs: Array = plan["legs"]
	var first: Array = legs[0]
	var start: float = float(first[0])
	if t < start and plan.has("grab") and t >= start - RAIN_GRAB:
		# PT19-6: picked off the bundle's top, riding his fingers out to the flick
		# (eased as the clip eases between its poses).
		var w: float = clampf((t - (start - RAIN_GRAB)) / RAIN_GRAB, 0.0, 1.0)
		return {"shown": true, "at": Transform3D(Basis(Vector3.UP, float(plan["turn"])),
			(plan["grab"] as Vector3).lerp(first[2], w * w * (3.0 - 2.0 * w)))}
	if t < start:
		return {"shown": false}
	if plan.get("flutter", false):
		return {"shown": true, "at": _flutter(plan, first[2], first[3], t - start)}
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
	if plan.get("gone", false):
		return {"shown": false}
	var last: Array = legs[legs.size() - 1]
	var since: float = t - float(last[1])
	var rest: Vector3 = last[3]
	if plan["sink"]:
		if since > SINK_TIME:
			return {"shown": false}
		return {"shown": true, "at": Transform3D(flat, rest + Vector3.DOWN * SINK_DEPTH * since / SINK_TIME)}
	return {"shown": true, "at": Transform3D(flat, rest)}

## Where a bundle landing at `at` (LUXURY frame, x/z) ends: 3 past the fence (in
## the losers' yard), 2 in the water (a bundle's half length inside it), 1 on
## open lawn (`rain_lands_clear` with `keep_clear`), 0 on something.
static func landing(at: Vector2, keep_clear: Array[Dictionary]) -> int:
	if at.x > FENCE_X:
		return 3
	var half: Vector2 = POOL_SIZE * 0.5 - Vector2.ONE * BUNDLE_SIZE.x * 0.5
	if absf(at.x - POOL_AT.x) < half.x and absf(at.y - POOL_AT.z) < half.y:
		return 2
	return 1 if rain_lands_clear(at, keep_clear) else 0

## The places a landing bundle keeps away from (LUXURY frame): the dad's old
## lane (start, middle, takeoff), every winner's spot and every photo spot.
static func keep_clear_points() -> Array[Vector2]:
	var start: Vector2 = LUXURY_SPOTS[0]
	var out: Array[Vector2] = [start, Vector2((start.x + ANGEL_TAKEOFF_X) * 0.5, start.y), Vector2(ANGEL_TAKEOFF_X, start.y),
		LUXURY_SPOTS[1], LUXURY_SPOTS[2], LUXURY_SPOTS[3]]
	out.append_array(PHOTO_SPOTS)
	return out

## Sunglasses for a head (PT6-11, every winner): two dark lenses, a bridge and
## two arms, sized from `head` (the head's width). Origin between the lenses,
## lenses facing +Z, arms back along -Z.
## PT18-4 (REVIEW): `big` is the winners' dad's pair: lenses BLING_LENS times
## as large and taller, with a gold bar along their tops.
static func sunglasses(head: float, big: bool = false) -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "Sunglasses"
	var grow: float = BLING_LENS if big else 1.0
	var lens: Vector3 = Vector3(head * 0.36 * grow, head * 0.2 * grow * (1.15 if big else 1.0), head * 0.05)
	var apart: float = head * 0.22 * grow
	for side: float in [-1.0, 1.0]:
		made._box(&"shades", lens, Transform3D(Basis(), Vector3(side * apart, 0.0, 0.0)))
		made._box(&"shades", Vector3(head * 0.035, head * 0.05, head * 0.62),
			Transform3D(Basis(), Vector3(side * maxf(head * 0.42, apart + lens.x * 0.5), head * 0.04, -head * 0.3)))
	made._box(&"shades", Vector3(head * 0.12, head * 0.04, head * 0.04),
		Transform3D(Basis(), Vector3(0.0, head * 0.05, 0.0)))
	if big:
		made._box(&"gold", Vector3(apart * 2.0 + lens.x, head * 0.07, head * 0.07),
			Transform3D(Basis(), Vector3(0.0, lens.y * 0.5, head * 0.01)))
	made._finish()
	return made

## PT18-4 (REVIEW): the winners' dad's two gold chains, for a figure `height`
## tall: each a U of small gold links from the base of his neck down over his
## chest and up again, the long one with a round gold medallion. The origin is
## the front of his chest at the long chain's lowest point, facing +Z; the
## chains' ends are BLING_CHAINS' depth up and bend back with the chest.
static func gold_chains(height: float) -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "GoldChains"
	var s: float = height / 180.0
	for row: Vector3 in BLING_CHAINS:
		var wide: float = row.x * s
		var deep: float = row.y * s
		var lift: float = row.z * s
		var points: Array[Vector3] = []
		var steps: int = 26
		for i: int in steps + 1:
			var a: float = lerpf(-PI * 0.5, PI * 0.5, float(i) / steps)
			points.append(Vector3(wide * sin(a), lift + deep * (1.0 - cos(a)), -BLING_CHEST_BACK * s * sin(a) * sin(a)))
		for i: int in steps:
			var from: Vector3 = points[i]
			var to: Vector3 = points[i + 1]
			var link: Basis = Basis.looking_at(to - from, Vector3.BACK)
			made._box(&"gold", Vector3(BLING_LINK, BLING_LINK, from.distance_to(to) * 1.05) * maxf(s, 0.8),
				Transform3D(link, (from + to) * 0.5))
	# The medallion on the long chain's lowest link.
	made._cylinder(&"gold", 2.4 * s, 2.4 * s, 0.6, Transform3D(Basis(Vector3.RIGHT, PI * 0.5),
		Vector3(0.0, -2.2 * s, 0.4)))
	made._finish()
	return made

## PT18-4 (REVIEW): the winners' dad's gold watch, a band round his wrist:
## `radius` round (cm), its axis along +Y (the forearm), a square gold face on
## the band's +Z side.
static func gold_watch(radius: float) -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "GoldWatch"
	var links: int = 12
	for i: int in links:
		var a: float = TAU * i / links
		var turn: Basis = Basis(Vector3.UP, a)
		made._box(&"gold", Vector3(radius * TAU / links * 1.08, 1.8, 0.7),
			Transform3D(turn, turn * Vector3(0.0, 0.0, radius)))
	made._box(&"gold", Vector3(3.0, 3.0, 1.0), Transform3D(Basis(), Vector3(0.0, 0.0, radius + 0.6)))
	made._box(&"dark", Vector3(2.2, 2.2, 0.2), Transform3D(Basis(), Vector3(0.0, 0.0, radius + 1.15)))
	made._finish()
	return made

## PT17-5: black marker lettering (a Label3D facing +Z), `pixel` cm a pixel at
## font size 64.
static func _ink(text: String, pixel: float, font: Font) -> Label3D:
	var words: Label3D = Label3D.new()
	words.text = text
	words.font_size = 64
	words.pixel_size = pixel
	words.outline_size = 0
	words.modulate = Color(0.08, 0.08, 0.09)
	words.double_sided = false
	words.shaded = true
	if font != null:
		words.font = font
	return words

## PT17-5: a price tag: a cream card `width` cm wide (half as tall) with a punched
## hole and a short string up from it, `text` in black on it; the card's middle
## at the origin, facing +Z, the string's top at its top edge + 4.
static func price_tag(text: String, width: float, font: Font = null) -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "PriceTag"
	var tall: float = width * 0.5
	made._box(&"card", Vector3(width, tall, 0.25), Transform3D.IDENTITY)
	made._cylinder(&"dark", 0.55, 0.55, 0.3, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-width * 0.38, tall * 0.25, 0.05)))
	made._box(&"tape", Vector3(0.25, 5.0, 0.25), Transform3D(Basis(Vector3.BACK, 0.3), Vector3(-width * 0.38 + 0.7, tall * 0.25 + 2.5, 0.0)))
	made._finish()
	# Lettering about 0.6 of the card's height, narrower for a long text.
	var pixel: float = minf(tall * 0.6 / 64.0, width * 0.8 / (maxf(text.length(), 1.0) * 35.0))
	var words: Label3D = _ink(text, pixel, font)
	words.position = Vector3(width * 0.06, -tall * 0.04, 0.16)
	made.add_child(words)
	return made

## PT18-3: the crying dad's sign hung round his neck: a cream card `width` cm
## wide (half as tall) with `text` on it, NECK_TAG_DROP under the origin (the
## string's knot, at the front of his neck), two dark strands in a V from the
## card's top corners up to the knot. Faces +Z; it hangs plumb (EndFlow keeps
## it upright as his neck bends), so it stays off his chest and thighs.
static func neck_tag(text: String, width: float, font: Font = null) -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "NeckTag"
	var tall: float = width * 0.5
	var middle: Vector3 = Vector3(0.0, -NECK_TAG_DROP - tall * 0.5, 0.0)
	made._box(&"card", Vector3(width, tall, 0.25), Transform3D(Basis(), middle))
	for side: float in [-1.0, 1.0]:
		var hole: Vector3 = middle + Vector3(side * width * 0.36, tall * 0.32, 0.0)
		made._cylinder(&"dark", 0.6, 0.6, 0.3, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hole + Vector3(0.0, 0.0, 0.05)))
		made._tube(&"dark", NECK_TAG_STRING, NECK_TAG_STRING, hole + Vector3(0.0, 0.0, 0.2), Vector3(0.0, 0.0, -0.6))
	made._finish()
	var pixel: float = minf(tall * 0.6 / 64.0, width * 0.8 / (maxf(text.length(), 1.0) * 35.0))
	var words: Label3D = _ink(text, pixel, font)
	words.position = middle + Vector3(0.0, -tall * 0.08, 0.16)
	made.add_child(words)
	return made

## PT18-3: one tear drop (TEAR_RADIUS), its round bottom's middle at the origin,
## its point up.
static func tear() -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "Tear"
	made._sphere(&"tear", TEAR_RADIUS, Transform3D.IDENTITY)
	made._cylinder(&"tear", 0.0, TEAR_RADIUS * 0.92, TEAR_RADIUS * 1.9,
		Transform3D(Basis(), Vector3(0.0, TEAR_RADIUS * 0.95, 0.0)))
	made._finish()
	for child: Node in made.get_children():
		if child is GeometryInstance3D:
			(child as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made

## PT18-3: where tear `index` (0 .. TEAR_COUNT-1) is `t` seconds into the scene,
## leaving `from` (world), TEAR_SPREAD either way along `across`: {shown, at}.
## Drop `index` leaves at index * TEAR_EVERY and again every TEAR_COUNT *
## TEAR_EVERY, falls TEAR_FALL, then is gone. Pure.
static func tear_at(from: Vector3, t: float, index: int, across: Vector3 = Vector3.RIGHT) -> Dictionary:
	var cycle: float = TEAR_COUNT * TEAR_EVERY
	var since: float = fposmod(t - index * TEAR_EVERY, cycle)
	if t < index * TEAR_EVERY or since > TEAR_FALL:
		return {"shown": false}
	var side: float = TEAR_SPREAD * (1.0 if index % 2 == 0 else -1.0)
	return {"shown": true, "at": from + across * side + Vector3.DOWN * 0.5 * TEAR_GRAVITY * since * since}

## PT17-5: a piggy bank `length` cm long, standing on its feet (origin under its
## belly), snout toward +Z, the coin slot on its back (`piggy_slot`). PT19-5: the
## Sketchfab model (PIGGY_MODEL, its own pink and black eyes), scaled whole to
## `length`; the model has no slot, so a dark slit is added on its back.
static func piggy_bank(length: float = PIGGY_LENGTH) -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "PiggyBank"
	var natural: Vector3 = kenney_size(PIGGY_MODEL)
	if natural.z > 0.0:
		var size: Vector3 = natural * (length / natural.z)
		made._kenney(PIGGY_MODEL, size, Transform3D.IDENTITY)
		made._box(&"dark", Vector3(size.x * 0.09, 0.6, size.z * 0.24),
			Transform3D(Basis(), piggy_slot(length) + Vector3.DOWN * 0.2))
	made._finish()
	return made

## PT18-3: the piggy bank's length for palms `grip` cm either side of its
## middle (held by its flanks, upside down), so its flanks meet the palms
## (PT19-5: the model is natural.x / 2 / natural.z = 0.37 of its length wide
## either side); never longer than PIGGY_LENGTH nor shorter than PIGGY_SMALLEST.
static func piggy_fit_length(grip: float) -> float:
	var natural: Vector3 = kenney_size(PIGGY_MODEL)
	var share: float = natural.x * 0.5 / natural.z if natural.z > 0.0 else 0.37
	return clampf(grip / share, PIGGY_SMALLEST, PIGGY_LENGTH)

## The piggy bank's coin slot (its own space, `piggy_bank`): PT19-5 the top of
## its back (the model's highest vertex on the midline behind its ears, z -4..1
## of 21.5: the highest of all is an ear tip, scaled to `length`).
static func piggy_slot(length: float = PIGGY_LENGTH) -> Vector3:
	if _piggy_top == Vector3.INF:
		_piggy_top = Vector3.ZERO
		var mesh: Mesh = _kenney_mesh(PIGGY_MODEL)
		if mesh != null:
			for surface: int in mesh.get_surface_count():
				for p: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
					if absf(p.x) < 1.2 and p.z > -4.0 and p.z < 1.0 and p.y > _piggy_top.y:
						_piggy_top = Vector3(0.0, p.y, p.z)
	var natural: Vector3 = kenney_size(PIGGY_MODEL)
	return _piggy_top * (length / natural.z) if natural.z > 0.0 else Vector3(0.0, length * 0.8, 0.0)

static var _piggy_top: Vector3 = Vector3.INF

## PT19-5: one gold coin (COIN_MODEL, its own texture made shiny metal: COIN_METAL,
## COIN_ROUGH), COIN_SIZE across and COIN_THICK thick, lying flat (faces up and
## down), its middle at the origin. It was a flat yellow disc on its edge.
static func coin() -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "Coin"
	var size: Vector3 = Vector3(COIN_SIZE, COIN_THICK, COIN_SIZE)
	if made._kenney(COIN_MODEL, size, Transform3D(Basis(), Vector3.DOWN * COIN_THICK * 0.5)):
		for key: StringName in made._materials.keys():
			var own: StandardMaterial3D = made._materials[key] as StandardMaterial3D
			if String(key).begins_with("tex_") and own != null:
				var shiny: StandardMaterial3D = own.duplicate() as StandardMaterial3D
				shiny.metallic = COIN_METAL
				shiny.roughness = COIN_ROUGH
				made._materials[key] = shiny
	else:
		made._cylinder(&"coin", COIN_SIZE * 0.5, COIN_SIZE * 0.5, COIN_THICK, Transform3D.IDENTITY)
	made._finish()
	return made

## PT19-5: how each coin drifts as it falls (cm: x along `across`, y along
## `toward`, the camera's side), its tumble (half turns) and its yaw (degrees).
const COIN_DRIFT: Array[Vector2] = [Vector2(-14.0, 10.0), Vector2(16.0, 6.0), Vector2(-4.0, 18.0),
	Vector2(9.0, 15.0), Vector2(-20.0, 4.0)]
const COIN_TUMBLE: Array[int] = [5, 6, 4, 7, 5]
const COIN_YAW: Array[float] = [10.0, 75.0, 140.0, 205.0, 300.0]

## PT19-5: when a coin dropped from `drop` cm over its rest height (its middle
## lying flat on the ground) touches down: [first landing, second, at rest],
## seconds after it leaves the slot. Each bounce keeps COIN_BOUNCE of its speed.
static func coin_bounces(drop: float) -> PackedFloat32Array:
	var first: float = sqrt(2.0 * maxf(drop, 0.0) / COIN_GRAVITY)
	var speed: float = COIN_GRAVITY * first * COIN_BOUNCE
	var second: float = first + 2.0 * speed / COIN_GRAVITY
	var rest: float = second + 2.0 * speed * COIN_BOUNCE / COIN_GRAVITY
	return PackedFloat32Array([first, second, rest])

## PT19-5: coin `index` `since` seconds after it leaves the slot at `from`
## (world, y up), over the ground at height `ground`: its transform. It falls
## under COIN_GRAVITY, drifting a little across (`across`) and toward the camera
## (`toward`, both world, level), tumbling end over end and turning; it bounces
## twice (`coin_bounces`), its tilted edge never below the ground, and lies flat
## and still from the last landing on (the tumble is whole half turns, eased to
## a stop). A pure function of the scene's time, so a replay matches.
static func coin_pose(from: Vector3, since: float, ground: float, index: int, across: Vector3,
		toward: Vector3) -> Transform3D:
	var rest_y: float = ground + COIN_THICK * 0.5
	var times: PackedFloat32Array = coin_bounces(from.y - rest_y)
	var u: float = clampf(since, 0.0, times[2])
	var y: float = from.y - 0.5 * COIN_GRAVITY * u * u
	if u >= times[0]:
		var speed: float = COIN_GRAVITY * times[0] * COIN_BOUNCE
		var start: float = times[0]
		if u >= times[1]:
			speed *= COIN_BOUNCE
			start = times[1]
		var tau: float = u - start
		y = rest_y + speed * tau - 0.5 * COIN_GRAVITY * tau * tau
	var k: int = index % COIN_DRIFT.size()
	var share: float = u / maxf(times[2], 0.001)
	var eased: float = 1.0 - (1.0 - share) * (1.0 - share)
	var drift: Vector2 = COIN_DRIFT[k] * eased
	var yaw: float = deg_to_rad(COIN_YAW[k]) + 3.0 * u
	var flip_axis: Vector3 = across.rotated(Vector3.UP, yaw * 0.5).normalized()
	var turn: Basis = Basis(flip_axis, PI * COIN_TUMBLE[k] * eased) * Basis(Vector3.UP, yaw)
	# The tilted disc's lowest point stays on the ground.
	var level: float = absf((turn * Vector3.UP).normalized().y)
	var low: float = COIN_SIZE * 0.5 * sqrt(maxf(1.0 - level * level, 0.0)) + COIN_THICK * 0.5 * level
	y = maxf(y, ground + low)
	return Transform3D(turn, Vector3(from.x, y, from.z) + across * drift.x + toward * drift.y)

## PT17-5: a fan of NOTE_FAN banknotes pinned at the bottom (the origin, where a
## hand holds it), spread NOTE_SPREAD degrees in the XY plane, faces toward +Z;
## each a thin card with the note's face (`material`: the theme's cash note,
## whose texture's face is its top 0.8). Null material: plain pale green.
## PT18-4: both sides are built as their own faces (each wound and lit its own
## way), so the card wears the SAME material object as every bundle; it was a
## copy with culling off, whose back faces took the front's normal and shaded
## a different green from the cash on the ground.
static func note_fan(material: Material = null) -> Node3D:
	var made: Node3D = Node3D.new()
	made.name = "NoteFan"
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w: float = NOTE_SIZE.x
	var h: float = NOTE_SIZE.y
	for i: int in NOTE_FAN:
		var turn: float = deg_to_rad(-NOTE_SPREAD * 0.5 + NOTE_SPREAD * i / maxf(NOTE_FAN - 1, 1))
		# Each note's long side up from the pin, a hair in front of the one before.
		var basis: Basis = Basis(Vector3.BACK, turn)
		var z: float = 0.06 * i
		var corners: Array[Vector3] = [Vector3(-h * 0.5, w * 0.1, z), Vector3(h * 0.5, w * 0.1, z),
			Vector3(h * 0.5, w * 1.05, z), Vector3(-h * 0.5, w * 1.05, z)]
		# The note's face turned on its side: u along its length (up), v across.
		var uvs: Array[Vector2] = [Vector2(0.0, 0.8), Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 0.8)]
		_two_sided_card(tool, basis, corners, uvs)
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = tool.commit()
	if material != null:
		view.material_override = material
	else:
		var plain: StandardMaterial3D = StandardMaterial3D.new()
		plain.albedo_color = Color(0.66, 0.7, 0.58)
		view.material_override = plain
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.add_child(view)
	return made

## PT18-4: a flat card (four `corners` in order round it, turned by `basis`) as
## two faces, one per side, each wound to be seen from its own side with its own
## normal, so a culling material shows both sides lit correctly.
static func _two_sided_card(tool: SurfaceTool, basis: Basis, corners: Array[Vector3], uvs: Array[Vector2]) -> void:
	var normal: Vector3 = (basis * (corners[1] - corners[0])).cross(basis * (corners[2] - corners[0])).normalized()
	for side: float in [1.0, -1.0]:
		var tris: Array = [[0, 2, 1], [0, 3, 2]] if side > 0.0 else [[0, 1, 2], [0, 2, 3]]
		for tri: Array in tris:
			for k: int in tri:
				tool.set_normal(normal * side)
				tool.set_uv(uvs[k])
				tool.add_vertex(basis * corners[k])

## An instant-noodle cup (for a hand), base at the origin.
static func noodle_cup() -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "NoodleCup"
	made._cup(Transform3D.IDENTITY)
	made._finish()
	return made

## PT18-4: one thrown note (the son's rain): a NOTE_SIZE card lying flat in the
## XZ plane, its middle at the origin, both sides built (`_two_sided_card`) so
## it wears `material` itself, the very cash material every bundle wears.
static func note_card() -> Mesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w: float = NOTE_SIZE.x * 0.5
	var h: float = NOTE_SIZE.y * 0.5
	var corners: Array[Vector3] = [Vector3(-w, 0.0, h), Vector3(w, 0.0, h), Vector3(w, 0.0, -h), Vector3(-w, 0.0, -h)]
	var uvs: Array[Vector2] = [Vector2(0.0, 0.8), Vector2(1.0, 0.8), Vector2(1.0, 0.0), Vector2(0.0, 0.0)]
	_two_sided_card(tool, Basis(), corners, uvs)
	return tool.commit()

## PT18-4: the bundle the son holds on his left palm while he makes it rain:
## `bundle_mesh` as it is (its surfaces keep the dressed, shared cash
## materials), its bottom middle at the origin, long side along X. Null without
## the model.
static func held_bundle(bundle_mesh: Mesh) -> Node3D:
	if bundle_mesh == null:
		return null
	var made: Node3D = Node3D.new()
	made.name = "HeldBundle"
	var cash: MeshInstance3D = MeshInstance3D.new()
	cash.mesh = bundle_mesh
	var box: AABB = bundle_mesh.get_aabb()
	cash.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z)
	cash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.add_child(cash)
	return made

## PT13-5: the losers' daughter's toasting stick, `length` long along +Z from
## the hand at the origin, one noodle hanging off its tip. PT15-16 REDO: the
## noodle is a pale curl NOODLE_CURL long that reads at L2's distance (it was
## two 1 cm strands nobody saw): NOODLE_TURNS loops of NOODLE_LOOP radius
## spiralling down from the tip along `down` (the world's down in the stick's
## own space, so it hangs whichever way the stick points).
const NOODLE_CURL: float = 9.0
const NOODLE_TURNS: float = 2.5
const NOODLE_LOOP: float = 2.2
const NOODLE_THICK: float = 0.75
## The stick's tip this far over `fire_point` (the flames' drawn tips are about
## 40 over it; the curl hangs NOODLE_CURL under the tip).
const NOODLE_OVER_FIRE: float = 44.0

static func noodle_stick(length: float, down: Vector3 = Vector3.DOWN) -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "NoodleStick"
	var along: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	made._cylinder(&"wood", 0.5, 0.8, length, Transform3D(along, Vector3(0.0, 0.0, length * 0.5)))
	var fall: Vector3 = down.normalized()
	var across: Vector3 = fall.cross(Vector3.BACK)
	if across.length() < 0.1:
		across = fall.cross(Vector3.RIGHT)
	across = across.normalized()
	var other: Vector3 = fall.cross(across).normalized()
	var tip: Vector3 = Vector3(0.0, 0.0, length - 0.5)
	var steps: int = 30
	var last: Vector3 = tip
	for i: int in range(1, steps + 1):
		var u: float = float(i) / steps
		var turn: float = TAU * NOODLE_TURNS * u
		# The loop opens out from the tip, so it hangs from it, not beside it.
		var r: float = NOODLE_LOOP * minf(u * 4.0, 1.0)
		var point: Vector3 = tip + fall * (NOODLE_CURL * u + 0.8) + (across * cos(turn) + other * sin(turn) - across) * r
		var piece: Vector3 = point - last
		made._cylinder(&"noodle", NOODLE_THICK, NOODLE_THICK, piece.length() + NOODLE_THICK,
			Transform3D(Basis(Quaternion(Vector3.UP, piece.normalized())), (point + last) * 0.5))
		last = point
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
	# between the dad's box and the toaster: drawn flames and a smoke plume
	# (PT15-15, FIRE_FLAMES / SMOKE_*), each turning to face the camera.
	var bin_at: Vector3 = Vector3(168.0, 0.0, 40.0)
	var bin_top: float = 72.0
	for prop: Dictionary in props(kind):
		if prop["name"] == "bin":
			bin_at = (prop["at"] as Transform3D).origin
			bin_top = bin_at.y + (prop["size"] as Vector3).y
	for flame: Dictionary in FIRE_FLAMES:
		var tall: Vector2 = flame["size"]
		var off: Vector2 = flame["at"]
		add_child(_billboard("Flame", FIRE_SHADER, tall, float(flame["seed"]),
			Vector3(bin_at.x + off.x, bin_top - FIRE_SINK + tall.y * 0.5, bin_at.z + off.y)))
	add_child(_billboard("Smoke", SMOKE_SHADER, SMOKE_SIZE, 1.3,
		Vector3(bin_at.x, bin_top + SMOKE_LIFT + SMOKE_SIZE.y * 0.5, bin_at.z)))

	# Noodle cups on the pavement, one tipped over in the gutter.
	for at: Vector2 in CUPS:
		_cup(Transform3D(Basis(), Vector3(at.x, 0.0, at.y)))
	if not _without.has(&"gutter_cup"):
		_cup(Transform3D(Basis(Vector3.FORWARD, deg_to_rad(90.0)), Vector3(95.0, -5.0, SQUALOR_KERB + 30.0)))
	# SOLD on a tall post in their front lawn, behind the railings, its board
	# above the railings and the family's heads, facing the street.
	_sign(_sold_foot, _sold_scale)
	# PT17-5: the yard sale: a price tag on the TV and the lamp, and a cardboard
	# "YARD SALE" sign leaning on the table's front (only with the table there).
	var table: bool = false
	for prop: Dictionary in props(kind):
		table = table or prop["name"] == "sale_table"
	if table:
		for tag: Dictionary in SALE_TAGS:
			var made: Node3D = price_tag(Words.say(tag["key"], tag["text"]), 11.0, _font)
			made.position = tag["at"]
			add_child(made)
		var lean: Basis = Basis(Vector3.RIGHT, deg_to_rad(-14.0))
		var board: Vector3 = SALE_SIGN_AT + lean * Vector3(0.0, SALE_SIGN.y * 0.5, 0.0)
		_box(&"cardboard", Vector3(SALE_SIGN.x, SALE_SIGN.y, 1.2), Transform3D(lean, board))
		var words: Label3D = _ink(Words.say(&"end_yard_sale", "YARD SALE"), 0.11, _font)
		words.transform = Transform3D(lean, board + lean * Vector3(0.0, 0.0, 0.7))
		add_child(words)

## PT15-15: a quad `size` big (cm) at `at` drawn by the shader at `path` (the
## fire's or the smoke's: it turns the quad about UP to face the camera itself),
## with noise seed `seed_value`; no shadow. Without the shader: nothing drawn.
func _billboard(what: String, path: String, size: Vector2, seed_value: float, at: Vector3) -> Node3D:
	var view: MeshInstance3D = MeshInstance3D.new()
	view.name = what
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	view.mesh = quad
	var shader: Shader = load(path) as Shader if ResourceLoader.exists(path) else null
	if shader != null:
		var made: ShaderMaterial = ShaderMaterial.new()
		made.shader = shader
		made.set_shader_parameter(&"seed", seed_value)
		view.material_override = made
	else:
		view.visible = false
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# It turns in the shader: keep it from being culled by its flat box.
	view.extra_cull_margin = maxf(size.x, size.y)
	view.position = at
	return view

func _luxury() -> void:
	if not _without.has(&"pool"):
		_pool()
	_place_props()
	for pile: Dictionary in piles(kind):
		if _without.has(StringName(pile["name"])):
			continue
		_pile(pile["at"], int(pile["base"]), int(pile["layers"]), int(pile["wide"]))
	# PT17-5: no cash rain (the storyboard has none; it fell through W-A's lens).
	# PT13-5 / PT18-4: the notes the winners' son throws (`flyers`), one
	# multimesh of note cards in the shared cash material; each is parked out of
	# sight until it is thrown. PT19-6: drawn from the match seed.
	if not _without.has(&"flyers"):
		_flyer_plan = flyers(kind, _slots, _seed)
	if not _flyer_plan.is_empty():
		_flyers = MultiMeshInstance3D.new()
		_flyers.name = "Flyers"
		var flying: MultiMesh = MultiMesh.new()
		flying.transform_format = MultiMesh.TRANSFORM_3D
		flying.mesh = note_card()
		flying.instance_count = _flyer_plan.size()
		_flyers.multimesh = flying
		_flyers.material_override = ArtTheme.current().cash
		_flyers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The parked ones are far below: never cull the lot by its huge AABB.
		_flyers.custom_aabb = AABB(Vector3(-1500.0, -100.0, -1500.0), Vector3(3000.0, 1600.0, 3000.0))
		add_child(_flyers)
	# PT18-4: the photo's cash pyramid (`photo_pyramid`), hidden until the photo
	# (EndFlow shows it with the row).
	var stacked: Array[Vector3] = photo_pyramid(_bundle_size, _slots)
	var pyramid: MultiMesh = MultiMesh.new()
	pyramid.transform_format = MultiMesh.TRANSFORM_3D
	pyramid.mesh = _bundle_mesh if _bundle_mesh != null else _plain_bundle()
	pyramid.instance_count = stacked.size()
	for i: int in stacked.size():
		pyramid.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI), stacked[i])
			* Transform3D(Basis(), Vector3(0.0, -_bundle_aabb_bottom(), 0.0)))
	photo_pyramid_node = MultiMeshInstance3D.new()
	photo_pyramid_node.name = "PhotoPyramid"
	photo_pyramid_node.multimesh = pyramid
	if _bundle_material != null:
		photo_pyramid_node.material_override = _bundle_material
	photo_pyramid_node.visible = false
	add_child(photo_pyramid_node)
	advance(0.0)

## Every prop of this set's table (`props`), merged into its meshes.
func _place_props() -> void:
	for prop: Dictionary in props(kind):
		if not _without.has(StringName(prop["name"])):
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
## pool and its coping, the props, the piles, the roles' seats) and
## RAIN_CLEAR + FIGURE_RADIUS from every family place (`keep_clear_points`).
static func rain_lands_clear(at: Vector2, keep_clear: Array[Dictionary]) -> bool:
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
	# PT19-2: "<dir>/<name>" is an imported model under res://art/props/.
	var path: String = ("res://art/props/" if file.contains("/") else KENNEY_DIR) + file + ".glb"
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
		if file.contains("/"):
			# PT19-2: an imported model keeps its own (textured) materials.
			key = StringName("tex_%s_%d" % [file.get_file(), surface])
			if not _materials.has(key):
				# PT24-3: the library / graded material the model map names, else its own.
				var library: Material = MaterialLibrary.for_model("res://art/props/%s.glb" % file, material)
				_materials[key] = library if library != null else material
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
func _sign(foot: Vector3, scale: float = 1.0) -> void:
	var put: Callable = func(colour: StringName, size: Vector3, at: Vector3) -> void:
		_box(colour, size * scale, Transform3D(Basis(), foot + at * scale))
	var board_size: Vector2 = SOLD_BOARD
	put.call(&"wood", Vector3(9.0, SOLD_POST, 9.0), Vector3(0.0, SOLD_POST * 0.5, 0.0))
	var reach: float = board_size.x + 16.0
	var arm_y: float = SOLD_POST - 10.0
	put.call(&"wood", Vector3(reach, 8.0, 8.0), Vector3(reach * 0.5, arm_y, 0.0))
	var middle_x: float = 12.0 + board_size.x * 0.5
	var board: Vector3 = Vector3(middle_x, SOLD_BOARD_BOTTOM + board_size.y * 0.5, 0.0)
	put.call(&"red", Vector3(board_size.x, board_size.y, 2.5), board)
	put.call(&"white", Vector3(board_size.x - 12.0, board_size.y - 12.0, 2.9), board + Vector3(0.0, 0.0, 0.4))
	var hang: float = arm_y - 4.0 - (SOLD_BOARD_BOTTOM + board_size.y)
	for side: float in [-1.0, 1.0]:
		put.call(&"chrome", Vector3(1.0, hang, 1.0), Vector3(middle_x + side * board_size.x * 0.38,
			SOLD_BOARD_BOTTOM + board_size.y + hang * 0.5, 0.0))
	var words: Label3D = Label3D.new()
	words.text = _sign_text
	words.font_size = 160
	words.pixel_size = 0.3 * scale
	words.outline_size = 0
	words.modulate = COLOURS[&"red"][0]
	if _font != null:
		words.font = _font
	words.position = foot + (board + Vector3(0.0, 0.0, 2.2)) * scale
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

## PT19-6: the daughter's cash throne (`throne_bundles`) for a seat `seat`, her
## standing spot at `stand` (set frame): one multimesh of the gameplay bundle in
## its own dressed cash materials, as the piles are (not hidden for the photo).
func _throne(stand: Transform3D, seat: Vector3) -> void:
	var placed: Array[Transform3D] = throne_bundles(seat, _bundle_size)
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _bundle_mesh if _bundle_mesh != null else _plain_bundle()
	many.instance_count = placed.size()
	var lift: Vector3 = Vector3(0.0, -_bundle_aabb_bottom(), 0.0)
	for i: int in placed.size():
		many.set_instance_transform(i, stand * placed[i] * Transform3D(Basis(), lift))
	var drawn: MultiMeshInstance3D = MultiMeshInstance3D.new()
	drawn.name = "Throne"
	drawn.multimesh = many
	if _bundle_material != null:
		drawn.material_override = _bundle_material
	add_child(drawn)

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
	pile_nodes.append(drawn)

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

func _material(key: StringName) -> Material:
	if not _materials.has(key):
		# PT15-13: the pool's water, tiles and coping are the shared exterior ones.
		var shared: Material = ExteriorBuilder.pool_material(key)
		if shared == null and THEME_DRESSED.has(key):
			shared = ArtTheme.current().by_source_name.get(THEME_DRESSED[key], null)
		if shared != null:
			_materials[key] = shared
			return shared
		var spec: Array = COLOURS[key]
		var made: StandardMaterial3D = StandardMaterial3D.new()
		made.albedo_color = spec[0]
		made.roughness = spec[1]
		made.metallic = spec[2]
		if key == &"tear":
			made.emission_enabled = true
			made.emission = spec[0]
			made.emission_energy_multiplier = 0.45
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

## A tapering tube from `from` (radius `r_from`) to `to` (radius `r_to`).
func _tube(key: StringName, r_from: float, r_to: float, from: Vector3, to: Vector3) -> void:
	var along: Vector3 = to - from
	if along.length() < 0.01:
		return
	var turn: Basis = Basis(Quaternion(Vector3.UP, along.normalized()))
	_cylinder(key, r_to, r_from, along.length(), Transform3D(turn, (from + to) * 0.5))

## A cylinder squashed by a scale in `at` (an oval): the scale goes into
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

## A sphere squashed per axis by the scale in `at` (normals kept unit length).
func _sphere_scaled(key: StringName, radius: float, at: Transform3D) -> void:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 16
	ball.rings = 8
	_append_stretched(key, ball.surface_get_arrays(0), at.basis.get_scale(),
		Transform3D(at.basis.orthonormalized(), at.origin))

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
		if String(key).begins_with("tex_"):
			# PT19-2: the imported models' normal maps (_append_stretched drops
			# the source tangents).
			_tools[key].generate_tangents()
		var mesh: ArrayMesh = _tools[key].commit()
		if mesh.get_surface_count() == 0:
			continue
		var drawn: MeshInstance3D = MeshInstance3D.new()
		drawn.mesh = mesh
		drawn.material_override = _material(key)
		drawn.name = String(key)
		add_child(drawn)
	_tools.clear()
