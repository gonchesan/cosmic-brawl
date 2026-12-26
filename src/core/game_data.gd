class_name GameData
## Acceso a los recursos editables de res://data.

const SPECIES_IDS: Array[StringName] = [
	&"titan", &"kraken", &"reaper", &"martian", &"watcher", &"gunner", &"medusa", &"psychic"]
const ABILITY_IDS: Array[StringName] = [
	&"charge", &"leap", &"shell", &"taunt", &"acid", &"volley", &"jelly", &"frenzy"]
const DRAWBACK_IDS: Array[StringName] = [
	&"slow_start", &"cracked_shell", &"parasites", &"scent"]
const BANNER_IDS: Array[StringName] = [&"wrath", &"bastion", &"haste", &"life"]
const CRATE_IDS: Array[StringName] = [
	&"team_heal", &"team_power", &"team_shield", &"solo_heal", &"solo_rage", &"solo_reset"]
const PROFILE_IDS: Array[StringName] = [&"aggressive", &"wall", &"artillery", &"chaotic"]

static var balance: BalanceConfig = load("res://data/balance.tres")
static var _cache: Dictionary = {}


static func species(id: StringName) -> SpeciesData:
	return _fetch("species", id) as SpeciesData


static func ability(id: StringName) -> AbilityData:
	return _fetch("abilities", id) as AbilityData


static func drawback(id: StringName) -> DrawbackData:
	return _fetch("drawbacks", id) as DrawbackData


static func banner(id: StringName) -> BannerData:
	return _fetch("banners", id) as BannerData


static func crate(id: StringName) -> CrateData:
	return _fetch("crates", id) as CrateData


static func profile(id: StringName) -> AIProfile:
	return _fetch("ai_profiles", id) as AIProfile


static func _fetch(folder: String, id: StringName) -> Resource:
	var path := "res://data/%s/%s.tres" % [folder, id]
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]
