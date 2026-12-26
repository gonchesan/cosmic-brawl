class_name UnitState
extends RefCounted
## Una unidad del equipo, con todo lo que persiste entre rondas.

var id: int
var species: SpeciesData
var is_captain: bool
var stats: PackedInt32Array
var favorites: PackedInt32Array
var abilities: Array[StringName] = []
var drawbacks: Array[StringName] = []
## (columna, profundidad) dentro de la mitad propia.
var slot: Vector2i


func max_hp() -> float:
	var b := GameData.balance
	return b.hp_base + b.hp_per_point * stats[Stats.HP]


func attack_damage() -> float:
	var b := GameData.balance
	var damage := b.attack_base + b.attack_per_point * stats[Stats.ATTACK]
	return damage * (b.ranged_multiplier if species.is_ranged() else 1.0)


func damage_reduction() -> float:
	var points := float(stats[Stats.DEFENSE])
	return points / (points + GameData.balance.defense_divisor)


func attacks_per_second() -> float:
	var b := GameData.balance
	return b.speed_base + b.speed_per_point * stats[Stats.SPEED]


func cooldown_reduction() -> float:
	return GameData.balance.energy_per_point * stats[Stats.ENERGY]


## Segundos reales entre usos de una habilidad, con Energía y desventajas. Vale aunque no la tenga.
func ability_cooldown(ability_id: StringName) -> float:
	var scale := 1.0 - cooldown_reduction()
	if drawbacks.has(&"lethargic"):
		scale *= 1.0 + GameData.drawback(&"lethargic").value
	return GameData.ability(ability_id).cooldown * scale


func total_points() -> int:
	var total := 0
	for value in stats:
		total += value
	return total


## Vida efectiva: cuánto daño bruto aguanta.
func toughness() -> float:
	return max_hp() / (1.0 - damage_reduction())


func title() -> String:
	return ("Capitán %s" % species.display_name) if is_captain else species.display_name


func clone() -> UnitState:
	var copy := UnitState.new()
	copy.id = id
	copy.species = species
	copy.is_captain = is_captain
	copy.stats = stats.duplicate()
	copy.favorites = favorites.duplicate()
	copy.abilities = abilities.duplicate()
	copy.drawbacks = drawbacks.duplicate()
	copy.slot = slot
	return copy
