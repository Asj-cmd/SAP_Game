class_name TuningDef
extends Resource
## Speeds, ranges, timers and AI weights. See ARCHITECTURE.md §4.
##
## Durations are authored in SECONDS because that is what a designer reasons
## in. The simulation converts them to whole ticks against its fixed timestep
## (SimWorld.seconds_to_ticks) and counts ticks thereafter - no wall clock ever
## reaches a rule (§3).
##
## The AI weights are a table, not logic. A future difficulty tier is a
## different .tres swapped in here - never an edit to the scoring code.

@export_group("Movement")
## Units per second on foot. 540 since P0-11 (was 440): the first human playtest
## found the old pace slow. Crouching and carrying are scales of this number, so
## they moved by the same ratio.
@export var move_speed: float = 540.0
## Multiplier applied to move_speed while carrying.
##
## Laden actors move slower than free ones, so grabbing a cash bundle costs
## something on the run out rather than being a free upgrade to your team's
## speed.
@export var carry_speed_scale: float = 0.85
## Actor body radius, for collision against level geometry. Also acts as the
## body's half-height, so a resting actor's centre sits this far above the
## floor it stands on.
@export var actor_radius: float = 20.0

## How tall an actor STANDS, head to heel.
##
## The collision body is a sphere of actor_radius - 40 units tall - and the
## thing a player watches is 180. That gap is a deliberate simplification
## (see MovementSystem), but it is not free: any rule about VERTICAL room has
## to use this number, or it reasons about a marble where the player sees a
## person. Jumping is the case that made it necessary - a 40-tall sphere has
## headroom under a ceiling that a 180-tall body does not, so a jump sized
## against the sphere put the visible character through the floor above.
##
## Geometry is already built to it: WORLD_AUTHORING §12's thresholds are all
## quoted for "a 180-unit body".
@export var actor_height: float = 180.0

## Room above an actor's head before it hits something, standing here.
##
## Clamped at zero rather than going negative: a body already intersecting a
## ceiling has no headroom, not negative headroom, and every caller wants the
## same answer for both.
func headroom(clear_height: float) -> float:
	return maxf(0.0, clear_height - actor_height)

@export_group("Verbs")
## Multiplier applied to move_speed while crouched.
##
## Crouching has to COST something or it is strictly better than standing: it
## fits everywhere standing fits, plus the gaps standing does not. Slower is
## the cost, and it is what makes taking the crawl space a decision rather than
## the obvious move.
@export var crouch_speed_scale: float = 0.55
## Multiplier on move_speed while the actor stands on ground its own team owns
## (its house and its side of the fence): defenders are faster at home (P4-8,
## REVIEW). Streets and the other family's ground give 1.0. It multiplies with
## the carry and crouch scales.
@export var home_speed_scale: float = 1.08
## Upward speed given to a jump, in units per second.
##
## An IMPULSE, per WORLD_AUTHORING §5: one shove at takeoff, and the existing
## gravity integrator does the rest. Nothing accumulates and there is no
## hold-to-go-higher, which would be a second integrator and a second thing to
## desync.
##
## 900 against gravity 2000 peaks at about 200 units - just over vault_height
## (120), well under a storey (300). That is the whole design of the number: a
## jump gets you ON TOP OF the things the threshold set says are waist-high, and
## never onto the next floor. Stairs stay the way upstairs.
##
## It is also why there is no vault verb. An automatic vault did the same
## traversal, but it moved the body on a scripted path that gravity did not
## govern - so a vault started under a low ceiling carried the body up through
## it. Jump clears the same obstacles while remaining an ordinary falling body
## the whole way, which cannot clip by construction.
@export var jump_speed: float = 900.0

## How fast a thrown carriable leaves the hand, in units per second.
##
## Against gravity 2000 and the fixed launch angle below, 1100 carries a bundle
## roughly 600 units - past a garden fence, across a corridor, up onto a
## balcony. Far enough to be worth doing and short enough that it is a pass
## between team-mates rather than a way to cross the map alone.
@export var throw_speed: float = 1100.0
## How steeply a throw leaves the hand, as a fraction of the launch speed put
## into the vertical.
##
## Fixed rather than aimed. DESIGN_DIRECTION §5: low precision, high
## consequence - a party game breaks when it rewards mechanical skill, so the
## player chooses WHERE to face and the arc is the same every time. It is also
## what makes a throw readable to everyone watching it.
@export var throw_lift: float = 0.55

## Peak height of a jump, for anyone sizing geometry against it. Derived, never
## authored - two numbers that must agree are one number that drifts.
func jump_height() -> float:
	if gravity <= 0.0:
		return 0.0
	return (jump_speed * jump_speed) / (2.0 * gravity)

func crouch_speed() -> float:
	return move_speed * crouch_speed_scale

@export_group("Gravity")
## Downward acceleration in units per second squared. Zero or less means no
## gravity is authored and actors do not fall - only ever right for a fixture
## that is testing horizontal rules. See WORLD_AUTHORING.md §5.
@export var gravity: float = 2000.0
## Fall speed is capped so a long drop cannot outrun the swept test.
@export var terminal_fall_speed: float = 3000.0
## How high a threshold an actor walks over without a jump. Stairs and door
## sills should not require a verb the game may never have.
@export var step_up_height: float = 30.0

## ---- the threshold set ----
##
## These four numbers, plus step_up_height above, are the whole vocabulary of
## height in this game. Every ledge, gap and drop in every level is built to one
## of them, with NO exceptions - not one hand-placed ledge at an in-between
## height, ever.
##
## That is not tidiness. The strategy space comes from players trusting that a
## thing which LOOKS climbable IS climbable, everywhere, and improvising on that
## trust. A single exception teaches them the rule is unreliable, and once they
## stop trusting it they stop improvising and the emergent play goes with it
## (ARCHITECTURE.md §9 - uniform rules, never curated lists).
##
## Jump and crouch read these now; drop and throw do not exist yet. The GEOMETRY
## is sized for all of them because retrofitting heights into a finished house
## is the expensive version. See WORLD_AUTHORING.md §12.

## Waist height on a 180-unit body.
##
## A THRESHOLD, not a verb. There is no vault: a jump clears this (measured 188
## against 120) and lands you on top, which is the same traversal with one less
## mechanism and no automatic behaviour to be surprised by. What the number
## still does is size geometry - counters, windowsills, low walls and railings
## are all built to it, so "waist-high" means one height everywhere and a
## player who can jump one can jump all of them.
@export var vault_height: float = 120.0
## Clear opening a crouching body passes through. Under a counter, through a
## serving hatch, along a crawl space.
@export var crouch_gap: float = 130.0
## The furthest an actor may drop and keep going. Also the fall a one-way route
## is allowed to be: past this, the surface refuses the edge in both directions
## rather than offering a trip nobody survives.
@export var max_drop_height: float = 480.0

@export_group("Ways into a room")
## How many independent approaches a room that matters must have, and how many
## it should have. Below `routes_required` the level does not load; below
## `routes_wanted` the bake says so and carries on.
##
## BOTH ARE TWO, and the second number used to be three. That was a mistake with
## a long tail: a generator pointed at an inequality builds the cheapest thing
## that satisfies it, and three independent ways into every room bought eighteen
## rooms across three floors, two staircases, and light wells nobody could see
## the entrance to. The gate was working perfectly. It was being asked for the
## wrong thing.
##
## Two is the rule worth keeping, because it is the one with a reason: one door
## is one defender, and a room with a single approach is a room where the round
## stops. Beyond that, how many ways into a room is a DESIGN question and the
## answer is different per room - which means it belongs to whoever is drawing
## the house, not to a number the house is generated against.
@export var routes_required: int = 2
@export var routes_wanted: int = 2

@export_group("Interaction ranges")
@export var pickup_range: float = 144.0
@export var capture_range: float = 164.0
@export var rescue_range: float = 164.0
## How far above or below a captor a target may stand and still be in reach
## across the floor (PT10-4, REVIEW): within this height gap, capture_range is
## measured flat (x/z), so a defender beside the yard table (top 120) can seize a
## raider standing on it. Beyond it, the 3D distance counts as before. A 120 top
## plus a margin, well short of a storey (300).
@export var capture_reach_up: float = 130.0
## Under the SNEAK crouch rule (PT6-5, REVIEW): how near, across the floor, a
## crouched body must be before a bot takes it as a target or the spotted
## startle fires. Half the spotted distance (600) a standing carrier is noticed at.
@export var sneak_notice_distance: float = 300.0

@export_group("Holding pen")
## How far apart, centre to centre, prisoners in one pen are put (PT6-2). The
## drawn figure's width plus a gap, not the sim body (actor_radius 20): with
## every prisoner on one spot the bodies were drawn inside each other.
@export var jail_spot_spacing: float = 70.0

@export_group("Timers (seconds)")
@export var respawn_seconds: float = 0.0
## How long a captured actor stays held when nobody frees them.
@export var capture_hold_seconds: float = 60.0

@export_group("Netcode")
## Ticks between a local input and the tick it is applied on, locally AND on the
## host. Tuning rather than a constant because it is the cheapest knob available
## once real latency is in play, and the right value is a feel judgement.
##
## Holding your own input back by a tick or two gives it time to reach the host
## before the host reaches that tick, so the host applies it on the tick the
## client predicted it on and the client's own actions stop mispredicting at all.
## What remains are other players' actions, which is a much smaller share.
##
## The cost is input latency, paid always, against misprediction paid sometimes.
## Zero is honest for a local match and wrong for an online one.
@export var input_delay_ticks: int = 2

## How often the host sends an unrequested full snapshot, in ticks.
##
## A keyframe. Nothing needs it while the command stream is arriving intact, and
## that is exactly why it exists: the failures it covers are the ones where
## something has already gone wrong quietly. Cheap at this scale - a few hundred
## bytes against a stream costing ~32 bytes a tick.
##
## PT12-0: 60 (2 s), was 150. A Mac guest and a Windows host may round floats
## differently, and the guest's confirmed world is a command replica: body-to-body
## contacts amplify a 0.01 cm per tick difference to ~38 cm within 150 ticks
## (prediction_test). A 4v4 keyframe is ~1.8 KB, so every 2 s costs ~0.9 KB/s a guest.
@export var snapshot_interval_ticks: int = 60

## How far behind the newest confirmed state remote bodies are drawn, in ticks.
##
## Packets do not arrive on a metronome. Drawing the newest state the moment it
## lands makes every remote body stutter at whatever rate the network happened
## to deliver; sitting slightly in the past means there is always a later state
## to move towards and motion is continuous.
##
## The cost is that other players are seen this many ticks late - which is a
## real disadvantage in a chase, and the reason this is a dial rather than a
## constant. Too low and they jitter, too high and you are shooting at ghosts.
@export var interpolation_delay_ticks: int = 3

## How long a seat stays a player's after they drop, in seconds.
##
## A connection hiccup must not eject anybody: most disconnections are a few
## seconds of nothing, and taking somebody's seat for their router is the worst
## available reading of it. Past this window a bot holds the seat and hands it
## straight back when they return.
##
## The trade is between a squad briefly playing a body short and a player
## briefly losing their place. Both are bad; this decides which.
@export var reconnect_grace_seconds: float = 8.0

## The AI weights that used to sit here now live in BotProfileDef.
##
## They were in the wrong place. This resource is what the WORLD is like, and
## every player in a match shares one; a bot profile is what one OPPONENT is
## like, and a lobby may reasonably mix tiers. Merging them made difficulty a
## property of the level.

func carry_speed() -> float:
	return move_speed * carry_speed_scale
