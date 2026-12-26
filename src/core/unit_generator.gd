class_name UnitGenerator

enum Reach { ANY, MELEE, RANGED }


## Un capitán trae además un estandarte y una habilidad al azar que sirva a su alcance.
static func generate(rng: RandomNumberGenerator, points: int, id: int,
		captain := false, reach := Reach.ANY) -> UnitState:
	var pool: Array[SpeciesData] = []
	for species_id in GameData.SPECIES_IDS:
		var data := GameData.species(species_id)
		if reach == Reach.ANY or data.is_ranged() == (reach == Reach.RANGED):
			pool.append(data)
	var unit := UnitState.new()
	unit.id = id
	unit.is_captain = captain
	unit.species = pool[rng.randi_range(0, pool.size() - 1)]
	_roll_stats(rng, unit, points)
	if captain:
		var usable := GameData.ABILITY_IDS.filter(func(ability_id: StringName) -> bool:
			return not (GameData.ability(ability_id).melee_only and unit.species.is_ranged()))
		unit.abilities.append(usable[rng.randi_range(0, usable.size() - 1)])
		unit.banner = GameData.BANNER_IDS[rng.randi_range(0, GameData.BANNER_IDS.size() - 1)]
	return unit


static func _roll_stats(rng: RandomNumberGenerator, unit: UnitState, points: int) -> void:
	var b := GameData.balance
	unit.stats.resize(Stats.COUNT)
	unit.stats.fill(b.stat_base)
	while unit.favorites.size() < b.favorite_count:
		var stat := rng.randi_range(0, Stats.COUNT - 1)
		if not unit.favorites.has(stat):
			unit.favorites.append(stat)
	for i in points - b.stat_base * Stats.COUNT:
		var weights := PackedFloat32Array()
		for stat in Stats.COUNT:
			if unit.stats[stat] >= b.stat_initial_max:
				weights.append(0.0)
			else:
				weights.append(b.favorite_weight if unit.favorites.has(stat) else 1.0)
		unit.stats[rng.rand_weighted(weights)] += 1
