class_name GameData
## Acceso a los recursos editables de res://data.

const SPECIES_IDS: Array[StringName] = [
	&"rhino", &"stag", &"mantis", &"ant", &"wasp", &"bombardier", &"firefly", &"cicada"]
const ABILITY_IDS: Array[StringName] = [
	&"charge", &"leap", &"shell", &"taunt", &"acid", &"volley", &"jelly", &"frenzy"]
const DRAWBACK_IDS: Array[StringName] = [
	&"slow_start", &"heavy_legs", &"cracked_shell", &"lethargic", &"parasites", &"scent"]
const PROFILE_IDS: Array[StringName] = [&"aggressive", &"wall", &"artillery", &"chaotic"]

static var balance: BalanceConfig = load("res://data/balance.tres")
static var _cache: Dictionary = {}


static func species(id: StringName) -> SpeciesData:
	return _fetch("species", id) as SpeciesData


static func ability(id: StringName) -> AbilityData:
	return _fetch("abilities", id) as AbilityData


static func drawback(id: StringName) -> DrawbackData:
	return _fetch("drawbacks", id) as DrawbackData


static func profile(id: StringName) -> AIProfile:
	return _fetch("ai_profiles", id) as AIProfile


static func _fetch(folder: String, id: StringName) -> Resource:
	var path := "res://data/%s/%s.tres" % [folder, id]
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]
