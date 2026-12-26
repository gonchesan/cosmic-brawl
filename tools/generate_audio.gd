extends SceneTree
## godot --headless --path . -s res://tools/generate_audio.gd [-- prefijo]
## Con un prefijo, por ejemplo "hit_", solo guarda los sonidos que empiezan así.
## Crea todos los .wav de res://audio. Reemplaza cualquiera por uno grabado con el mismo nombre.

const RATE := 22050
const BPM := 116.0
const BARS := 16

var _rng := RandomNumberGenerator.new()
var _only := ""


func _init() -> void:
	_rng.seed = 2024
	if not OS.get_cmdline_user_args().is_empty():
		_only = OS.get_cmdline_user_args()[0]
	_interface()
	_combat()
	_abilities()
	_jingles()
	if _only.is_empty() or _only.begins_with("music"):
		_music()
	quit()


## Una nota con barrido de tono y caída exponencial, sumada en `out`.
## wave: sine, square, saw, tri, noise o marimba.
func tone(out: PackedFloat32Array, start: float, length: float, from: float, to: float, wave: String,
		volume: float, decay := 5.0, attack := 0.004, wrap := false) -> void:
	var first := int(start * RATE)
	var count := int(length * RATE)
	var phase := 0.0
	var held := 0.0
	var size := out.size()
	for i in count:
		var index := first + i
		if index >= size:
			if not wrap:
				return
			index %= size
		var t := float(i) / count
		phase += from * pow(to / from, t) / RATE
		var turn := phase - floorf(phase)
		var value := 0.0
		match wave:
			"sine": value = sin(turn * TAU)
			"square": value = 0.6 if turn < 0.5 else -0.6
			"saw": value = (turn * 2.0 - 1.0) * 0.7
			"tri": value = 4.0 * absf(turn - 0.5) - 1.0
			"marimba": value = sin(turn * TAU) + 0.35 * sin(turn * TAU * 4.0) * exp(-t * 14.0)
			"noise":
				# Ruido filtrado: el "tono" es la frecuencia de corte.
				var cut := clampf(from * pow(to / from, t) * TAU / RATE, 0.01, 1.0)
				held += (_rng.randf_range(-1.0, 1.0) - held) * cut
				value = held * 1.5
		var envelope := minf(float(i) / RATE / attack, 1.0) * exp(-t * decay) * minf((1.0 - t) * 12.0, 1.0)
		out[index] += value * envelope * volume


func blank(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	return out


## Normaliza al pico pedido y guarda en 16 bits.
func save(sound: String, samples: PackedFloat32Array, peak := 0.7) -> void:
	if not sound.begins_with(_only):
		return
	var highest := 0.0001
	for sample in samples:
		highest = maxf(highest, absf(sample))
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(samples[i] / highest * peak * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	wav.save_to_wav("res://audio/%s.wav" % sound)


## Atajo: cada capa es [inicio, duración, desde, hasta, onda, volumen, caída].
func sfx(sound: String, seconds: float, layers: Array, peak := 0.7) -> void:
	var out := blank(seconds)
	for l: Array in layers:
		tone(out, l[0], l[1], l[2], l[3], l[4], l[5], l[6] if l.size() > 6 else 5.0)
	save(sound, out, peak)


func _interface() -> void:
	sfx("click", 0.1, [[0, 0.09, 720, 420, "marimba", 1.0, 7.0], [0, 0.02, 5000, 3000, "noise", 0.3]], 0.5)
	sfx("hover", 0.05, [[0, 0.05, 950, 1100, "sine", 1.0, 5.0]], 0.18)
	sfx("card_deal", 0.16, [[0, 0.14, 1500, 5000, "noise", 1.0, 4.0], [0.09, 0.05, 300, 200, "marimba", 0.4]], 0.4)
	sfx("card_pick_0", 0.25, [[0, 0.22, 523, 523, "marimba", 1.0]], 0.5)
	sfx("card_pick_1", 0.4, [[0, 0.25, 523, 523, "marimba", 1.0], [0.08, 0.3, 784, 784, "marimba", 1.0]], 0.55)
	sfx("card_pick_2", 0.7, [[0, 0.25, 523, 523, "marimba", 1.0], [0.07, 0.28, 784, 784, "marimba", 1.0],
		[0.14, 0.5, 1047, 1047, "marimba", 1.0], [0.14, 0.5, 2093, 2110, "sine", 0.3, 3.0]], 0.6)
	# Mejora: arpegio mayor que sube. Desventaja: tritono que baja y se arrastra.
	sfx("boon", 0.8, [[0, 0.3, 392, 392, "marimba", 1.0], [0.07, 0.3, 494, 494, "marimba", 1.0],
		[0.14, 0.3, 587, 587, "marimba", 1.0], [0.21, 0.55, 784, 784, "marimba", 1.2],
		[0.21, 0.55, 1568, 1580, "sine", 0.35, 3.0]], 0.65)
	sfx("drawback", 0.75, [[0, 0.3, 311, 294, "saw", 0.7, 3.0], [0.16, 0.55, 220, 139, "saw", 0.9, 3.0],
		[0.16, 0.5, 700, 150, "noise", 0.8, 3.0]], 0.6)
	sfx("pick_up", 0.16, [[0, 0.15, 260, 620, "sine", 1.0, 3.0]], 0.45)
	sfx("drop", 0.2, [[0, 0.18, 210, 90, "sine", 1.0, 5.0], [0, 0.06, 1800, 500, "noise", 0.6]], 0.6)
	sfx("ready", 0.6, [[0, 0.16, 392, 392, "square", 0.6, 4.0], [0.12, 0.45, 587, 587, "square", 0.7, 4.0],
		[0.12, 0.4, 294, 294, "tri", 0.8, 4.0]], 0.55)
	sfx("whoosh", 0.35, [[0, 0.33, 500, 3800, "noise", 1.0, 2.0]], 0.4)
	sfx("life_loss", 0.5, [[0, 0.16, 440, 392, "tri", 1.0], [0.14, 0.34, 330, 262, "tri", 1.0]], 0.5)


func _combat() -> void:
	sfx("step", 0.07, [[0, 0.06, 900, 300, "noise", 1.0]], 0.16)
	sfx("hit_titan", 0.28, [[0, 0.24, 150, 48, "sine", 1.1], [0, 0.07, 2400, 700, "noise", 0.8], [0.03, 0.22, 1760, 1740, "marimba", 0.35, 6.0]])
	sfx("hit_kraken", 0.24, [[0, 0.12, 700, 3200, "noise", 0.7, 2.0], [0.09, 0.13, 330, 90, "sine", 1.0], [0.1, 0.1, 1100, 350, "noise", 0.8]])
	sfx("hit_reaper", 0.24, [[0, 0.2, 1500, 380, "saw", 0.6, 5.0], [0, 0.2, 1530, 390, "square", 0.35, 5.0], [0, 0.08, 6000, 2500, "noise", 0.5]], 0.6)
	sfx("hit_martian", 0.2, [[0, 0.16, 980, 240, "tri", 1.0, 5.0], [0, 0.05, 3500, 1500, "noise", 0.5]])
	sfx("hit_watcher", 0.24, [[0, 0.22, 2400, 300, "square", 0.6, 5.0], [0, 0.18, 1200, 150, "saw", 0.4, 6.0]], 0.45)
	sfx("hit_gunner", 0.28, [[0, 0.24, 620, 70, "saw", 0.8, 4.0], [0, 0.18, 1500, 350, "noise", 0.8, 4.0], [0, 0.16, 200, 60, "sine", 0.9]], 0.65)
	sfx("hit_medusa", 0.26, [[0, 0.24, 1568, 2349, "sine", 0.8, 5.0], [0.04, 0.05, 5000, 4000, "noise", 0.5], [0.1, 0.05, 5000, 4000, "noise", 0.4], [0.03, 0.2, 2349, 3520, "sine", 0.4]], 0.42)
	var pulses := []
	for i in 3:
		pulses.append([i * 0.07, 0.1, 440 + i * 60, 330 + i * 60, "sine", 0.9, 2.5])
		pulses.append([i * 0.07, 0.1, 447 + i * 60, 322 + i * 60, "tri", 0.6, 2.5])
	sfx("hit_psychic", 0.3, pulses, 0.45)
	sfx("order", 0.45, [[0, 0.18, 392, 392, "square", 0.6, 3.0], [0.13, 0.3, 523, 523, "square", 0.7, 3.0], [0, 0.35, 196, 196, "tri", 0.7, 3.0]], 0.5)
	sfx("crate_warn", 0.5, [[0, 0.45, 1400, 420, "sine", 0.7, 1.5], [0, 0.4, 3000, 900, "noise", 0.2, 2.0]], 0.3)
	sfx("crate_land", 0.35, [[0, 0.28, 140, 45, "sine", 1.2], [0, 0.14, 1500, 300, "noise", 0.9]], 0.7)
	sfx("crate_take", 0.6, [[0, 0.2, 659, 659, "marimba", 1.0], [0.07, 0.2, 880, 880, "marimba", 1.0], [0.14, 0.42, 1319, 1319, "marimba", 1.1]], 0.6)
	sfx("clone", 0.7, [[0, 0.5, 180, 720, "sine", 0.9, 1.5], [0.1, 0.4, 500, 2400, "noise", 0.3, 2.0], [0.35, 0.3, 880, 880, "marimba", 0.8]], 0.55)
	sfx("favor", 1.2, [[0, 0.25, 392, 392, "square", 0.6, 3.0], [0.15, 0.25, 523, 523, "square", 0.6, 3.0], [0.3, 0.85, 784, 784, "square", 0.7, 2.5], [0.3, 0.85, 392, 392, "tri", 0.8, 2.5]], 0.65)
	sfx("death", 0.6, [[0, 0.1, 3000, 800, "noise", 1.0], [0, 0.45, 520, 70, "tri", 0.9, 3.0], [0.3, 0.25, 900, 200, "noise", 0.5]], 0.75)
	sfx("ko", 1.1, [[0, 1.0, 120, 38, "sine", 1.2, 4.0], [0, 0.3, 4000, 300, "noise", 1.0], [0, 0.7, 196, 98, "saw", 0.4, 4.0]], 0.9)
	sfx("fury", 1.0, [[0, 0.45, 147, 220, "saw", 0.7, 1.5], [0.4, 0.55, 220, 220, "saw", 0.8, 3.0],
		[0.4, 0.55, 311, 311, "saw", 0.6, 3.0], [0.4, 0.4, 80, 45, "sine", 1.0]], 0.75)


func _abilities() -> void:
	sfx("ability_charge", 0.45, [[0, 0.22, 400, 3000, "noise", 0.8, 1.0], [0.18, 0.25, 150, 50, "sine", 1.3], [0.18, 0.1, 3500, 700, "noise", 1.0]], 0.8)
	sfx("ability_leap", 0.5, [[0, 0.25, 240, 1100, "tri", 0.8, 1.5], [0.27, 0.2, 180, 60, "sine", 1.2], [0.27, 0.12, 1600, 400, "noise", 0.8]], 0.75)
	sfx("ability_shell", 0.6, [[0, 0.55, 659, 659, "marimba", 0.8, 4.0], [0, 0.55, 988, 988, "marimba", 0.6, 4.0], [0, 0.5, 330, 330, "tri", 0.6, 4.0]], 0.6)
	sfx("ability_taunt", 0.55, [[0, 0.2, 233, 311, "square", 0.8, 1.0], [0.2, 0.33, 311, 247, "square", 0.9, 2.0]], 0.3)
	var bubbles := [[0, 0.3, 700, 160, "sine", 0.9, 3.0], [0.25, 0.4, 2500, 500, "noise", 0.9, 4.0]]
	for i in 7:
		bubbles.append([0.28 + i * 0.05, 0.06, 300 + (i * 137) % 400, 700 + (i * 91) % 500, "sine", 0.5, 2.0])
	sfx("ability_acid", 0.75, bubbles)
	sfx("ability_volley", 0.45, [[0, 0.14, 1500, 500, "saw", 0.6], [0.07, 0.14, 1700, 560, "saw", 0.6],
		[0.14, 0.16, 1900, 600, "saw", 0.6], [0, 0.3, 6000, 2500, "noise", 0.4]], 0.6)
	sfx("ability_jelly", 0.9, [[0, 0.4, 523, 523, "marimba", 0.8], [0.1, 0.4, 659, 659, "marimba", 0.8],
		[0.2, 0.4, 784, 784, "marimba", 0.8], [0.3, 0.55, 1047, 1047, "marimba", 0.9], [0.1, 0.7, 262, 262, "sine", 0.6, 3.0]], 0.55)
	sfx("ability_frenzy", 0.6, [[0, 0.5, 130, 420, "saw", 0.8, 1.2], [0, 0.5, 196, 630, "saw", 0.5, 1.2], [0.05, 0.5, 800, 3500, "noise", 0.5, 1.5]], 0.6)


func _jingles() -> void:
	sfx("win", 1.3, [[0, 0.2, 523, 523, "square", 0.6, 3.0], [0.13, 0.2, 659, 659, "square", 0.6, 3.0],
		[0.26, 0.2, 784, 784, "square", 0.6, 3.0], [0.39, 0.8, 1047, 1047, "square", 0.7, 3.0],
		[0.39, 0.8, 523, 523, "tri", 0.8, 3.0], [0.39, 0.8, 659, 659, "tri", 0.6, 3.0]], 0.65)
	sfx("lose", 1.4, [[0, 0.3, 392, 392, "tri", 1.0, 2.0], [0.28, 0.3, 370, 370, "tri", 1.0, 2.0],
		[0.56, 0.8, 330, 262, "tri", 1.0, 2.0], [0.56, 0.8, 165, 131, "saw", 0.4, 2.5]], 0.6)
	sfx("draw", 0.8, [[0, 0.3, 440, 440, "marimba", 1.0], [0.25, 0.5, 440, 440, "marimba", 1.0]], 0.5)
	var fanfare := []
	for note: Array in [[0, 523], [0.15, 523], [0.3, 523], [0.45, 698], [0.75, 880], [1.05, 784], [1.35, 1047]]:
		var length := 1.2 if note[1] == 1047 else 0.28
		fanfare.append([note[0], length, note[1], note[1], "square", 0.6, 2.5])
		fanfare.append([note[0], length, note[1] * 0.5, note[1] * 0.5, "tri", 0.9, 2.5])
	sfx("final_win", 2.7, fanfare, 0.7)
	sfx("final_lose", 2.4, [[0, 0.5, 330, 330, "tri", 1.0, 2.0], [0.45, 0.5, 294, 294, "tri", 1.0, 2.0],
		[0.9, 1.4, 262, 220, "tri", 1.0, 2.0], [0.9, 1.4, 131, 110, "sine", 0.9, 2.0]], 0.6)


## Tres capas de igual duración que suenan a la vez. Las colas dan la vuelta, así el bucle no corta.
func _music() -> void:
	var beat := 60.0 / BPM
	var length := BARS * 4 * beat
	var calm := blank(length)
	var fight := blank(length)
	var fury := blank(length)
	# Do, La m, Fa, Sol / Do, Mi m, Fa, Sol: raíz y tríada en semitonos desde Do3.
	var chords := [[0, 4, 7], [-3, 0, 4], [5, 9, 12], [7, 11, 14], [0, 4, 7], [4, 7, 11], [5, 9, 12], [7, 11, 14]]
	# Melodía de 8 compases en corcheas; -99 es silencio.
	var melody := [
		[12, -99, 16, 19, -99, 16, 12, -99], [9, -99, 12, 16, -99, 12, -99, -99],
		[17, -99, 16, 12, -99, 9, 12, -99], [14, -99, 11, 14, 19, -99, -99, -99],
		[12, -99, 16, 19, -99, 24, 19, -99], [16, -99, 19, 23, -99, 19, -99, -99],
		[21, -99, 19, 17, -99, 12, 17, -99], [19, -99, 14, 11, 7, -99, -99, -99]]
	for bar in BARS:
		var chord: Array = chords[bar % 8]
		var at := bar * 4 * beat
		for step in 8:
			var swing := 0.035 if step % 2 == 1 else 0.0
			var t := at + step * beat * 0.5 + swing
			tone(calm, t, 0.35, _note(chord[[0, 1, 2, 1][step % 4]] + 12), _note(chord[[0, 1, 2, 1][step % 4]] + 12), "marimba", 0.16, 6.0, 0.004, true)
			var pitch: int = melody[bar % 8][step]
			if pitch > -99:
				# La segunda vuelta va una octava arriba para que la frase no canse.
				var octave := 24 if bar >= 8 and bar % 8 < 4 else 12
				tone(calm, t, 0.6, _note(pitch + octave), _note(pitch + octave), "marimba", 0.24, 5.0, 0.004, true)
			tone(fight, t, 0.07, 7000, 5000, "noise", 0.16 if step % 2 == 0 else 0.28, 6.0, 0.002, true)
			tone(fight, t, 0.2, _note(chord[0] - 12), _note(chord[0] - 12), "saw", 0.2, 4.0, 0.004, true)
			tone(fury, t, 0.16, 130.0 if step % 3 == 0 else 95.0, 55, "sine", 0.6, 5.0, 0.003, true)
		for pulse in 4:
			var t := at + pulse * beat
			if pulse % 2 == 0:
				tone(calm, t, 0.5, _note(chord[0] - 12), _note(chord[0] - 12), "tri", 0.3, 4.0, 0.006, true)
				tone(fight, t, 0.22, 150, 45, "sine", 0.95, 5.0, 0.002, true)
			else:
				tone(fight, t, 0.16, 3500, 1200, "noise", 0.6, 6.0, 0.002, true)
				tone(fight, t, 0.1, 330, 200, "tri", 0.35, 6.0, 0.002, true)
		for hit: float in [0.0, 1.5, 3.0]:
			for step in 3:
				tone(fury, at + hit * beat, 0.3, _note(chord[step]), _note(chord[step]), "saw", 0.22, 4.0, 0.006, true)
	save("music_calm", calm, 0.55)
	save("music_fight", fight, 0.40)
	save("music_fury", fury, 0.38)


func _note(semitones: int) -> float:
	return 130.81 * pow(2.0, semitones / 12.0)
