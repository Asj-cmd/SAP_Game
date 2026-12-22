extends SceneTree
## Debug tool (PT2-4): a rough pitch contour of Ogg Vorbis files, so a jingle that ends
## going up or down can be told apart without listening. Decodes through
## AudioStreamPlayback.mix_audio (no audio driver needed), then per 40 ms window prints
## the loudness and an autocorrelation pitch estimate (80-1200 Hz).
##   node autobuild/run_tool.mjs audio_probe -- <abs path.ogg> [...]

const WINDOW: int = 1764 # 40 ms at 44.1 kHz
const MIN_HZ: float = 80.0
const MAX_HZ: float = 1200.0

## `--ends` prints only the loudness of the first and last 2 s in 0.25 s steps (a loop check).
var _ends_only: bool = false
## `--stats` (PT21-8) prints one line per file for picking a short hit by its numbers:
## peak and loudest-100 ms dBFS, when it first gets loud (-30 dBFS), when it has died
## away (40 dB under its peak), and how its first 80 ms splits between low (< ~250 Hz),
## mid and high (> ~3 kHz) energy (one-pole filters), plus zero crossings per ms.
var _stats_only: bool = false

func _init() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--ends":
			_ends_only = true
		elif arg == "--stats":
			_stats_only = true
		elif arg.ends_with(".ogg"):
			_probe(arg)
	quit(0)

static func _db(x: float) -> float:
	return 20.0 * log(maxf(x, 0.000001)) / log(10.0)

func _stats(path: String, mono: PackedFloat32Array, rate: float) -> void:
	var peak: float = 0.0
	for v: float in mono:
		peak = maxf(peak, absf(v))
	var win: int = int(rate * 0.1)
	var loudest: float = 0.0
	var at: int = 0
	while at < mono.size():
		var sum: float = 0.0
		var n: int = 0
		for i: int in range(at, mini(at + win, mono.size())):
			sum += mono[i] * mono[i]
			n += 1
		loudest = maxf(loudest, sqrt(sum / maxi(n, 1)))
		at += win / 4
	var first: int = 0
	while first < mono.size() - 1 and absf(mono[first]) < 0.0316:
		first += 1
	var last: int = mono.size() - 1
	while last > 0 and absf(mono[last]) < peak * 0.01:
		last -= 1
	var head: int = mini(mono.size(), first + int(rate * 0.08))
	var a_low: float = 1.0 - exp(-TAU * 250.0 / rate)
	var a_high: float = 1.0 - exp(-TAU * 3000.0 / rate)
	var low: float = 0.0
	var smooth: float = 0.0
	var e_low: float = 0.0
	var e_high: float = 0.0
	var e_all: float = 0.0
	var crossings: int = 0
	for i: int in range(first, head):
		var v: float = mono[i]
		low += a_low * (v - low)
		smooth += a_high * (v - smooth)
		var high: float = v - smooth
		e_low += low * low
		e_high += high * high
		e_all += v * v
		if i > first and (mono[i - 1] < 0.0) != (v < 0.0):
			crossings += 1
	e_all = maxf(e_all, 0.000001)
	print("%s  %.2f s  peak %.1f dBFS  loudest100 %.1f dBFS  loud at %.3f s  dies %.2f s  low %d%% mid %d%% high %d%%  zc/ms %.1f" % [
		path.get_file(), mono.size() / rate, _db(peak), _db(loudest), first / rate, last / rate,
		int(e_low / e_all * 100.0), int(maxf(0.0, 1.0 - (e_low + e_high) / e_all) * 100.0),
		int(e_high / e_all * 100.0), crossings / ((head - first) / rate * 1000.0)])

func _probe(path: String) -> void:
	var stream: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_file(path)
	if stream == null:
		print("%s: cannot load" % path)
		return
	var rate: float = 44100.0
	var playback: AudioStreamPlayback = stream.instantiate_playback()
	playback.start(0.0)
	var mono: PackedFloat32Array = PackedFloat32Array()
	var total: int = int(stream.get_length() * rate)
	while mono.size() < total:
		var chunk: PackedVector2Array = playback.mix_audio(1.0, 4096)
		if chunk.is_empty():
			break
		for f: Vector2 in chunk:
			mono.append((f.x + f.y) * 0.5)
	var line: PackedStringArray = PackedStringArray()
	if _stats_only:
		_stats(path, mono, rate)
		return
	if _ends_only:
		var step: int = int(rate * 0.25)
		for start: int in [0, maxi(mono.size() - step * 8, 0)]:
			for k: int in 8:
				var sum: float = 0.0
				for i: int in step:
					var j: int = start + k * step + i
					if j < mono.size():
						sum += mono[j] * mono[j]
				line.append("%.2f:%d" % [(start + k * step) / rate, int(sqrt(sum / step) * 1000.0)])
		var last_loud: int = mono.size() - 1
		while last_loud > 0 and absf(mono[last_loud]) < 0.01:
			last_loud -= 1
		var first_loud: int = 0
		while first_loud < mono.size() - 1 and absf(mono[first_loud]) < 0.01:
			first_loud += 1
		print("%s (%.2f s, %d frames) sound %.2f..%.2f s  t:rms  %s" % [path.get_file(), stream.get_length(), mono.size(),
				first_loud / rate, last_loud / rate, " ".join(line)])
		return
	var at: int = 0
	while at + WINDOW * 2 <= mono.size():
		var rms: float = 0.0
		for i: int in WINDOW:
			rms += mono[at + i] * mono[at + i]
		rms = sqrt(rms / WINDOW)
		var hz: float = _pitch(mono, at, rate) if rms > 0.01 else 0.0
		line.append("%.2f:%d/%d" % [at / rate, int(hz), int(rms * 1000.0)])
		at += WINDOW
	print("%s (%.2f s)  t:hz/rms  %s" % [path.get_file(), stream.get_length(), " ".join(line)])

func _pitch(mono: PackedFloat32Array, at: int, rate: float) -> float:
	var best_lag: int = 0
	var best: float = 0.0
	var min_lag: int = int(rate / MAX_HZ)
	var max_lag: int = int(rate / MIN_HZ)
	var energy: float = 0.0
	for i: int in WINDOW:
		energy += mono[at + i] * mono[at + i]
	if energy <= 0.0:
		return 0.0
	for lag: int in range(min_lag, max_lag):
		var sum: float = 0.0
		for i: int in WINDOW:
			sum += mono[at + i] * mono[at + i + lag]
		if sum > best:
			best = sum
			best_lag = lag
	# A weak peak is noise or a chord, not a note.
	if best_lag == 0 or best / energy < 0.3:
		return 0.0
	return rate / best_lag
