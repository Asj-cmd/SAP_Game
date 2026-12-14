extends SceneTree
## Tool (PT15-11): makes and measures the match ambience. Generated beds (wind, room
## tone) and the car pass come from a fixed seed, so a re-run writes the same samples.
## Output is raw f32le interleaved stereo at 44.1 kHz for `autobuild/encode_ogg.mjs`
## (pass `--fade-ms=0` for the loops: their seam is made here, a fade would dip it).
##   node autobuild/run_tool.mjs make_ambience -- envelope <abs file> [step_s] [max_s]
##   node autobuild/run_tool.mjs make_ambience -- level <abs file> [...]
##   node autobuild/run_tool.mjs make_ambience -- cut <in> <out.f32> <start_s> <len_s> <rms_db> [fade_ms] [lowpass_hz]
##   node autobuild/run_tool.mjs make_ambience -- wind|room|car <out.f32> <rms_db> [seconds] [seed] [variant]
## `rms_db`: the level the output is scaled to (RMS of its sounding part, dBFS).

const RATE: float = 44100.0
## The seam of a generated loop: its last this many seconds are crossfaded into its start.
const SEAM: float = 2.0
## Below this a sample counts as silence for the "sounding part" of a level.
const QUIET_DB: float = -60.0
## No written sample is louder than this (dBFS).
const PEAK_MAX: float = -1.0

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty() and args[0] == "--":
		args = args.slice(1)
	if args.is_empty():
		print("usage: see the header of tools/make_ambience.gd")
		quit(2)
		return
	var mode: String = args[0]
	match mode:
		"envelope":
			_envelope(args[1], float(args[2]) if args.size() > 2 else 0.25,
				float(args[3]) if args.size() > 3 else 600.0)
		"level":
			for i: int in range(1, args.size()):
				_level(args[i])
		"cut":
			_cut(args)
		"wind", "room", "car":
			_generate(mode, args)
		_:
			print("unknown mode %s" % mode)
			quit(2)
			return
	quit(0)

# ---- decoding and measuring ----

func _decode(path: String, max_seconds: float = 1.0e9) -> PackedVector2Array:
	var stream: AudioStream = null
	match path.get_extension().to_lower():
		"mp3": stream = AudioStreamMP3.load_from_file(path)
		"ogg": stream = AudioStreamOggVorbis.load_from_file(path)
		"wav": stream = AudioStreamWAV.load_from_file(path)
	if stream == null:
		print("cannot load %s" % path)
		return PackedVector2Array()
	var playback: AudioStreamPlayback = stream.instantiate_playback()
	playback.start(0.0)
	var frames: PackedVector2Array = PackedVector2Array()
	var total: int = int(minf(stream.get_length(), max_seconds) * RATE)
	while frames.size() < total:
		var chunk: PackedVector2Array = playback.mix_audio(1.0, 4096)
		if chunk.is_empty():
			break
		frames.append_array(chunk)
	frames.resize(mini(frames.size(), total))
	return frames

static func _db(x: float) -> float:
	return linear_to_db(maxf(x, 0.0000001))

func _envelope(path: String, step: float, max_seconds: float) -> void:
	var frames: PackedVector2Array = _decode(path, max_seconds)
	var window: int = maxi(int(step * RATE), 1)
	print("%s: %.2f s" % [path.get_file(), frames.size() / RATE])
	var line: PackedStringArray = PackedStringArray()
	var i: int = 0
	while i < frames.size():
		var end: int = mini(i + window, frames.size())
		var sum: float = 0.0
		for j: int in range(i, end):
			var m: float = (frames[j].x + frames[j].y) * 0.5
			sum += m * m
		line.append("%.0f" % _db(sqrt(sum / float(end - i))))
		if line.size() == 20:
			print("%7.2f  %s" % [(i - (line.size() - 1) * window) / RATE, " ".join(line)])
			line.clear()
		i = end
	if not line.is_empty():
		print("  ...    %s" % " ".join(line))

## RMS of the whole file, RMS of its sounding part (100 ms windows above QUIET_DB),
## loudest 100 ms window and the sample peak, all dBFS.
func _level(path: String) -> void:
	var frames: PackedVector2Array = _decode(path)
	var stats: Dictionary = _stats(frames)
	print("%s: %.2f s  rms %.1f  sounding rms %.1f  loudest 100 ms %.1f  peak %.1f dBFS" % [
		path.get_file(), frames.size() / RATE, stats["rms"], stats["sounding"], stats["loudest"],
		stats["peak"]])

static func _stats(frames: PackedVector2Array) -> Dictionary:
	var window: int = int(0.1 * RATE)
	var total: float = 0.0
	var sounding: float = 0.0
	var sounding_n: int = 0
	var loudest: float = 0.0
	var peak: float = 0.0
	var i: int = 0
	while i < frames.size():
		var end: int = mini(i + window, frames.size())
		var sum: float = 0.0
		for j: int in range(i, end):
			var f: Vector2 = frames[j]
			sum += (f.x * f.x + f.y * f.y) * 0.5
			peak = maxf(peak, maxf(absf(f.x), absf(f.y)))
		total += sum
		var rms: float = sqrt(sum / float(end - i))
		loudest = maxf(loudest, rms)
		if _db(rms) > QUIET_DB:
			sounding += sum
			sounding_n += end - i
		i = end
	var n: int = maxi(frames.size(), 1)
	return {"rms": _db(sqrt(total / n)), "sounding": _db(sqrt(sounding / maxi(sounding_n, 1))),
		"loudest": _db(loudest), "peak": _db(peak)}

## Scales `frames` so its sounding RMS is `rms_db` (`by_loudest`: its loudest 100 ms
## window, for one-shots), writes f32, prints the result.
func _write(frames: PackedVector2Array, out_path: String, rms_db: float, by_loudest: bool = false) -> void:
	var stats: Dictionary = _stats(frames)
	var gain: float = db_to_linear(rms_db - float(stats["loudest" if by_loudest else "sounding"]))
	# Never past PEAK_MAX: a quieter file beats a clipped one (the game's dB makes up).
	gain = minf(gain, db_to_linear(PEAK_MAX - float(stats["peak"])))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(frames.size() * 2)
	var peak: float = 0.0
	for i: int in frames.size():
		var f: Vector2 = frames[i] * gain
		peak = maxf(peak, maxf(absf(f.x), absf(f.y)))
		out[2 * i] = clampf(f.x, -1.0, 1.0)
		out[2 * i + 1] = clampf(f.y, -1.0, 1.0)
	var file: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	file.store_buffer(out.to_byte_array())
	file.close()
	var after: Dictionary = _stats(frames)
	print("wrote %s: %.2f s, sounding rms %.1f, loudest 100 ms %.1f, peak %.1f dBFS" % [out_path.get_file(),
		frames.size() / RATE, float(after["sounding"]) + linear_to_db(gain), float(after["loudest"]) + linear_to_db(gain), _db(peak)])

# ---- cutting a recording ----

## A one-shot from a recording: `len_s` from `start_s`, mono summed to both sides (a far
## sound has no width), an optional one-pole low-pass (distance), `fade_ms` in and out.
func _cut(args: PackedStringArray) -> void:
	var start: float = float(args[3])
	var length: float = float(args[4])
	var rms_db: float = float(args[5])
	var fade_ms: float = float(args[6]) if args.size() > 6 else 30.0
	var lowpass: float = float(args[7]) if args.size() > 7 else 0.0
	var all: PackedVector2Array = _decode(args[1], start + length)
	var first: int = int(start * RATE)
	var frames: PackedVector2Array = PackedVector2Array()
	var a: float = 1.0 - exp(-TAU * lowpass / RATE) if lowpass > 0.0 else 1.0
	var y1: float = 0.0
	var y2: float = 0.0
	for i: int in range(first, all.size()):
		var m: float = (all[i].x + all[i].y) * 0.5
		y1 += a * (m - y1)
		y2 += a * (y1 - y2)
		frames.append(Vector2(y2, y2))
	var fade: int = mini(int(fade_ms * 0.001 * RATE), frames.size() / 2)
	for i: int in fade:
		var g: float = float(i) / float(fade)
		frames[i] *= g
		frames[frames.size() - 1 - i] *= g
	_write(frames, args[2], rms_db, true)

# ---- generated sounds ----

## White noise from a fixed seed.
static func _white(rng: RandomNumberGenerator, n: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	for i: int in n:
		out[i] = rng.randf_range(-1.0, 1.0)
	return out

## Two one-pole low-passes in a row at `hz` (12 dB per octave).
static func _lowpass(x: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	var a: float = 1.0 - exp(-TAU * hz / RATE)
	var y1: float = 0.0
	var y2: float = 0.0
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(x.size())
	# Run in twice over the first second so the loop's start is not a filter warm-up.
	for i: int in mini(int(RATE), x.size()):
		y1 += a * (x[i] - y1)
		y2 += a * (y1 - y2)
	for i: int in x.size():
		y1 += a * (x[i] - y1)
		y2 += a * (y1 - y2)
		out[i] = y2
	return out

## `x` minus its own low-pass at `hz`: a one-pole high-pass.
static func _highpass(x: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	var low: PackedFloat32Array = _lowpass(x, hz)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(x.size())
	for i: int in x.size():
		out[i] = x[i] - low[i]
	return out

## Unit-RMS copy.
static func _norm(x: PackedFloat32Array) -> PackedFloat32Array:
	var sum: float = 0.0
	for v: float in x:
		sum += v * v
	var g: float = 1.0 / sqrt(maxf(sum / maxf(x.size(), 1), 1.0e-12))
	var out: PackedFloat32Array = x.duplicate()
	for i: int in out.size():
		out[i] *= g
	return out

## A seamless loop of `n` samples from stationary noise `x` of n + seam samples: the
## extra tail is laid over the start with equal-power weights (the two are
## uncorrelated), so sample n-1 runs on into sample 0.
static func _seam(x: PackedFloat32Array, n: int, seam: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = x.slice(0, n)
	for i: int in seam:
		var t: float = float(i) / float(seam)
		out[i] = x[i] * sqrt(t) + x[n + i] * sqrt(1.0 - t)
	return out

## A band of noise for one side: `lo`..`hi` Hz, unit RMS, a seamless loop of n samples.
static func _band(rng: RandomNumberGenerator, n: int, seam: int, lo: float, hi: float) -> PackedFloat32Array:
	var x: PackedFloat32Array = _white(rng, n + seam)
	if hi > 0.0:
		x = _lowpass(x, hi)
	if lo > 0.0:
		x = _highpass(x, lo)
	return _norm(_seam(x, n, seam))

## A slow loop-periodic swell: 1 + sum of sines with whole cycles over the loop.
static func _swell(t: float, length: float, parts: Array) -> float:
	var g: float = 1.0
	for p: Array in parts:
		g += float(p[0]) * sin(TAU * float(p[1]) * t / length + float(p[2]))
	return g

func _generate(kind: String, args: PackedStringArray) -> void:
	var out_path: String = args[1]
	var rms_db: float = float(args[2])
	var seconds: float = float(args[3]) if args.size() > 3 else 24.0
	var seed_value: int = int(args[4]) if args.size() > 4 else 1511
	var variant: String = args[5] if args.size() > 5 else ""
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var frames: PackedVector2Array = PackedVector2Array()
	match kind:
		"wind": frames = _wind(rng, seconds, variant)
		"room": frames = _room(rng, seconds, variant)
		"car": frames = _car(rng, seconds, variant)
	_write(frames, out_path, rms_db, kind == "car")

## Light outdoor wind: a low rumble band and a breathier mid band per side (a shared
## part keeps the two sides related), the mid band swelling in slow gusts, and a faint
## leaf rustle riding the gusts. `gusty`: stronger, faster gusts.
func _wind(rng: RandomNumberGenerator, seconds: float, variant: String) -> PackedVector2Array:
	var n: int = int(seconds * RATE)
	var seam: int = int(SEAM * RATE)
	var low_c: PackedFloat32Array = _band(rng, n, seam, 30.0, 220.0)
	var mid_c: PackedFloat32Array = _band(rng, n, seam, 120.0, 700.0)
	var sides: Array = []
	for side: int in 2:
		sides.append([_band(rng, n, seam, 30.0, 220.0), _band(rng, n, seam, 120.0, 700.0),
			_band(rng, n, seam, 2500.0, 7000.0)])
	var depth: float = 0.7 if variant == "gusty" else 0.45
	var gust_parts: Array = [[depth * 0.6, 2.0 if variant != "gusty" else 4.0, 0.3],
		[depth * 0.3, 5.0, 1.7], [depth * 0.1, 11.0, 4.1]]
	var frames: PackedVector2Array = PackedVector2Array()
	frames.resize(n)
	for i: int in n:
		var t: float = float(i) / RATE
		var gust: float = maxf(_swell(t, seconds, gust_parts), 0.05)
		var v: Array[float] = [0.0, 0.0]
		for side: int in 2:
			var b: Array = sides[side]
			var low: float = 0.75 * (b[0] as PackedFloat32Array)[i] + 0.5 * low_c[i]
			var mid: float = 0.75 * (b[1] as PackedFloat32Array)[i] + 0.5 * mid_c[i]
			var rustle: float = (b[2] as PackedFloat32Array)[i]
			v[side] = 0.8 * low * (0.7 + 0.3 * gust) + 0.55 * mid * gust + 0.06 * rustle * gust * gust
		frames[i] = Vector2(v[0], v[1])
	return frames

## Room tone: a dull low band (the house), a breath of air, and a faint fridge-like hum
## at 50 Hz and 100 Hz (whole cycles over the loop, added after the seam so it never
## beats). `hum`: the hum louder.
func _room(rng: RandomNumberGenerator, seconds: float, variant: String) -> PackedVector2Array:
	var n: int = int(seconds * RATE)
	var seam: int = int(SEAM * RATE)
	var common: PackedFloat32Array = _band(rng, n, seam, 20.0, 160.0)
	var sides: Array = []
	for side: int in 2:
		sides.append([_band(rng, n, seam, 20.0, 160.0), _band(rng, n, seam, 300.0, 1800.0)])
	var hum_level: float = 0.25 if variant == "hum" else 0.08
	var frames: PackedVector2Array = PackedVector2Array()
	frames.resize(n)
	for i: int in n:
		var t: float = float(i) / RATE
		var hum: float = hum_level * (sin(TAU * 50.0 * t) + 0.6 * sin(TAU * 100.0 * t + 0.8))
		var v: Array[float] = [0.0, 0.0]
		for side: int in 2:
			var b: Array = sides[side]
			v[side] = 0.6 * (b[0] as PackedFloat32Array)[i] + 0.6 * common[i] \
				+ 0.12 * (b[1] as PackedFloat32Array)[i] + hum
		frames[i] = Vector2(v[0], v[1])
	return frames

## A car passing on a street some way off, `seconds` long: tyre roar (noise whose
## brightness and level swell and fall), an engine note gliding down through the pass
## (Doppler), drifting from one side to the other. `van`: lower, slower.
func _car(rng: RandomNumberGenerator, seconds: float, variant: String) -> PackedVector2Array:
	var n: int = int(seconds * RATE)
	var mid_t: float = seconds * 0.5
	var spread: float = seconds * (0.2 if variant == "van" else 0.16)
	var x: PackedFloat32Array = _white(rng, n)
	# Brightness follows the swell: one-pole low-pass, cutoff 250 Hz far -> 1400 Hz near.
	var y1: float = 0.0
	var y2: float = 0.0
	var tyre: PackedFloat32Array = PackedFloat32Array()
	tyre.resize(n)
	var swell: PackedFloat32Array = PackedFloat32Array()
	swell.resize(n)
	for i: int in n:
		var t: float = float(i) / RATE
		var s: float = exp(-0.5 * pow((t - mid_t) / spread, 2.0))
		swell[i] = s
		var a: float = 1.0 - exp(-TAU * (250.0 + 1150.0 * s) / RATE)
		y1 += a * (x[i] - y1)
		y2 += a * (y1 - y2)
		tyre[i] = y2
	tyre = _norm(_highpass(tyre, 60.0))
	var base: float = 38.0 if variant == "van" else 52.0
	var phase: float = 0.0
	var frames: PackedVector2Array = PackedVector2Array()
	frames.resize(n)
	for i: int in n:
		var t: float = float(i) / RATE
		var u: float = (t - mid_t) / spread
		var hz: float = base * (1.0 - 0.05 * tanh(u * 1.5))
		phase += TAU * hz / RATE
		var engine: float = 0.5 * sin(phase) + 0.3 * sin(2.0 * phase + 0.4) + 0.15 * sin(3.0 * phase + 1.1)
		var s: float = swell[i]
		var level: float = s * s * 0.85 + s * 0.15
		var v: float = (tyre[i] + 0.35 * engine) * level
		var pan: float = clampf(tanh(u * 0.8) * 0.6, -0.6, 0.6)
		frames[i] = Vector2(v * sqrt(0.5 * (1.0 - pan)), v * sqrt(0.5 * (1.0 + pan)))
	return frames
