class_name AudioDirector
extends Node
## Reproduce efectos con variación de tono y límite de voces, y mezcla las capas de música.

enum Mood { CALM, FIGHT, FURY }

const MUSIC_BUS := &"Musica"
const SFX_BUS := &"Efectos"
const VOICES := 14
## Un mismo sonido no se repite antes de este tiempo, para que 10 unidades no saturen.
const MIN_GAP_MS := 55
const LAYERS: Array[String] = ["music_calm", "music_fight", "music_fury"]
const SILENT_DB := -60.0

static var instance: AudioDirector

var _voices: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _last_played: Dictionary = {}
var _music := AudioStreamPlayer.new()
var _layers := AudioStreamSynchronized.new()
var _layer_volume: Array[float] = [1.0, 0.0, 0.0]
var _layer_goal: Array[float] = [1.0, 0.0, 0.0]
var _next_voice := 0


func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: StringName in [MUSIC_BUS, SFX_BUS]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = SFX_BUS
		add_child(voice)
		_voices.append(voice)
	_layers.stream_count = LAYERS.size()
	for i in LAYERS.size():
		var stream: AudioStreamWAV = load("res://audio/%s.wav" % LAYERS[i]).duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		_layers.set_sync_stream(i, stream)
		_layers.set_sync_stream_volume(i, 0.0 if i == 0 else SILENT_DB)
	_music.stream = _layers
	_music.bus = MUSIC_BUS
	add_child(_music)
	_music.play()


static func play(sound: String, volume_db := 0.0, pitch := 1.0, variation := 0.06) -> void:
	if instance != null:
		instance._play(sound, volume_db, pitch, variation)


static func set_mood(mood: Mood) -> void:
	if instance != null:
		instance._layer_goal = [1.0, 1.0 if mood >= Mood.FIGHT else 0.0, 1.0 if mood == Mood.FURY else 0.0] as Array[float]


func _play(sound: String, volume_db: float, pitch: float, variation: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_played.get(sound, -1000) < MIN_GAP_MS:
		return
	_last_played[sound] = now
	if not _streams.has(sound):
		_streams[sound] = load("res://audio/%s.wav" % sound)
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = _streams[sound]
	voice.volume_db = volume_db
	voice.pitch_scale = pitch * randf_range(1.0 - variation, 1.0 + variation)
	voice.play()


func _process(delta: float) -> void:
	for i in LAYERS.size():
		if is_equal_approx(_layer_volume[i], _layer_goal[i]):
			continue
		_layer_volume[i] = move_toward(_layer_volume[i], _layer_goal[i], delta * 1.2)
		_layers.set_sync_stream_volume(i, linear_to_db(maxf(_layer_volume[i], 0.001)))
