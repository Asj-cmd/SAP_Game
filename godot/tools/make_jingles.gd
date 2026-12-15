extends SceneTree
## Tool (PT15-16): makes the end sequence's jingles and the front page's sound by
## synthesis, no samples: a plunger-muted trombone "womp womp womp wommmp" for the
## losers, a kazoo-and-brass "ta-da-DAAA" with a smug trill for the winners, and a
## camera shutter plus a printing-press thunk for the front page. Fixed seeds, so a
## re-run writes the same samples. Output is raw f32le interleaved stereo at 44.1 kHz
## for `autobuild/encode_ogg.mjs`.
##   node autobuild/run_tool.mjs make_jingles -- lose|win <out.f32> <loud_rms_db> [variant]
##   node autobuild/run_tool.mjs make_jingles -- page <out.f32> <peak_db> [variant]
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
