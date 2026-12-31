class_name Synth
## Every sound and both music layers, computed from scratch. Pure functions, safe in a worker thread.

const SR := 32000       # effects
const SR_LOW := 22050   # ambience and music

const BEAT := 0.625     # 96 bpm
const BARS := 32        # 80 s

# chord -> [bass note, three tones]
const CHORDS := {"D": [38, [62, 66, 69]], "Bm": [35, [62, 66, 71]], "G": [43, [62, 67, 71]], "A": [45, [61, 64, 69]],
	"F#m": [42, [61, 66, 69]], "Em": [40, [64, 67, 71]]}
const PART_A := ["D", "Bm", "G", "A", "D", "Bm", "G", "A"]
const PART_B := ["G", "A", "F#m", "Bm", "G", "Em", "A", "A"]
# eighth notes per bar, 0 rests
const TUNE_A := [[74, 0, 0, 69, 0, 74, 76, 0], [78, 0, 76, 0, 74, 0, 71, 0], [71, 0, 74, 0, 79, 0, 78, 76], [76, 0, 0, 73, 0, 69, 0, 0],
	[74, 0, 0, 69, 0, 74, 76, 0], [78, 0, 81, 0, 78, 0, 74, 0], [79, 78, 0, 74, 0, 76, 0, 71], [73, 0, 76, 0, 69, 0, 0, 0]]
const TUNE_B := [[71, 0, 0, 0, 74, 0, 71, 0], [73, 0, 0, 0, 76, 0, 73, 0], [69, 0, 73, 0, 78, 0, 0, 76], [74, 0, 0, 0, 0, 71, 73, 74],
	[79, 0, 0, 78, 0, 74, 0, 0], [76, 0, 0, 74, 0, 71, 0, 0], [73, 0, 76, 0, 81, 0, 79, 0], [76, 0, 73, 0, 69, 0, 0, 0]]

const EFFECTS := ["rattler", "horn", "glass", "swing", "weapon", "reload", "reload_end", "dry", "hit_body", "hit_head",
	"hit_armor", "kill", "hurt", "imp_ground", "imp_prop", "imp_piece", "chop", "build", "break", "pick_weapon",
	"pick_armor", "pick_health", "pick_timber", "jump", "splash", "step_ground", "step_sand", "step_wood", "step_rock",
	"step_water", "strain", "plop", "egg_grab", "egg_kick", "egg_crack", "egg_break", "hatch", "squash", "trigger", "blast", "alarm", "extinct", "tide_horn", "out", "win", "lose", "ui_hover", "ui_click", "ui_back"]
const VOICES := ["v_hop", "v_hurt_a", "v_hurt_b", "v_hurt_c", "v_out", "v_laid", "v_kick", "v_grin", "v_angry", "v_win", "v_talk_a", "v_talk_b", "v_talk_c", "v_cheep"]
const AMBIENT := ["surf", "wind", "gull_a", "gull_b"]

## ---- basic pieces ----
## Names of all sounds, in assets/sounds after tools/bake_sounds.gd has run.
static func all() -> Array:
	return ["ui_hover", "ui_click", "ui_back"] + EFFECTS + VOICES + AMBIENT + ["music_calm", "music_tense"]

static func sound(name: String) -> AudioStreamWAV:
	if name.begins_with("music_"):
		return music(name == "music_tense")
	if VOICES.has(name):
		return voice(name)
	return ambient(name) if AMBIENT.has(name) else effect(name)

static func buf(sec: float, sr := SR) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(sec * sr))
	return b

## A tone gliding from f0 to f1. harm > 0 adds overtones, curve shapes the fall of the envelope.
static func tone(b: PackedFloat32Array, at: float, dur: float, f0: float, f1: float, amp: float, curve := 2.0, harm := 0.0, attack := 0.002, sr := SR) -> void:
	var start := int(at * sr)
	var n := mini(int(dur * sr), b.size() - start)
	var ph := 0.0
	var f := f0
	var step := pow(f1 / f0, 1.0 / maxf(dur * sr, 1.0))
	var rise := maxf(attack * sr, 1.0)
	for i in n:
		ph += TAU * f / sr
		f *= step
		var e := minf(i / rise, 1.0) * pow(1.0 - float(i) / n, curve)
		var s := sin(ph)
		if harm > 0.0:
			s += harm * (0.5 * sin(ph * 2.0) + 0.33 * sin(ph * 3.0) + 0.25 * sin(ph * 4.0))
		b[start + i] += s * e * amp

## Filtered noise. Low pass glides from lp0 to lp1 Hz, everything under hp Hz is removed.
static func noise(b: PackedFloat32Array, at: float, dur: float, amp: float, lp0: float, lp1: float, hp := 0.0, curve := 2.0, attack := 0.001, seed_no := 1, sr := SR) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_no * 977 + int(lp0)
	var start := int(at * sr)
	var n := mini(int(dur * sr), b.size() - start)
	var a := 1.0 - exp(-TAU * lp0 / sr)
	var step := pow((1.0 - exp(-TAU * lp1 / sr)) / a, 1.0 / maxf(n, 1.0))
	var h := 1.0 - exp(-TAU * hp / sr)
	var l1 := 0.0
	var l2 := 0.0
	var low := 0.0
	var rise := maxf(attack * sr, 1.0)
	# make up for what the low pass takes away
	var gain := amp * clampf(sqrt(sr / (2.5 * sqrt(lp0 * lp1))), 1.0, 5.0)
	for i in n:
		l1 += a * (r.randf_range(-1.0, 1.0) - l1)
		l2 += a * (l1 - l2)
		a *= step
		var s := l2
		if hp > 0.0:
			low += h * (s - low)
			s -= low
		b[start + i] += s * gain * minf(i / rise, 1.0) * pow(1.0 - float(i) / n, curve)

## Bell, wood or brass: partials as [ratio, amplitude], higher ones die sooner.
static func ring(b: PackedFloat32Array, at: float, dur: float, f: float, amp: float, partials: Array, curve := 2.5, sr := SR) -> void:
	for p in partials:
		var freq: float = f * p[0]
		if freq < sr * 0.45:
			tone(b, at, dur / sqrt(p[0]), freq, freq, amp * p[1], curve, 0.0, 0.0015, sr)

static func knock(b: PackedFloat32Array, at: float, f: float, amp: float, seed_no := 1) -> void:
	ring(b, at, 0.11, f, amp, [[1.0, 1.0], [2.32, 0.5], [4.1, 0.2]], 3.0)
	noise(b, at, 0.018, amp * 0.55, 5200, 2000, 500, 1.0, 0.0005, seed_no)

## Soft limit, then bring the peak to a fixed level; a short fade keeps the end free of clicks.
static func master(b: PackedFloat32Array, peak: float, drive := 1.0, fade := 0.006, sr := SR) -> PackedFloat32Array:
	var top := 0.0001
	for i in b.size():
		top = maxf(top, absf(b[i]))
	var g := drive / top
	var norm := peak / tanh(drive)
	var tail := int(fade * sr)
	var n := b.size()
	for i in n:
		var s := tanh(b[i] * g) * norm
		if n - i < tail:
			s *= float(n - i) / tail
		b[i] = s
	return b

static func wav(left: PackedFloat32Array, sr := SR, loop := false, right := PackedFloat32Array()) -> AudioStreamWAV:
	var stereo := right.size() == left.size()
	var ch := 2 if stereo else 1
	var data := PackedByteArray()
	data.resize(left.size() * 2 * ch)
	for i in left.size():
		data.encode_s16(i * 2 * ch, int(clampf(left[i], -1.0, 1.0) * 32000.0))
		if stereo:
			data.encode_s16(i * 4 + 2, int(clampf(right[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.stereo = stereo
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = left.size()
	return w

## ---- effects ----
static func effect(name: String) -> AudioStreamWAV:
	var b: PackedFloat32Array
	var peak := 0.8
	var drive := 1.4
	match name:
		"rattler":
			b = buf(0.24)
			noise(b, 0, 0.022, 1.5, 9000, 5000, 1500, 1.0)
			tone(b, 0, 0.085, 260, 85, 0.9, 1.6, 0.5)
			noise(b, 0.004, 0.23, 0.42, 2600, 500, 120, 2.6, 0.003, 2)
			drive = 2.0
			peak = 0.72
		"horn":
			b = buf(0.85)
			noise(b, 0, 0.04, 1.0, 8000, 3000, 300, 1.0)
			tone(b, 0, 0.3, 140, 38, 1.0, 1.4, 0.35)
			noise(b, 0, 0.34, 0.8, 1600, 250, 0, 2.0, 0.002, 3)
			ring(b, 0.01, 0.55, 172, 0.22, [[1.0, 1.0], [1.5, 0.6], [2.76, 0.35]])
			noise(b, 0.08, 0.75, 0.3, 700, 140, 0, 1.8, 0.05, 4)
			drive = 2.4
			peak = 0.9
		"glass":
			b = buf(1.0)
			noise(b, 0, 0.014, 1.0, 12000, 9000, 3500, 0.8)
			tone(b, 0, 0.16, 620, 70, 0.9, 1.5, 0.4)
			noise(b, 0, 0.12, 0.6, 5000, 1200, 200, 2.0, 0.001, 5)
			ring(b, 0.012, 0.85, 1180, 0.2, [[1.0, 1.0], [1.79, 0.55], [2.67, 0.3]], 2.2)
			noise(b, 0.07, 0.9, 0.28, 2200, 250, 80, 2.2, 0.03, 6)
			drive = 1.8
			peak = 0.88
		"trigger":
			b = buf(0.16)
			knock(b, 0.0, 760, 0.7, 70)
			ring(b, 0.045, 0.1, 1760, 0.4, [[1.0, 1.0], [2.0, 0.3]])
			peak = 0.5
		"blast":
			b = buf(1.5)
			noise(b, 0, 0.05, 1.2, 9000, 3000, 200, 1.0)
			tone(b, 0, 0.55, 120, 28, 1.3, 1.3, 0.4)
			noise(b, 0, 0.5, 1.0, 1500, 160, 0, 1.8, 0.002, 71)
			noise(b, 0.1, 1.35, 0.4, 600, 90, 0, 1.8, 0.06, 72)
			drive = 2.8
			peak = 0.95
		"swing":
			b = buf(0.24)
			noise(b, 0, 0.23, 0.9, 500, 3200, 350, 1.6, 0.09, 7)
			tone(b, 0, 0.2, 190, 320, 0.12, 1.5, 0.0, 0.08)
			peak = 0.45
		"weapon":
			b = buf(0.22)
			knock(b, 0.0, 520, 0.6, 8)
			ring(b, 0.09, 0.12, 900, 0.5, [[1.0, 1.0], [2.4, 0.5]])
			noise(b, 0.09, 0.02, 0.7, 7000, 3000, 900, 1.0, 0.0005, 9)
			peak = 0.5
		"reload":
			b = buf(0.3)
			knock(b, 0.0, 640, 0.6, 10)
			noise(b, 0.07, 0.15, 0.35, 2500, 5500, 900, 0.6, 0.05, 11)
			knock(b, 0.21, 380, 0.4, 12)
			peak = 0.5
		"reload_end":
			b = buf(0.2)
			knock(b, 0.0, 430, 0.8, 13)
			ring(b, 0.055, 0.14, 1250, 0.5, [[1.0, 1.0], [1.52, 0.6]])
			noise(b, 0.055, 0.018, 0.8, 8000, 4000, 1200, 1.0, 0.0005, 14)
			peak = 0.55
		"dry":
			b = buf(0.09)
			noise(b, 0, 0.012, 1.0, 6000, 3000, 1400, 1.0, 0.0003, 15)
			ring(b, 0.0, 0.06, 1500, 0.35, [[1.0, 1.0], [2.1, 0.4]])
			peak = 0.4
		"hit_body":
			b = buf(0.14)
			tone(b, 0, 0.11, 420, 160, 1.0, 1.8, 0.3)
			noise(b, 0, 0.035, 0.6, 3200, 900, 200, 1.5, 0.0005, 16)
			peak = 0.6
		"hit_head":
			b = buf(0.45)
			tone(b, 0, 0.09, 500, 180, 0.8, 1.8, 0.3)
			ring(b, 0.0, 0.42, 1570, 0.55, [[1.0, 1.0], [1.5, 0.7], [2.52, 0.3]])
			noise(b, 0, 0.03, 0.8, 9000, 5000, 2000, 1.0, 0.0005, 17)
			peak = 0.7
		"hit_armor":
			b = buf(0.24)
			ring(b, 0.0, 0.22, 780, 0.7, [[1.0, 1.0], [1.71, 0.7], [2.93, 0.45], [4.2, 0.2]])
			noise(b, 0, 0.02, 0.7, 8000, 4000, 1500, 1.0, 0.0005, 18)
			peak = 0.6
		"kill":
			b = buf(0.5)
			ring(b, 0.0, 0.3, 880, 0.6, [[1.0, 1.0], [2.0, 0.3]])
			ring(b, 0.08, 0.42, 1319, 0.7, [[1.0, 1.0], [2.0, 0.3]])
			peak = 0.55
		"hurt":
			b = buf(0.28)
			tone(b, 0, 0.2, 210, 95, 0.9, 1.5, 0.8, 0.004)
			noise(b, 0, 0.14, 0.6, 1100, 300, 0, 1.6, 0.001, 19)
			drive = 1.8
			peak = 0.7
		"imp_ground":
			b = buf(0.2)
			tone(b, 0, 0.09, 130, 60, 0.7, 2.0)
			noise(b, 0, 0.18, 0.8, 1500, 350, 60, 2.6, 0.002, 20)
			peak = 0.55
		"imp_prop":
			b = buf(0.16)
			knock(b, 0.0, 560, 0.9, 21)
			knock(b, 0.035, 880, 0.3, 22)
			peak = 0.55
		"imp_piece":
			b = buf(0.2)
			knock(b, 0.0, 300, 0.8, 23)
			noise(b, 0, 0.17, 0.5, 2400, 600, 150, 2.4, 0.003, 24)
			peak = 0.55
		"chop":
			b = buf(0.24)
			knock(b, 0.0, 210, 1.0, 25)
			tone(b, 0, 0.09, 150, 80, 0.6, 2.0)
			noise(b, 0.005, 0.07, 0.5, 4200, 1500, 500, 2.0, 0.001, 26)
			knock(b, 0.07, 690, 0.25, 27)
			peak = 0.75
		"build":
			b = buf(0.36)
			knock(b, 0.0, 330, 0.7, 28)
			knock(b, 0.065, 250, 0.9, 29)
			tone(b, 0.065, 0.14, 120, 70, 0.7, 2.0)
			noise(b, 0, 0.2, 0.3, 900, 3000, 300, 1.4, 0.06, 30)
			ring(b, 0.085, 0.24, 660, 0.18, [[1.0, 1.0], [1.5, 0.6]])
			peak = 0.65
		"break":
			b = buf(0.9)
			tone(b, 0, 0.25, 110, 45, 0.8, 1.6, 0.3)
			noise(b, 0, 0.6, 0.6, 2600, 300, 80, 2.0, 0.002, 31)
			var r := RandomNumberGenerator.new()
			r.seed = 31
			for i in 11:
				knock(b, i * 0.045 + r.randf() * 0.05, r.randf_range(180, 700), r.randf_range(0.3, 0.8) * (1.0 - i / 14.0), 32 + i)
			drive = 1.8
			peak = 0.8
		"pick_weapon":
			b = buf(0.6)
			knock(b, 0.0, 400, 0.7, 45)
			ring(b, 0.05, 0.3, 587, 0.45, [[1.0, 1.0], [2.0, 0.4], [3.0, 0.2]])
			ring(b, 0.14, 0.45, 880, 0.55, [[1.0, 1.0], [2.0, 0.4], [3.0, 0.2]])
			peak = 0.6
		"pick_armor":
			b = buf(0.75)
			for i in 4:
				ring(b, i * 0.06, 0.5, [740.0, 988.0, 1175.0, 1480.0][i], 0.4, [[1.0, 1.0], [2.76, 0.2]], 2.0)
			noise(b, 0.0, 0.3, 0.12, 9000, 12000, 5000, 1.0, 0.12, 46)
			peak = 0.55
		"pick_health":
			b = buf(0.75)
			for i in 3:
				tone(b, i * 0.09, 0.45, [523.0, 659.0, 784.0][i], [523.0, 659.0, 784.0][i], 0.5, 2.0, 0.15, 0.025)
			peak = 0.55
		"pick_timber":
			b = buf(0.45)
			for i in 3:
				ring(b, i * 0.07, 0.25, [392.0, 494.0, 587.0][i], 0.6, [[1.0, 1.0], [3.93, 0.3]], 3.0)
				noise(b, i * 0.07, 0.012, 0.4, 5000, 2000, 600, 1.0, 0.0005, 47 + i)
			peak = 0.6
		"strain": # two pressed croaks, the second one higher
			b = buf(1.9)
			call_out(b, 0.05, 0.75, [150, 165, 180, 170], [[450, 520], [1000, 1150]], 0.8, 0.75, 0.15, 90)
			call_out(b, 0.95, 0.92, [170, 200, 250, 330], [[480, 700], [1050, 1700]], 1.0, 0.65, 0.2, 91)
			drive = 1.8
			peak = 0.6
		"plop":
			b = buf(0.5)
			tone(b, 0.0, 0.07, 700, 190, 0.8, 0.8)
			tone(b, 0.05, 0.2, 170, 620, 1.0, 1.6, 0.1, 0.004)
			knock(b, 0.24, 380, 0.35, 60)
			peak = 0.9
		"egg_grab":
			b = buf(0.2)
			tone(b, 0, 0.12, 300, 520, 0.7, 1.5, 0.1, 0.01)
			knock(b, 0.05, 520, 0.4, 61)
			peak = 0.45
		"egg_kick":
			b = buf(0.22)
			tone(b, 0, 0.14, 330, 130, 1.0, 1.8, 0.2)
			knock(b, 0.0, 700, 0.6, 62)
			peak = 0.75
		"egg_crack":
			b = buf(0.18)
			for i in 4:
				noise(b, i * 0.02, 0.018, 0.9 - i * 0.15, 9000, 4000, 1800, 1.0, 0.0005, 63 + i)
			knock(b, 0.0, 900, 0.4, 67)
			peak = 0.6
		"egg_break":
			b = buf(0.55)
			for i in 9:
				noise(b, i * 0.022, 0.025, 0.9 - i * 0.07, 8500, 3500, 1400, 1.0, 0.0005, 70 + i)
			noise(b, 0.08, 0.4, 0.7, 1400, 300, 80, 2.0, 0.02, 80)
			tone(b, 0.08, 0.2, 240, 90, 0.6, 1.8)
			peak = 0.75
		"hatch": # shell, then two cheeps
			b = buf(0.85)
			for i in 6:
				noise(b, i * 0.035, 0.022, 0.6, 9000, 4500, 1800, 1.0, 0.0005, 81 + i)
			for t in [0.3, 0.52]:
				tone(b, t, 0.09, 1900, 3100, 0.8, 0.8, 0.15, 0.008)
				tone(b, t + 0.08, 0.1, 3100, 2100, 0.7, 1.2, 0.15, 0.004)
			peak = 0.65
		"squash":
			b = buf(0.4)
			tone(b, 0, 0.16, 2600, 700, 0.8, 1.0, 0.2, 0.003)
			noise(b, 0.1, 0.22, 0.8, 1200, 300, 60, 1.8, 0.004, 88)
			tone(b, 0.1, 0.16, 150, 60, 0.8, 1.6)
			peak = 0.75
		"alarm":
			b = buf(0.5)
			for t in [0.0, 0.16, 0.32]:
				tone(b, t, 0.12, 880, 740, 0.7, 1.2, 0.5, 0.004)
			peak = 0.5
		"extinct": # three falling notes, dry
			b = buf(1.4)
			for i in 3:
				tone(b, i * 0.3, 0.32 + 0.35 * int(i == 2), [294.0, 262.0, 196.0][i], [290.0, 256.0, 180.0][i], 0.7, 1.4, 0.7, 0.012)
			peak = 0.55
		"jump":
			b = buf(0.16)
			tone(b, 0, 0.13, 150, 330, 0.6, 1.5, 0.0, 0.02)
			noise(b, 0, 0.12, 0.3, 900, 2500, 200, 1.4, 0.03, 50)
			peak = 0.35
		"splash":
			b = buf(0.8)
			noise(b, 0, 0.7, 0.9, 5500, 600, 250, 2.2, 0.01, 51)
			tone(b, 0, 0.14, 180, 70, 0.5, 2.0)
			var r := RandomNumberGenerator.new()
			r.seed = 52
			for i in 9:
				var f := r.randf_range(350, 900)
				tone(b, 0.08 + i * 0.05 + r.randf() * 0.04, 0.055, f, f * 1.9, r.randf_range(0.08, 0.2), 1.5, 0.0, 0.008)
			peak = 0.65
		"step_ground":
			b = buf(0.12)
			tone(b, 0, 0.06, 110, 65, 0.6, 2.0)
			noise(b, 0, 0.11, 0.5, 1900, 700, 150, 2.6, 0.006, 53)
			peak = 0.4
		"step_sand":
			b = buf(0.15)
			noise(b, 0, 0.14, 0.8, 5000, 2200, 900, 2.0, 0.02, 54)
			tone(b, 0, 0.05, 90, 60, 0.3, 2.0)
			peak = 0.32
		"step_wood":
			b = buf(0.13)
			knock(b, 0.0, 190, 0.9, 55)
			tone(b, 0, 0.1, 95, 75, 0.5, 2.0)
			peak = 0.45
		"step_rock":
			b = buf(0.09)
			noise(b, 0, 0.05, 0.8, 6500, 2500, 800, 2.0, 0.001, 56)
			ring(b, 0.0, 0.05, 420, 0.4, [[1.0, 1.0], [2.7, 0.4]])
			peak = 0.38
		"step_water":
			b = buf(0.28)
			noise(b, 0, 0.26, 0.8, 3500, 800, 300, 2.0, 0.02, 57)
			tone(b, 0.04, 0.07, 420, 780, 0.2, 1.5, 0.0, 0.01)
			peak = 0.4
		"tide_horn":
			# two long blows of a ship's horn
			b = buf(3.2)
			for blow in [[0.0, 1.15], [1.35, 1.8]]:
				for f in [[110.0, 0.55], [110.7, 0.4], [164.8, 0.3]]:
					var part := buf(blow[1])
					tone(part, 0, blow[1], f[0] * 0.97, f[0], f[1], 0.35, 0.9, 0.12)
					tone(part, 0, blow[1], f[0] * 2.0, f[0] * 2.0, f[1] * 0.3, 0.35, 0.8, 0.2)
					var at := int(blow[0] * SR)
					for i in part.size():
						b[at + i] += part[i]
				noise(b, blow[0], blow[1], 0.05, 600, 600, 100, 0.5, 0.2, 58)
			drive = 1.3
			peak = 0.65
		"out":
			b = buf(1.3)
			tone(b, 0, 0.35, 190, 45, 0.9, 1.5, 0.3)
			noise(b, 0, 0.07, 0.8, 10000, 6000, 2000, 1.0, 0.001, 59)
			var r := RandomNumberGenerator.new()
			r.seed = 60
			for i in 14: # falling glass
				ring(b, 0.02 + i * 0.028 + r.randf() * 0.03, 0.3, r.randf_range(1400, 4200), 0.2 * (1.0 - i / 18.0), [[1.0, 1.0], [1.61, 0.4]])
			tone(b, 0.1, 1.1, 880, 220, 0.18, 1.4, 0.2, 0.08)
			noise(b, 0.05, 1.2, 0.25, 1800, 200, 0, 2.0, 0.05, 61)
			drive = 1.6
			peak = 0.8
		"win":
			b = buf(2.2)
			var notes := [[0.0, 62], [0.14, 66], [0.28, 69], [0.42, 74], [0.75, 71], [0.92, 74]]
			for n in notes:
				ring(b, n[0], 0.7, hz(n[1] + 12), 0.4, [[1.0, 1.0], [3.93, 0.25], [2.0, 0.3]])
			for m in [62, 66, 69, 74]:
				tone(b, 0.92, 1.25, hz(m), hz(m), 0.2, 1.6, 0.5, 0.03)
			tone(b, 0.92, 0.9, hz(38), hz(38), 0.5, 1.8, 0.3, 0.02)
			peak = 0.75
		"lose":
			b = buf(1.9)
			for n in [[0.0, 69, 0.4], [0.3, 65, 0.4], [0.62, 62, 1.25]]:
				tone(b, n[0], n[2], hz(n[1]), hz(n[1]) * 0.99, 0.5, 1.8, 0.4, 0.02)
			tone(b, 0.62, 1.2, hz(38), hz(37), 0.5, 1.5, 0.2, 0.05)
			peak = 0.6
		"ui_hover":
			b = buf(0.05)
			tone(b, 0, 0.045, 1100, 1250, 0.6, 2.0, 0.0, 0.004)
			peak = 0.22
		"ui_click":
			b = buf(0.12)
			ring(b, 0.0, 0.11, 660, 0.7, [[1.0, 1.0], [3.93, 0.25]], 3.0)
			noise(b, 0, 0.008, 0.4, 6000, 3000, 900, 1.0, 0.0005, 62)
			peak = 0.45
		"ui_back":
			b = buf(0.12)
			ring(b, 0.0, 0.11, 440, 0.7, [[1.0, 1.0], [3.93, 0.2]], 3.0)
			peak = 0.4
		_:
			b = buf(0.05)
	return wav(master(b, peak, drive))

## ---- voices of the dodos ----
## One syllable: a rough buzz through a throat (two resonances that glide, [from, to] in Hz each).
## pitch: Hz at evenly spaced moments. rough 0-1 makes it croak, breath adds hiss.
static func call_out(b: PackedFloat32Array, at: float, dur: float, pitch: Array, throat: Array, amp: float, rough := 0.3, breath := 0.1, seed_no := 1) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_no
	var start := int(at * SR)
	var n := mini(int(dur * SR), b.size() - start)
	var ph := 0.0
	var growl := 0.0
	var wobble := 0.0
	var lo := [0.0, 0.0]
	var mid := [0.0, 0.0]
	var last := 0.0
	for i in n:
		var t := float(i) / n
		if i % 96 == 0:
			wobble = lerpf(wobble, r.randf_range(-1.0, 1.0), 0.35)
		var k := t * (pitch.size() - 1)
		var a := mini(int(k), pitch.size() - 2)
		var f: float = lerpf(pitch[a], pitch[a + 1], smoothstep(0.0, 1.0, k - a)) * (1.0 + wobble * (0.02 + 0.05 * rough))
		ph = fposmod(ph + f / SR, 1.0)
		growl = fposmod(growl + (f * 0.25 + 11.0) / SR, 1.0)
		# a soft pulse: opens slowly, shuts fast
		var s := (ph / 0.7 if ph < 0.7 else (1.0 - ph) / 0.3) * 2.0 - 1.0
		var buzz := (s - last) * SR / (f * 9.0) + s * 0.4
		last = s
		buzz *= 1.0 - rough * 0.75 * (0.5 + 0.5 * sin(TAU * growl))
		buzz += r.randf_range(-1.0, 1.0) * breath
		var sum := buzz * 0.12
		for q in 2:
			var w := 2.0 * sin(PI * lerpf(throat[q][0], throat[q][1], t) / SR)
			lo[q] += w * mid[q]
			mid[q] += w * (buzz - lo[q] - mid[q] * (0.22 if q == 0 else 0.16))
			sum += mid[q] * (0.5 if q == 0 else 0.32)
		b[start + i] += sum * amp * minf(t * dur / 0.012, 1.0) * minf((1.0 - t) * dur / 0.05, 1.0) * (1.0 - 0.35 * t)

static func voice(name: String) -> AudioStreamWAV:
	var b: PackedFloat32Array
	var peak := 0.7
	match name:
		"v_hop":
			b = buf(0.17)
			call_out(b, 0.0, 0.16, [260, 380, 420], [[480, 700], [1200, 1500]], 1.0, 0.15, 0.15, 101)
			peak = 0.5
		"v_hurt_a": # "bwak"
			b = buf(0.3)
			call_out(b, 0.0, 0.29, [330, 620, 540, 300], [[600, 1150], [1500, 2300]], 1.0, 0.45, 0.25, 102)
		"v_hurt_b": # "ack-ack"
			b = buf(0.34)
			call_out(b, 0.0, 0.13, [480, 560, 420], [[900, 1100], [1900, 2200]], 0.9, 0.35, 0.25, 103)
			call_out(b, 0.15, 0.18, [520, 610, 360], [[950, 1000], [2000, 1900]], 1.0, 0.45, 0.25, 104)
		"v_hurt_c": # "oomp"
			b = buf(0.26)
			call_out(b, 0.0, 0.25, [360, 300, 190], [[700, 380], [1300, 800]], 1.0, 0.5, 0.2, 105)
		"v_out": # a long squawk that runs out of breath
			b = buf(1.25)
			call_out(b, 0.0, 0.3, [420, 760, 700], [[700, 1200], [1700, 2500]], 1.0, 0.4, 0.3, 106)
			call_out(b, 0.29, 0.94, [690, 560, 380, 260, 150], [[1150, 420], [2300, 850]], 0.9, 0.6, 0.35, 107)
			peak = 0.8
		"v_laid": # "bok bok bo-gaak"
			b = buf(1.15)
			call_out(b, 0.0, 0.1, [260, 300, 240], [[520, 620], [1100, 1200]], 0.7, 0.2, 0.1, 108)
			call_out(b, 0.19, 0.1, [270, 310, 250], [[520, 620], [1100, 1200]], 0.75, 0.2, 0.1, 109)
			call_out(b, 0.4, 0.12, [280, 330, 340], [[500, 650], [1050, 1300]], 0.8, 0.2, 0.1, 110)
			call_out(b, 0.52, 0.58, [420, 640, 620, 560, 380], [[800, 1100], [1700, 2100]], 1.0, 0.35, 0.2, 111)
		"v_kick": # a short honk
			b = buf(0.24)
			call_out(b, 0.0, 0.23, [240, 330, 270], [[620, 800], [1300, 1250]], 1.0, 0.3, 0.1, 112)
			peak = 0.6
		"v_grin": # low and pleased, five short ones
			b = buf(0.85)
			for i in 5:
				call_out(b, i * 0.155, 0.1, [235 - i * 8, 280 - i * 10, 210 - i * 8], [[560, 680], [1250, 1350]], 0.9 - i * 0.08, 0.3, 0.25, 113 + i)
			peak = 0.6
		"v_angry": # scolding, faster and faster
			b = buf(1.05)
			var at := 0.0
			for i in 6:
				var dur := 0.2 - i * 0.018
				call_out(b, at, dur, [380 + i * 25, 560 + i * 30, 420 + i * 20], [[800, 1150], [1800, 2300]], 0.8 + i * 0.04, 0.5, 0.25, 120 + i)
				at += dur + 0.02
			peak = 0.75
		"v_win": # "doo-doo-doooh", rising
			b = buf(1.7)
			call_out(b, 0.0, 0.22, [290, 300, 290], [[400, 480], [900, 950]], 0.8, 0.1, 0.08, 130)
			call_out(b, 0.27, 0.22, [365, 375, 365], [[430, 520], [950, 1000]], 0.9, 0.1, 0.08, 131)
			call_out(b, 0.55, 1.1, [430, 455, 590, 580, 585, 400], [[450, 900], [950, 1700]], 1.0, 0.2, 0.12, 132)
		"v_talk_a": # "doo-doh"
			b = buf(0.62)
			call_out(b, 0.0, 0.2, [230, 260, 250], [[330, 400], [850, 800]], 0.9, 0.12, 0.08, 140)
			call_out(b, 0.25, 0.35, [205, 200, 170], [[520, 470], [950, 850]], 1.0, 0.15, 0.08, 141)
			peak = 0.5
		"v_talk_b": # "mrrr-bok?"
			b = buf(0.6)
			call_out(b, 0.0, 0.33, [165, 170, 190], [[320, 420], [800, 900]], 0.8, 0.8, 0.08, 142)
			call_out(b, 0.38, 0.14, [250, 330, 390], [[500, 680], [1100, 1350]], 0.9, 0.2, 0.1, 143)
			peak = 0.5
		"v_talk_c": # three low clucks
			b = buf(0.6)
			for i in 3:
				call_out(b, i * 0.19, 0.1, [225 + i * 12, 265 + i * 12, 200], [[480, 600], [1050, 1150]], 0.8, 0.25, 0.1, 144 + i)
			peak = 0.45
		_: # "v_cheep": two, for chicks
			b = buf(0.34)
			for t in [0.0, 0.17]:
				tone(b, t, 0.07, 1500, 2300, 0.7, 0.7, 0.2, 0.008)
				tone(b, t + 0.06, 0.08, 2300, 1500, 0.6, 1.2, 0.2, 0.004)
			peak = 0.45
	return wav(master(b, peak, 1.3))

## ---- ambience ----
static func ambient(name: String) -> AudioStreamWAV:
	match name:
		"surf":
			return _bed(12.0, 61)
		"wind":
			return _bed(10.0, 62, true)
		"gull_a":
			return _gull([[0.0, 0.34, 1500.0], [0.42, 0.28, 1420.0], [0.76, 0.42, 1300.0]], 63)
		_:
			return _gull([[0.0, 0.5, 1180.0], [0.6, 0.22, 1350.0]], 64)

## Looping noise. Swells repeat a whole number of times and the noise is cross-faded into itself.
static func _bed(sec: float, seed_no: int, wind := false) -> AudioStreamWAV:
	var sr := SR_LOW
	var n := int(sec * sr)
	var cross := int(0.6 * sr)
	var r := RandomNumberGenerator.new()
	r.seed = seed_no
	var b := PackedFloat32Array()
	b.resize(n + cross)
	var low := 0.0
	var mid := 0.0
	var mid2 := 0.0
	var hiss_low := 0.0
	var a := 0.0
	var swell := 0.0
	var foam := 0.0
	for i in n + cross:
		var t := float(i % n) / n
		var x := r.randf_range(-1.0, 1.0)
		if i % 64 == 0:
			if wind:
				swell = 0.6 + 0.25 * sin(TAU * 2.0 * t) + 0.15 * sin(TAU * 5.0 * t + 1.7)
				a = 1.0 - exp(-TAU * (260.0 + 330.0 * swell * swell) / sr)
			else:
				# three breakers per loop, each rising slowly and washing out
				var p := fposmod(t * 3.0 + 0.12 * sin(TAU * t), 1.0)
				swell = 0.3 + 0.7 * smoothstep(0.0, 0.35, p) * (1.0 - smoothstep(0.35, 1.0, p))
				foam = smoothstep(0.25, 0.45, p) * (1.0 - smoothstep(0.45, 0.95, p))
				a = 1.0 - exp(-TAU * (320.0 + 900.0 * swell) / sr)
		mid += a * (x - mid)
		mid2 += a * (mid - mid2)
		low += 0.02 * (mid2 - low)
		if wind:
			b[i] = (mid2 - low) * swell
		else:
			hiss_low += 0.45 * (x - hiss_low)
			b[i] = mid2 * swell + (x - hiss_low) * foam * 0.09
	for i in cross:
		var f := float(i) / cross
		b[i] = b[i] * sqrt(f) + b[n + i] * sqrt(1.0 - f)
	b.resize(n)
	return wav(master(b, 0.6, 1.0, 0.0, sr), sr, true)

static func _gull(calls: Array, seed_no: int) -> AudioStreamWAV:
	var b := buf(1.3)
	for c in calls:
		var at := int(c[0] * SR)
		var n := int(c[1] * SR)
		var ph := 0.0
		for i in n:
			var t := float(i) / n
			# quick rise, long nasal fall with a slight tremble
			var f: float = c[2] * (0.8 + 0.3 * smoothstep(0.0, 0.18, t) - 0.3 * smoothstep(0.25, 1.0, t)) * (1.0 + 0.025 * sin(t * 90.0 + seed_no))
			ph += TAU * f / SR
			b[at + i] += (sin(ph) * 0.6 + sin(ph * 2.0) * 0.45 + sin(ph * 3.0) * 0.2) * smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.55, 1.0, t))
	return wav(master(b, 0.5, 1.2))

## ---- music ----
static func hz(midi: int) -> float:
	return 440.0 * pow(2.0, (midi - 69) / 12.0)

static func _note(cache: Dictionary, inst: String, midi: int) -> PackedFloat32Array:
	var key := inst + str(midi)
	if cache.has(key):
		return cache[key]
	var sr := SR_LOW
	var f := hz(midi)
	var b: PackedFloat32Array
	match inst:
		"marimba":
			b = buf(0.8, sr)
			ring(b, 0, 0.8, f, 1.0, [[1.0, 1.0], [3.93, 0.28], [9.2, 0.07]], 3.0, sr)
			noise(b, 0, 0.012, 0.18, 2500, 900, 300, 1.0, 0.001, midi, sr)
		"kalimba":
			b = buf(1.3, sr)
			tone(b, 0, 1.3, f, f, 1.0, 3.0, 0.0, 0.003, sr)
			tone(b, 0, 0.7, f * 2.0, f * 2.0, 0.18, 3.0, 0.0, 0.003, sr)
			tone(b, 0, 0.16, f * 5.43, f * 5.43, 0.16, 2.0, 0.0, 0.001, sr)
		"bass":
			b = buf(0.6, sr)
			tone(b, 0, 0.6, f, f, 1.0, 1.6, 0.0, 0.008, sr)
			tone(b, 0, 0.3, f * 2.0, f * 2.0, 0.35, 2.0, 0.0, 0.006, sr)
		"pulse": # tense layer: short and dry
			b = buf(0.24, sr)
			tone(b, 0, 0.24, f, f, 1.0, 2.0, 0.55, 0.005, sr)
		"pad":
			b = buf(BEAT * 4.6, sr)
			for d in [0.997, 1.003]:
				tone(b, 0, BEAT * 4.6, f * d, f * d, 0.5, 0.8, 0.12, 0.6, sr)
		"doum":
			b = buf(0.3, sr)
			tone(b, 0, 0.28, 120, 55, 1.0, 2.0, 0.0, 0.002, sr)
			noise(b, 0, 0.02, 0.25, 1800, 600, 0, 1.0, 0.001, 1, sr)
		"tek":
			b = buf(0.12, sr)
			noise(b, 0, 0.07, 0.8, 5000, 2500, 900, 2.0, 0.001, 2, sr)
			tone(b, 0, 0.08, 420, 330, 0.4, 2.5, 0.0, 0.001, sr)
		_: # shaker
			b = buf(0.09, sr)
			noise(b, 0, 0.085, 0.7, 9000, 7000, 4000, 2.0, 0.018, 3, sr)
	cache[key] = b
	return b

## Adds a cached note; what runs past the end wraps to the start, which makes the loop seamless.
static func _put(mix: Array, cache: Dictionary, inst: String, midi: int, beat: float, amp: float, pan := 0.0) -> void:
	var src := _note(cache, inst, midi)
	var l: PackedFloat32Array = mix[0]
	var r: PackedFloat32Array = mix[1]
	var total := l.size()
	var start := posmod(int(beat * BEAT * SR_LOW), total)
	var al := amp * minf(1.0, 1.0 - pan)
	var ar := amp * minf(1.0, 1.0 + pan)
	var first := mini(src.size(), total - start)
	for i in first:
		l[start + i] += src[i] * al
		r[start + i] += src[i] * ar
	for i in range(first, src.size()):
		l[i - first] += src[i] * al
		r[i - first] += src[i] * ar
	mix[0] = l
	mix[1] = r

static func music(tense: bool) -> AudioStreamWAV:
	var total := int(BARS * 4 * BEAT * SR_LOW)
	var l := PackedFloat32Array()
	l.resize(total)
	var mix := [l, l.duplicate()]
	l = PackedFloat32Array()
	var cache := {}
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for bar in BARS:
		var section := bar / 8        # A B A' B'
		var in_bar := bar % 8
		var chord: Array = CHORDS[(PART_A if section % 2 == 0 else PART_B)[in_bar]]
		var root: int = chord[0]
		var tones: Array = chord[1]
		var at := bar * 4.0
		if tense:
			_put(mix, cache, "pad", root + 12, at, 0.2, -0.3)
			_put(mix, cache, "pad", tones[1] - 12, at, 0.13, 0.3)
			for hit in [0.0, 0.5, 2.0, 2.5]:
				_put(mix, cache, "doum", 0, at + hit, 0.45 if fmod(hit, 2.0) == 0.0 else 0.26)
			for i in 8:
				_put(mix, cache, "pulse", root + (24 if i % 4 == 2 else 12), at + i * 0.5, 0.26 if i % 2 == 0 else 0.16)
			if in_bar % 2 == 1:
				for i in 4:
					_put(mix, cache, "kalimba", tones[[2, 1, 0, 1][i]] + 12, at + 2.0 + i * 0.5, 0.13, 0.4)
			continue
		# broken chords underneath
		for i in 8:
			var t: int = tones[[0, 1, 2, 1, 0, 2, 1, 2][i]]
			_put(mix, cache, "marimba", t - (12 if i % 4 == 0 else 0), at + i * 0.5 + r.randf() * 0.012, 0.17 if i % 2 == 0 else 0.11, -0.35)
		for n in [[0.0, 0, 0.34], [1.5, 0, 0.19], [2.0, 7, 0.27], [3.5, 12, 0.17]]:
			_put(mix, cache, "bass", root + n[1], at + n[0], n[2])
		# tune: the first eight bars leave room, later rounds add an upper voice
		var tune: Array = (TUNE_A if section % 2 == 0 else TUNE_B)[in_bar]
		for i in 8:
			if tune[i] > 0:
				var when: float = at + i * 0.5 + r.randf() * 0.01
				_put(mix, cache, "marimba" if section % 2 == 0 else "kalimba", tune[i], when, 0.55 if section % 2 == 0 else 0.46, 0.15)
				if section == 2:
					_put(mix, cache, "kalimba", tune[i] + 12, when + 0.02, 0.11, 0.45)
				elif section == 3 and i % 4 == 0:
					_put(mix, cache, "marimba", tune[i] - 12, when, 0.2, -0.1)
		# hand drums
		_put(mix, cache, "doum", 0, at, 0.24)
		_put(mix, cache, "doum", 0, at + 2.5, 0.16)
		_put(mix, cache, "tek", 0, at + 1.0, 0.16, 0.25)
		_put(mix, cache, "tek", 0, at + 3.0, 0.2, 0.25)
		if in_bar == 7:
			for i in 4:
				_put(mix, cache, "tek", 0, at + 3.0 + i * 0.25, 0.08 + i * 0.04, -0.2)
		if bar >= 2:
			for i in 8:
				_put(mix, cache, "shaker", 0, at + i * 0.5, 0.11 if i % 2 == 1 else 0.055, -0.5)
	var left: PackedFloat32Array = mix[0]
	var right: PackedFloat32Array = mix[1]
	var top := 0.0001
	for i in total:
		top = maxf(top, maxf(absf(left[i]), absf(right[i])))
	var g := (0.6 if tense else 0.72) / top
	for i in total:
		left[i] *= g
		right[i] *= g
	return wav(left, SR_LOW, true, right)
