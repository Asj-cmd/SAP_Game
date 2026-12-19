extends SceneTree
## Tool (PT15-16): makes the end sequence's jingles and the front page's sound by
## synthesis, no samples: a plunger-muted trombone "womp womp womp wommmp" for the
## losers, a kazoo-and-brass "ta-da-DAAA" with a smug trill for the winners, and a
## camera shutter plus a printing-press thunk for the front page. Fixed seeds, so a
## re-run writes the same samples. Output is raw f32le interleaved stereo at 44.1 kHz
## for `autobuild/encode_ogg.mjs`.
##   node autobuild/run_tool.mjs make_jingles -- lose|win <out.f32> <loud_rms_db> [variant]
##   node autobuild/run_tool.mjs make_jingles -- page <out.f32> <peak_db> [variant]
##     (PT19-5: variant "clink", peak -3, is `art/audio/sfx/coin_clink.ogg`)
##   node autobuild/run_tool.mjs make_jingles -- gfunk <out.f32> <loud_rms_db> a
##   node autobuild/run_tool.mjs make_jingles -- gfunk <out.f32> <loud_rms_db> b|c <loop.f32> <downbeat s> <bpm> <speed>
## PT17-4: "gfunk" is the winners' swagger stinger: (a) all synthesised (a slow swung beat,
## a gliding sub bass, Rhodes stabs, a high whistle lead, one hard hit); (b) and (c) one bar
## of a CC0 hip-hop loop (decoded by `tools/decode_audio.gd`, cut from `downbeat`, played at
## `speed`) ending on the same kind of hit, (c) with a whistle line over it.
## `loud_rms_db`: the level of the loud part, measured the way `autobuild/jingle_features.mjs`
## does (93 ms windows within 12 dB of the loudest). Variants: "" (shipped), "b", "c".

const RATE: float = 44100.0
## Control rate: pitch, level and timbre are worked out every this many samples and
## interpolated between.
const BLOCK: int = 32
## Harmonics per additive voice, and none above this frequency.
const K_MAX: int = 48
const H_MAX: float = 12000.0
## No written sample is louder than this (dBFS).
const PEAK_MAX: float = -1.0
## The tail is cut where the sound falls under this (dBFS).
const TRIM_DB: float = -60.0
## The effect (peaking at -3 dBFS) is cut sooner: where `tools/decode_audio.gd` calls it silence.
const TRIM_DB_EFFECT: float = -50.0
## Room for reverb tails before the trim.
const TAIL: float = 0.7

## Note frequencies (equal temperament, A4 = 440).
static func _hz(name: String) -> float:
	var names: Dictionary = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5,
		"F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}
	var octave: int = int(name.right(1))
	var pc: int = int(names[name.left(name.length() - 1)])
	var midi: int = 12 * (octave + 1) + pc
	return 440.0 * pow(2.0, float(midi - 69) / 12.0)

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty() and args[0] == "--":
		args = args.slice(1)
	if args.size() < 3:
		print("usage: see the header of tools/make_jingles.gd")
		quit(2)
		return
	var kind: String = args[0]
	var out_path: String = args[1]
	var level: float = float(args[2])
	var variant: String = args[3] if args.size() > 3 else ""
	var started: int = Time.get_ticks_msec()
	var stereo: Array[PackedFloat32Array] = []
	match kind:
		"lose": stereo = _lose(variant)
		"win": stereo = _win(variant)
		"page": stereo = _page(variant)
		"gfunk": stereo = _gfunk(variant, args.slice(4))
		_:
			print("unknown kind %s" % kind)
			quit(2)
			return
	_write(stereo, out_path, level, kind == "page")
	print("(%d ms)" % (Time.get_ticks_msec() - started))
	quit(0)

# ---- building blocks ----

static func _buffer(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(int(seconds * RATE))
	return out

## Harmonic amplitudes for one control point `c` = [f0, amplitude, formant Hz, brightness Hz]:
## k^-slope, rolled off 12 dB per octave above the brightness, raised round each formant
## ([multiple of the formant Hz, gain, width in octaves]).
static func _weights(c: Array, slope: float, formants: Array) -> PackedFloat32Array:
	var f0: float = float(c[0])
	var amp: float = float(c[1])
	var formant: float = float(c[2])
	var bright: float = float(c[3])
	var w: PackedFloat32Array = PackedFloat32Array()
	w.resize(K_MAX)
	for k: int in K_MAX:
		var h: float = float(k + 1) * f0
		if h > H_MAX or amp <= 0.0:
			continue
		var g: float = 1.0
		for f: Array in formants:
			var octaves: float = log(h / (formant * float(f[0]))) / log(2.0) / float(f[2])
			g += float(f[1]) * exp(-0.5 * octaves * octaves)
		w[k] = amp * g * pow(float(k + 1), -slope) / (1.0 + pow(h / bright, 2.0))
	return w

## One additive voice added into `out` from `start` s for `length` s. `ctl.call(t)` gives
## [f0 Hz, amplitude, formant Hz, brightness Hz] at `t` s into the note. `fizz` adds a
## band of noise buzzing at the fundamental (a kazoo's membrane), `fizz` times the level.
func _voice(out: PackedFloat32Array, start: float, length: float, ctl: Callable, slope: float,
		formants: Array, detune_cents: float, fizz: float = 0.0, rng: RandomNumberGenerator = null) -> void:
	var at: int = int(start * RATE)
	var n: int = mini(int(length * RATE), out.size() - at)
	var det: float = pow(2.0, detune_cents / 1200.0)
	var c0: Array = ctl.call(0.0)
	var w0: PackedFloat32Array = _weights(c0, slope, formants)
	var phase: float = 0.0
	var lp1: float = 0.0
	var lp2: float = 0.0
	var b: int = 0
	while b < n:
		var e: int = mini(b + BLOCK, n)
		var c1: Array = ctl.call(float(e) / RATE)
		var w1: PackedFloat32Array = _weights(c1, slope, formants)
		var kk: int = 0
		for k: int in K_MAX:
			if w0[k] != 0.0 or w1[k] != 0.0:
				kk = k + 1
		var span: float = float(e - b)
		for i: int in range(b, e):
			var u: float = float(i - b) / span
			var f0: float = lerpf(float(c0[0]), float(c1[0]), u) * det
			phase = fmod(phase + TAU * f0 / RATE, TAU)
			var s: float = 0.0
			for k: int in kk:
				s += (w0[k] + (w1[k] - w0[k]) * u) * sin(float(k + 1) * phase)
			if fizz > 0.0:
				# High band of noise (two one-poles: white minus its 1.8 kHz low-pass, then 7 kHz),
				# gated by the fundamental's phase so it buzzes with the note.
				var x: float = rng.randf_range(-1.0, 1.0)
				lp1 += 0.226 * (x - lp1)
				lp2 += 0.63 * ((x - lp1) - lp2)
				var amp: float = lerpf(float(c0[1]), float(c1[1]), u)
				s += fizz * amp * lp2 * (0.55 + 0.45 * sin(phase))
			out[at + i] += s
		c0 = c1
		w0 = w1
		b = e

## A one-pole low-pass of `x` at `hz` (applied twice: 12 dB per octave).
static func _lowpass(x: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	var a: float = 1.0 - exp(-TAU * hz / RATE)
	var y1: float = 0.0
	var y2: float = 0.0
	var out: PackedFloat32Array = x.duplicate()
	for i: int in x.size():
		y1 += a * (x[i] - y1)
		y2 += a * (y1 - y2)
		out[i] = y2
	return out

static func _highpass(x: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	var low: PackedFloat32Array = _lowpass(x, hz)
	var out: PackedFloat32Array = x.duplicate()
	for i: int in x.size():
		out[i] = x[i] - low[i]
	return out

## A small room (Schroeder: four damped combs, two all-passes), `offset` samples longer on
## the right so the two sides differ. Returns the wet signal only.
static func _room(x: PackedFloat32Array, offset: int, feedback: float = 0.74) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(x.size())
	for d: int in [1116, 1188, 1277, 1356]:
		var delay: int = d + offset
		var ring: PackedFloat32Array = PackedFloat32Array()
		ring.resize(delay)
		var filt: float = 0.0
		var idx: int = 0
		for i: int in x.size():
			var y: float = ring[idx]
			filt = y * 0.7 + filt * 0.3
			ring[idx] = x[i] + filt * feedback
			idx = (idx + 1) % delay
			out[i] += y * 0.25
	for d: int in [556, 441]:
		var delay: int = d + offset
		var ring: PackedFloat32Array = PackedFloat32Array()
		ring.resize(delay)
		var idx: int = 0
		for i: int in out.size():
			var held: float = ring[idx]
			var y: float = held - out[i]
			ring[idx] = out[i] + held * 0.5
			idx = (idx + 1) % delay
			out[i] = y
	return out

## Mono `layers` ([buffer, gain, pan -1..1]) into stereo, plus a room (`wet`).
static func _mix(layers: Array, wet: float) -> Array[PackedFloat32Array]:
	var n: int = (layers[0][0] as PackedFloat32Array).size()
	var left: PackedFloat32Array = PackedFloat32Array()
	left.resize(n)
	var right: PackedFloat32Array = PackedFloat32Array()
	right.resize(n)
	var dry: PackedFloat32Array = PackedFloat32Array()
	dry.resize(n)
	for layer: Array in layers:
		var buf: PackedFloat32Array = layer[0]
		var gain: float = float(layer[1])
		var pan: float = float(layer[2])
		var gl: float = gain * sqrt(0.5 * (1.0 - pan))
		var gr: float = gain * sqrt(0.5 * (1.0 + pan))
		for i: int in n:
			left[i] += buf[i] * gl
			right[i] += buf[i] * gr
			dry[i] += buf[i] * gain
	if wet > 0.0:
		var wl: PackedFloat32Array = _room(dry, 0)
		var wr: PackedFloat32Array = _room(dry, 23)
		for i: int in n:
			left[i] += wet * wl[i]
			right[i] += wet * wr[i]
	return [left, right]

## The loud-part RMS of `buf`'s mono sum, as `jingle_features.mjs` measures it.
static func _loud_rms(buf: PackedFloat32Array) -> float:
	const N: int = 4096
	const HOP: int = 1024
	var rms: Array[float] = []
	var at: int = 0
	while true:
		var sum: float = 0.0
		for i: int in N:
			if at + i < buf.size():
				sum += buf[at + i] * buf[at + i]
		rms.append(sqrt(sum / N))
		if at + N > buf.size():
			break
		at += HOP
	var top: float = 0.0
	for r: float in rms:
		top = maxf(top, r)
	var total: float = 0.0
	var count: int = 0
	for r: float in rms:
		if r > top * 0.25:
			total += r * r
			count += 1
	return sqrt(total / maxi(count, 1))

## A mono layer at unit loud-part RMS.
static func _unit(buf: PackedFloat32Array) -> PackedFloat32Array:
	var g: float = 1.0 / maxf(_loud_rms(buf), 1.0e-9)
	var out: PackedFloat32Array = buf.duplicate()
	for i: int in out.size():
		out[i] *= g
	return out

## Scales to `level` (loud-part RMS, or the peak for `by_peak`), trims the tail under
## TRIM_DB with a 20 ms fade, writes f32 and prints the numbers.
func _write(stereo: Array[PackedFloat32Array], out_path: String, level: float, by_peak: bool) -> void:
	var left: PackedFloat32Array = stereo[0]
	var right: PackedFloat32Array = stereo[1]
	var n: int = left.size()
	var mono: PackedFloat32Array = PackedFloat32Array()
	mono.resize(n)
	var peak: float = 0.0
	for i: int in n:
		mono[i] = (left[i] + right[i]) * 0.5
		peak = maxf(peak, maxf(absf(left[i]), absf(right[i])))
	var gain: float = db_to_linear(level) / (peak if by_peak else _loud_rms(mono))
	if peak * gain > db_to_linear(PEAK_MAX):
		print("note: capped at %.1f dBFS peak" % PEAK_MAX)
		gain = db_to_linear(PEAK_MAX) / peak
	var floor_lin: float = db_to_linear(TRIM_DB_EFFECT if by_peak else TRIM_DB) / gain
	var last: int = 0
	for i: int in n:
		if absf(left[i]) > floor_lin or absf(right[i]) > floor_lin:
			last = i
	var keep: int = mini(last + int(0.02 * RATE), n)
	var fade: int = int(0.02 * RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(keep * 2)
	for i: int in keep:
		var g: float = gain * clampf(float(keep - i) / float(fade), 0.0, 1.0)
		out[2 * i] = left[i] * g
		out[2 * i + 1] = right[i] * g
		mono[i] *= g
	mono.resize(keep)
	var file: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	file.store_buffer(out.to_byte_array())
	file.close()
	print("wrote %s: %.2f s, loud-part rms %.1f, peak %.1f dBFS" % [out_path.get_file(), keep / RATE,
		linear_to_db(_loud_rms(mono)), linear_to_db(peak * gain)])

# ---- the losers: a plunger-muted trombone ----

## One "womp": scooped onto the note, the plunger opening ("w-o") and closing at the
## end ("-mp") with a small droop. The `last` one is held: after a moment the pitch
## wobbles (`wobble_hz`) with the plunger opening on each upswing, then slides down
## `slide_cents` as it fades.
static func _womp(hz: float, length: float, last: bool, wobble_hz: float, slide_cents: float) -> Callable:
	return func(t: float) -> Array:
		var a: float = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(length - (0.34 if last else 0.09), length, t))
		var cents: float = -40.0 * exp(-t / 0.035)
		var open: float = smoothstep(0.0, 0.11, t) * (1.0 - smoothstep(length - 0.13, length, t))
		if last:
			var w: float = smoothstep(0.18, 0.55, t)
			var osc: float = sin(TAU * wobble_hz * (t - 0.18))
			cents += 38.0 * w * osc - slide_cents * smoothstep(length - 0.55, length, t)
			open *= 1.0 - 0.6 * w * (0.5 - 0.5 * osc)
			a *= 1.0 - 0.2 * w * (0.5 - 0.5 * osc)
		else:
			cents -= 45.0 * smoothstep(length - 0.12, length, t)
		return [hz * pow(2.0, cents / 1200.0), a, 330.0 + 850.0 * open, 420.0 + 1900.0 * open * maxf(a, 0.0)]

func _lose(variant: String) -> Array[PackedFloat32Array]:
	var notes: Array = ["Bb3", "A3", "Ab3", "G3"]
	var step: float = 0.45
	var short: float = 0.38
	var held: float = 1.15
	var wobble: float = 6.0
	var slide: float = 110.0
	match variant:
		"b": # higher and slower, a deeper slide
			notes = ["D4", "C#4", "C4", "B3"]
			step = 0.5
			short = 0.42
			held = 1.1
			wobble = 5.0
			slide = 160.0
		"c": # low, quicker, sliding a whole tone at the end
			notes = ["F3", "E3", "Eb3", "D3"]
			step = 0.38
			short = 0.31
			held = 1.2
			wobble = 7.0
			slide = 200.0
	var length: float = step * 3.0 + held + TAIL
	var layers: Array = []
	for side: int in 2:
		var buf: PackedFloat32Array = _buffer(length)
		for i: int in 4:
			var last: bool = i == 3
			var dur: float = held if last else short
			_voice(buf, step * i, dur, _womp(_hz(notes[i]), dur, last, wobble, slide), 1.0,
				[[1.0, 2.5, 0.45]], -6.0 if side == 0 else 6.0)
		layers.append([buf, 0.7, -0.25 if side == 0 else 0.25])
	return _mix(layers, 0.14)

# ---- the winners: kazoo and brass ----

## One kazoo note: a sung scoop up to it, a wavering vibrato, an optional trill
## ([start s, end s, rate Hz, semitones up]) and, for `flip`, a cheeky bend up a minor
## third as it ends.
static func _kazoo(hz: float, length: float, trill: Array, flip: bool) -> Callable:
	return func(t: float) -> Array:
		var a: float = smoothstep(0.0, 0.025, t) * (1.0 - smoothstep(length - 0.06, length, t))
		var cents: float = -70.0 * exp(-t / 0.03) + 14.0 * sin(TAU * 5.6 * t) * smoothstep(0.08, 0.3, t)
		if not trill.is_empty():
			var t0: float = float(trill[0])
			var t1: float = float(trill[1])
			var on: float = smoothstep(t0, t0 + 0.03, t) * (1.0 - smoothstep(t1 - 0.03, t1, t))
			var square: float = 0.5 + 0.5 * tanh(6.0 * sin(TAU * float(trill[2]) * (t - t0)))
			cents += on * square * 100.0 * float(trill[3])
		if flip:
			cents += 300.0 * smoothstep(length - 0.13, length - 0.03, t)
			a *= 1.0 + 0.25 * smoothstep(length - 0.13, length - 0.06, t)
		return [hz * pow(2.0, cents / 1200.0), a, 620.0, 6500.0]

## A brass stab: a bright, fast attack darkening as it dies away over `decay` s.
static func _stab(hz: float, length: float, decay: float) -> Callable:
	return func(t: float) -> Array:
		var a: float = smoothstep(0.0, 0.015, t) * (0.35 + 0.65 * exp(-t / decay)) * (1.0 - smoothstep(length - 0.06, length, t))
		var cents: float = -25.0 * exp(-t / 0.02)
		return [hz * pow(2.0, cents / 1200.0), a, 1000.0, 700.0 + 2600.0 * exp(-t / 0.12)]

const KAZOO_FORMANTS: Array = [[1.0, 3.0, 0.35], [2.7, 4.0, 0.3], [4.8, 2.5, 0.25]]
const BRASS_FORMANTS: Array = [[1.0, 1.2, 0.6]]

func _win(variant: String) -> Array[PackedFloat32Array]:
	var tune: Array = ["D4", "F4", "Bb4"]
	var chord: Array = ["Bb2", "F3", "Bb3", "D4"]
	var s: float = 1.0
	var brass_lead: bool = false
	match variant:
		"b": # C major, a little slower
			tune = ["E4", "G4", "C5"]
			chord = ["C3", "G3", "C4", "E4"]
			s = 1.12
		"c": # D major, quicker, the brass takes the tune an octave over the kazoo
			tune = ["A3", "D4", "F#4"]
			chord = ["D3", "A3", "D4", "F#4"]
			s = 0.9
			brass_lead = true
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1616
	var top_at: float = 0.30 * s
	var top_len: float = 1.42 * s
	var button_at: float = top_at + top_len + 0.02
	var length: float = button_at + 0.3 + TAIL
	var kazoo: Array[PackedFloat32Array] = [_buffer(length), _buffer(length)]
	for side: int in 2:
		var det: float = -7.0 if side == 0 else 7.0
		_voice(kazoo[side], 0.0, 0.12 * s, _kazoo(_hz(tune[0]), 0.12 * s, [], false), 0.5,
			KAZOO_FORMANTS, det, 0.12, rng)
		_voice(kazoo[side], 0.15 * s, 0.12 * s, _kazoo(_hz(tune[1]), 0.12 * s, [], false), 0.5,
			KAZOO_FORMANTS, det, 0.12, rng)
		_voice(kazoo[side], top_at, top_len, _kazoo(_hz(tune[2]), top_len, [0.3 * s, 0.62 * s, 12.0, 2.0], true),
			0.5, KAZOO_FORMANTS, det, 0.12, rng)
	var brass: PackedFloat32Array = _buffer(length)
	for note: String in chord:
		_voice(brass, top_at, 0.95 * s, _stab(_hz(note), 0.95 * s, 0.3), 1.0, BRASS_FORMANTS, 0.0)
		_voice(brass, button_at, 0.26, _stab(_hz(note), 0.26, 0.07), 1.0, BRASS_FORMANTS, 0.0)
	var layers: Array = [[_unit(kazoo[0]), 0.7, -0.3], [_unit(kazoo[1]), 0.7, 0.3]]
	if brass_lead:
		var lead: PackedFloat32Array = _buffer(length)
		var up: Array = [_hz(tune[0]) * 2.0, _hz(tune[1]) * 2.0, _hz(tune[2]) * 2.0]
		_voice(lead, 0.0, 0.12 * s, _stab(up[0], 0.12 * s, 0.2), 1.0, BRASS_FORMANTS, 0.0)
		_voice(lead, 0.15 * s, 0.12 * s, _stab(up[1], 0.12 * s, 0.2), 1.0, BRASS_FORMANTS, 0.0)
		_voice(lead, top_at, top_len - 0.1, _stab(up[2], top_len - 0.1, 0.8), 1.0, BRASS_FORMANTS, 0.0)
		layers = [[_unit(kazoo[0]), 0.4, -0.3], [_unit(kazoo[1]), 0.4, 0.3], [_unit(lead), 0.9, 0.0]]
	layers.append([_unit(brass), 0.6, 0.0])
	return _mix(layers, 0.12)

# ---- the front page: a camera shutter and a printing-press thunk ----

## A click: a few ms of bright noise.
static func _click(out: PackedFloat32Array, rng: RandomNumberGenerator, at: float, level: float, decay: float) -> void:
	var start: int = int(at * RATE)
	for i: int in int(0.02 * RATE):
		out[start + i] += level * rng.randf_range(-1.0, 1.0) * exp(-float(i) / RATE / decay)

## A ping: a little metal spring ringing at `hz`.
static func _ping(out: PackedFloat32Array, at: float, hz: float, level: float, decay: float) -> void:
	var start: int = int(at * RATE)
	for i: int in int(decay * 6.0 * RATE):
		var t: float = float(i) / RATE
		out[start + i] += level * exp(-t / decay) * (sin(TAU * hz * t) + 0.5 * sin(TAU * hz * 1.37 * t))

## PT19-5: a struck metal ring: each partial [Hz, level, decay s] a decaying sine.
static func _ring(out: PackedFloat32Array, at: float, partials: Array) -> void:
	var start: int = int(at * RATE)
	for p: Array in partials:
		var hz: float = float(p[0])
		var decay: float = float(p[2])
		for i: int in mini(int(decay * 7.0 * RATE), out.size() - start):
			var t: float = float(i) / RATE
			out[start + i] += float(p[1]) * smoothstep(0.0, 0.0008, t) * exp(-t / decay) * sin(TAU * hz * t)

## The press: a low thump falling `hz_from` -> `hz_to`, a short slap of mid noise and,
## if `rustle`, paper settling afterwards.
static func _thunk(low: PackedFloat32Array, mid: PackedFloat32Array, high: PackedFloat32Array,
		rng: RandomNumberGenerator, at: float, level: float, hz_from: float, hz_to: float, decay: float, rustle: bool) -> void:
	var start: int = int(at * RATE)
	var phase: float = 0.0
	for i: int in int(decay * 3.2 * RATE):
		var t: float = float(i) / RATE
		phase += TAU * (hz_to + (hz_from - hz_to) * exp(-t / 0.04)) / RATE
		var env: float = smoothstep(0.0, 0.003, t) * exp(-t / decay) * (1.0 - smoothstep(decay * 2.0, decay * 3.2, t))
		low[start + i] += level * env * sin(phase)
	for i: int in int(0.1 * RATE):
		mid[start + i] += level * 0.8 * rng.randf_range(-1.0, 1.0) * exp(-float(i) / RATE / 0.016)
	if rustle:
		var crackle: float = 0.0
		for i: int in int(0.32 * RATE):
			var t: float = float(i) / RATE
			if rng.randf() < 0.004:
				crackle = rng.randf_range(0.4, 1.0)
			crackle *= 0.9985
			high[start + int(0.015 * RATE) + i] += level * 0.35 * crackle * exp(-t / 0.14) * rng.randf_range(-1.0, 1.0)

## PT17-6: a whoosh `seconds` long into `out` from `at`: noise through a resonant
## band-pass (state-variable) whose centre sweeps 350 -> 2600 -> 700 Hz, swelling to
## its loudest at 70 % and closing fast.
static func _whoosh(out: PackedFloat32Array, rng: RandomNumberGenerator, at: float, seconds: float) -> void:
	var start: int = int(at * RATE)
	var band: float = 0.0
	var low: float = 0.0
	for i: int in int(seconds * RATE):
		var t: float = float(i) / RATE / seconds
		var hz: float = 350.0 + 2250.0 * sin(PI * minf(t / 0.8, 1.0) * 0.5) if t < 0.8 \
			else 2600.0 - 1900.0 * (t - 0.8) / 0.2
		var f: float = 2.0 * sin(PI * hz / RATE)
		var x: float = rng.randf_range(-1.0, 1.0)
		var high: float = x - low - 0.45 * band
		band += f * high
		low += f * band
		var env: float = pow(sin(PI * 0.5 * minf(t / 0.7, 1.0)), 2.0) * (1.0 - smoothstep(0.72, 1.0, t))
		out[start + i] += env * band

func _page(variant: String) -> Array[PackedFloat32Array]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1015
	var length: float = 0.9 + TAIL
	var click: PackedFloat32Array = _buffer(length)
	var low: PackedFloat32Array = _buffer(length)
	var mid: PackedFloat32Array = _buffer(length)
	var high: PackedFloat32Array = _buffer(length)
	var ping: PackedFloat32Array = _buffer(length)
	match variant:
		"whoosh": # PT17-6: the newspaper spinning in: air rushing past, rising then falling, a paper slap as it lands
			length = 1.2 + TAIL
			click = _buffer(length)
			low = _buffer(length)
			mid = _buffer(length)
			high = _buffer(length)
			ping = _buffer(length)
			_whoosh(ping, rng, 0.0, 1.0)
			_thunk(low, mid, high, rng, 0.98, 0.35, 120.0, 70.0, 0.05, true)
		"stamp": # PT17-6: a rubber stamp thumped onto the sheet: a dull knock on the desk, a rubbery slap
			_thunk(low, mid, high, rng, 0.0, 1.0, 170.0, 75.0, 0.055, false)
			_click(click, rng, 0.0, 0.35, 0.003)
			_ping(ping, 0.004, 620.0, 0.05, 0.012)
		"clink": # PT19-5: a gold coin landing on the pavement: a tick of contact, then a
			# bright inharmonic ring (a thin metal disc's partials near 3.1, 4.6 and 5.9 kHz)
			# dying over about 150 ms, and a quieter second tap as it bounces
			_click(click, rng, 0.0, 0.5, 0.0015)
			_ring(ping, 0.0005, [[3120.0, 1.0, 0.05], [4630.0, 0.7, 0.035], [5910.0, 0.45, 0.025], [2210.0, 0.25, 0.03]])
			_click(click, rng, 0.11, 0.18, 0.0012)
			_ring(ping, 0.1105, [[3120.0, 0.3, 0.03], [4630.0, 0.22, 0.02], [5910.0, 0.15, 0.015]])
		"shutter": # PT17-5: the family photo: the shipped page's shutter alone, no press
			_click(click, rng, 0.0, 0.75, 0.004)
			_click(click, rng, 0.042, 1.0, 0.006)
			_ping(ping, 0.06, 3800.0, 0.07, 0.018)
		"b": # one sharp click, a longer spring, a heavier press
			_click(click, rng, 0.0, 1.0, 0.003)
			_ping(ping, 0.012, 3300.0, 0.12, 0.035)
			_thunk(low, mid, high, rng, 0.3, 1.0, 85.0, 45.0, 0.18, true)
		"c": # shutter, the film winding on, and the press stamping twice
			_click(click, rng, 0.0, 0.8, 0.004)
			_click(click, rng, 0.04, 1.0, 0.006)
			var winder: int = int(0.1 * RATE)
			for i: int in int(0.16 * RATE):
				var t: float = float(i) / RATE
				var env: float = sin(PI * t / 0.16)
				click[winder + i] += 0.12 * env * (fmod(t * 95.0, 1.0) * 2.0 - 1.0 + 0.6 * rng.randf_range(-1.0, 1.0))
			_thunk(low, mid, high, rng, 0.36, 1.0, 95.0, 55.0, 0.12, false)
			_thunk(low, mid, high, rng, 0.52, 0.7, 95.0, 55.0, 0.12, true)
		_: # two tight clicks (the shutter opening and closing) and a spring tick, then the press
			_click(click, rng, 0.0, 0.75, 0.004)
			_click(click, rng, 0.042, 1.0, 0.006)
			_ping(ping, 0.06, 3800.0, 0.07, 0.018)
			_thunk(low, mid, high, rng, 0.35, 1.0, 95.0, 55.0, 0.13, true)
	var layers: Array = [[_highpass(click, 1500.0), 1.0, 0.0], [ping, 1.0, 0.15], [low, 1.6, 0.0],
		[_highpass(_lowpass(mid, 2200.0), 250.0), 1.2, 0.0], [_lowpass(_highpass(high, 2500.0), 8000.0), 1.0, -0.15]]
	return _mix(layers, 0.08)

# ---- PT17-4: the winners' G-funk swagger ----

static func _midi_hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)

## A kick: a sine falling from ~110 Hz above `low_hz` to `low_hz` (tuned to the key's root so it
## does not beat against the sub), a click on top.
static func _kick(out: PackedFloat32Array, rng: RandomNumberGenerator, at: float, level: float, decay: float,
		low_hz: float = 49.0) -> void:
	var start: int = int(at * RATE)
	var phase: float = 0.0
	for i: int in mini(int(decay * 6.0 * RATE), out.size() - start):
		var t: float = float(i) / RATE
		phase += TAU * (low_hz + 110.0 * exp(-t / 0.03)) / RATE
		var env: float = smoothstep(0.0, 0.002, t) * exp(-t / decay)
		var click: float = 0.35 * rng.randf_range(-1.0, 1.0) * exp(-t / 0.002)
		out[start + i] += level * (env * sin(phase) + click)

## A noise burst for a snare / hat / crash (filtered by the caller's layer), and a
## snare's body tone into `tone` if given.
static func _noise_hit(out: PackedFloat32Array, rng: RandomNumberGenerator, at: float, level: float, decay: float,
		tone: PackedFloat32Array = PackedFloat32Array()) -> void:
	var start: int = int(at * RATE)
	for i: int in mini(int(decay * 6.0 * RATE), out.size() - start):
		var t: float = float(i) / RATE
		out[start + i] += level * rng.randf_range(-1.0, 1.0) * smoothstep(0.0, 0.001, t) * exp(-t / decay)
		if not tone.is_empty() and t < 0.4:
			tone[start + i] += level * 0.6 * exp(-t / 0.07) * (sin(TAU * 185.0 * t) + 0.5 * sin(TAU * 330.0 * t))

## An electric piano note: the fundamental, a fading octave and a short bright tine,
## held `length` s then let go over 0.12 s.
static func _rhodes(out: PackedFloat32Array, at: float, hz: float, length: float, level: float) -> void:
	var start: int = int(at * RATE)
	for i: int in mini(int((length + 0.5) * RATE), out.size() - start):
		var t: float = float(i) / RATE
		var env: float = smoothstep(0.0, 0.004, t) * exp(-t / 1.1) * clampf(1.0 - (t - length) / 0.12, 0.0, 1.0)
		var p: float = TAU * hz * t
		var trem: float = 1.0 + 0.08 * sin(TAU * 4.5 * t)
		out[start + i] += level * env * trem * (sin(p) + 0.4 * exp(-t / 0.3) * sin(2.0 * p)
			+ 0.15 * exp(-t / 0.04) * sin(7.0 * p))

## One monophonic gliding voice: `notes` = [start s, midi, length s, bend semitones
## over the note's last 40 %]. The pitch glides to each note (`glide` s time constant),
## vibrato (`vib` cents, 5.8 Hz) comes in after 0.12 s; `shape.call(phase)` is the wave.
static func _glide(out: PackedFloat32Array, notes: Array, glide: float, vib: float, shape: Callable,
		start_drop: float = 0.0) -> void:
	var f: float = _midi_hz(float(notes[0][1]) - start_drop)
	var amp: float = 0.0
	var phase: float = 0.0
	var k_glide: float = 1.0 - exp(-1.0 / (glide * RATE))
	var k_on: float = 1.0 - exp(-1.0 / (0.006 * RATE))
	var k_off: float = 1.0 - exp(-1.0 / (0.04 * RATE))
	var first: int = int(float(notes[0][0]) * RATE)
	var current: int = -1
	for i: int in range(first, out.size()):
		var t: float = float(i) / RATE
		while current + 1 < notes.size() and t >= float(notes[current + 1][0]):
			current += 1
		var note: Array = notes[current]
		var into: float = t - float(note[0])
		var length: float = float(note[2])
		var gate: bool = into < length
		var midi: float = float(note[1]) + float(note[3]) * smoothstep(length * 0.6, length, into)
		midi += vib / 100.0 * smoothstep(0.12, 0.3, into) * sin(TAU * 5.8 * into)
		f += (_midi_hz(midi) - f) * k_glide
		amp += ((1.0 if gate else 0.0) - amp) * (k_on if gate else k_off)
		if not gate and amp < 0.0005 and current == notes.size() - 1:
			break
		phase = fmod(phase + TAU * f / RATE, TAU)
		out[i] += amp * float(shape.call(phase))

static func _sub_wave(p: float) -> float:
	var s: float = sin(p)
	for k: int in range(2, 7):
		s += 0.15 * sin(float(k) * p) / float(k)
	return tanh(1.4 * s) / tanh(1.4)

static func _whistle_wave(p: float) -> float:
	return sin(p) + 0.18 * sin(2.0 * p) + 0.12 * tanh(3.0 * sin(p))

## The final hit at `at` in a key whose root is `root` (a MIDI pitch class, 0 = C): a big
## kick, snare and crash, a long sub on the root, a minor-ninth Rhodes chord.
func _hit(parts: Dictionary, rng: RandomNumberGenerator, at: float, root: int) -> void:
	var bass_root: float = _bass_root(root)
	_kick(parts["kick"], rng, at, 1.25, 0.3, _midi_hz(bass_root))
	_noise_hit(parts["snare"], rng, at, 1.0, 0.2, parts["tone"])
	_noise_hit(parts["crash"], rng, at, 0.7, 0.75)
	_glide(parts["bass"], [[at, bass_root, 1.1, 0.0]], 0.02, 0.0, _sub_wave)
	# Root, fifth, root, minor third, ninth: the root doubled so the chord reads as its root,
	# held long enough to ring over the crash's tail.
	for semis: int in [12, 19, 24, 27, 38]:
		_rhodes(parts["keys"], at, _midi_hz(bass_root + float(semis)), 1.3, 0.5)

## The sub's root: the key's root in the first octave from E1 up.
static func _bass_root(root: int) -> float:
	return 24.0 + float(root) + (12.0 if root < 4 else 0.0)

func _parts(length: float) -> Dictionary:
	var parts: Dictionary = {}
	for part: String in ["kick", "snare", "tone", "hats", "crash", "bass", "keys", "lead"]:
		parts[part] = _buffer(length)
	return parts

## The parts as mono layers [buffer, gain, pan] (each at unit loud-part RMS, then mixed).
func _gfunk_layers(parts: Dictionary, gains: Dictionary) -> Array:
	var shaped: Dictionary = {
		"kick": parts["kick"],
		"snare": _lowpass(_highpass(parts["snare"], 900.0), 8000.0),
		"tone": parts["tone"],
		"hats": _highpass(parts["hats"], 7000.0),
		"crash": _highpass(parts["crash"], 4500.0),
		"bass": _lowpass(parts["bass"], 700.0),
		"keys": _lowpass(parts["keys"], 4000.0),
		"lead": _lowpass(parts["lead"], 5000.0)}
	var pans: Dictionary = {"hats": 0.3, "crash": -0.2, "keys": -0.15, "lead": 0.12}
	var layers: Array = []
	for part: String in gains:
		var buf: PackedFloat32Array = shaped[part]
		var any: bool = false
		for i: int in range(0, buf.size(), 64):
			if buf[i] != 0.0:
				any = true
				break
		if any:
			layers.append([_unit(buf), float(gains[part]), float(pans.get(part, 0.0))])
	return layers

func _gfunk(variant: String, extra: PackedStringArray) -> Array[PackedFloat32Array]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1704
	if variant == "b" or variant == "c":
		return _gfunk_loop(variant, extra, rng)
	# (a) 92 BPM, G minor, one swung bar then the hit on the next downbeat.
	var step: float = 60.0 / 92.0 / 4.0
	var hit_at: float = step * 16.0
	var length: float = hit_at + 1.1 + TAIL
	var parts: Dictionary = _parts(length)
	for s: int in [0, 3, 7, 10]:
		_kick(parts["kick"], rng, step * s, 1.0 if s % 8 == 0 else 0.8, 0.28, _midi_hz(_bass_root(7)))
	for s: int in [4, 12]:
		_noise_hit(parts["snare"], rng, step * s, 1.0, 0.16, parts["tone"])
	_noise_hit(parts["snare"], rng, step * 15.0, 0.25, 0.06)
	for s: int in range(0, 16, 2):
		var swing: float = step * 0.33 if s % 4 == 2 else 0.0
		_noise_hit(parts["hats"], rng, step * s + swing, 0.8 if s % 4 == 0 else 0.5, 0.15 if s == 14 else 0.03)
	# The sub: root G1 = 31; a walking figure gliding note to note.
	var bass: Array = [[0, 0, 3], [3, 12, 1], [4, 0, 2], [6, 3, 2], [8, 5, 3], [11, 7, 1], [12, 10, 2], [14, 7, 2]]
	var bass_notes: Array = []
	for b: Array in bass:
		bass_notes.append([step * float(b[0]), 31.0 + float(b[1]), step * float(b[2]) - 0.02, 0.0])
	_glide(parts["bass"], bass_notes, 0.035, 0.0, _sub_wave)
	# Rhodes stabs: Gm9, Cm9, Dm7 (voicings over the bass).
	var stabs: Array = [[2, [58, 62, 65, 69], 2.0], [9, [60, 63, 67, 70], 1.5], [13, [60, 62, 65, 69], 1.0]]
	for stab: Array in stabs:
		for midi: int in stab[1]:
			_rhodes(parts["keys"], step * float(stab[0]), _midi_hz(float(midi)), step * float(stab[2]), 0.5)
	# The whistle: slides up into D6, walks down and back, reaches up to F6 and lands on
	# D6 with the hit, then drops a fifth to G5 as it fades.
	var lead: Array = [[0, 86, 3.5, 0], [4, 84, 1.6, 0], [6, 82, 1.6, 0], [8, 84, 1.8, 0], [10, 86, 3.6, 0],
		[14, 89, 1.8, 0], [16, 86, 5.5, -7]]
	var lead_notes: Array = []
	for l: Array in lead:
		lead_notes.append([step * float(l[0]), float(l[1]), step * float(l[2]), float(l[3])])
	_glide(parts["lead"], lead_notes, 0.045, 26.0, _whistle_wave, 5.0)
	_hit(parts, rng, hit_at, 7)
	var gains: Dictionary = {"kick": 0.95, "snare": 0.55, "tone": 0.35, "hats": 0.22, "crash": 0.18,
		"bass": 0.75, "keys": 0.4, "lead": 0.5}
	return _mix(_gfunk_layers(parts, gains), 0.1)

## (b), (c): one bar of a decoded CC0 loop from `downbeat` (in the decoded file's own
## seconds), played at `speed` (pitch moves with it), its next downbeat let ring 0.12 s
## under the hit. (c) adds a whistle line over the bar.
func _gfunk_loop(variant: String, extra: PackedStringArray, rng: RandomNumberGenerator) -> Array[PackedFloat32Array]:
	var file: FileAccess = FileAccess.open(extra[0], FileAccess.READ)
	var src: PackedFloat32Array = file.get_buffer(file.get_length()).to_float32_array()
	file.close()
	var downbeat: float = float(extra[1])
	var bpm: float = float(extra[2])
	var speed: float = float(extra[3])
	var pre: float = 0.01
	var bar: float = 240.0 / (bpm * speed)
	var hit_at: float = pre + bar
	var length: float = hit_at + 1.1 + TAIL
	var n: int = int(length * RATE)
	var loop: Array[PackedFloat32Array] = [_buffer(length), _buffer(length)]
	var frames: int = src.size() / 2
	for i: int in n:
		var t: float = float(i) / RATE
		if t > hit_at + 0.6:
			break
		var pos: float = (downbeat - pre * speed) * RATE + float(i) * speed
		var j: int = int(pos)
		if j + 1 >= frames:
			break
		var u: float = pos - float(j)
		var env: float = smoothstep(0.0, 0.005, t)
		if t > hit_at:
			env *= exp(-(t - hit_at) / 0.12)
		for side: int in 2:
			loop[side][i] = env * lerpf(src[2 * j + side], src[2 * (j + 1) + side], u)
	# The loop at unit loud-part RMS (of its mono sum, the bar only).
	var mono: PackedFloat32Array = _buffer(length)
	for i: int in n:
		mono[i] = (loop[0][i] + loop[1][i]) * 0.5
	var g: float = 1.0 / maxf(_loud_rms(mono), 1.0e-9)
	var parts: Dictionary = _parts(length)
	# Key roots: the piano tune is in A minor; the lofi loop is in A minor, a minor third
	# down at speed 0.841 (F# minor).
	var root: int = 9
	if variant == "c":
		root = 6
		var step: float = bar / 16.0
		var lead: Array = [[2, 85, 2.0, 0], [4, 88, 1.5, 0], [6, 85, 1.5, 0], [8, 83, 3.0, 0], [12, 81, 1.6, 0],
			[14, 83, 1.8, 0], [16, 85, 5.5, -7]]
		var lead_notes: Array = []
		for l: Array in lead:
			lead_notes.append([pre + step * float(l[0]), float(l[1]), step * float(l[2]), float(l[3])])
		_glide(parts["lead"], lead_notes, 0.045, 26.0, _whistle_wave, 5.0)
	_hit(parts, rng, hit_at, root)
	var gains: Dictionary = {"kick": 0.8, "snare": 0.4, "tone": 0.25, "crash": 0.16, "bass": 0.6, "keys": 0.35,
		"lead": 0.35}
	var mixed: Array[PackedFloat32Array] = _mix(_gfunk_layers(parts, gains), 0.08)
	for side: int in 2:
		for i: int in n:
			mixed[side][i] += loop[side][i] * g * 0.75
	return mixed
