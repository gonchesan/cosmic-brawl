class_name Settings
## Preferencias del jugador, guardadas en user://settings.cfg.

const PATH := "user://settings.cfg"

static var music_volume := 0.7
static var sfx_volume := 0.9
static var reduced_motion := false
static var fullscreen := false
static var vibration := true
## Las herramientas de prueba lo apagan para no tocar las preferencias reales.
static var persistent := true


static func load_file() -> void:
	var file := ConfigFile.new()
	if persistent and file.load(PATH) == OK:
		music_volume = file.get_value("audio", "music", music_volume)
		sfx_volume = file.get_value("audio", "sfx", sfx_volume)
		reduced_motion = file.get_value("video", "reduced_motion", reduced_motion)
		vibration = file.get_value("input", "vibration", vibration)
		fullscreen = file.get_value("video", "fullscreen", fullscreen)
	apply()


static func save_file() -> void:
	if not persistent:
		return
	var file := ConfigFile.new()
	file.set_value("audio", "music", music_volume)
	file.set_value("audio", "sfx", sfx_volume)
	file.set_value("video", "reduced_motion", reduced_motion)
	file.set_value("video", "fullscreen", fullscreen)
	file.set_value("input", "vibration", vibration)
	file.save(PATH)


static func apply() -> void:
	_set_bus(AudioDirector.MUSIC_BUS, music_volume)
	_set_bus(AudioDirector.SFX_BUS, sfx_volume)
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	var current := DisplayServer.window_get_mode()
	if fullscreen != (current == DisplayServer.WINDOW_MODE_FULLSCREEN):
		DisplayServer.window_set_mode(mode)


static func _set_bus(bus: StringName, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.0001)))
		AudioServer.set_bus_mute(index, volume <= 0.001)
