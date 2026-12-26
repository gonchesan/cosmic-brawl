class_name Card
extends RefCounted

enum Rarity { COMMON, RARE, EPIC }
enum Kind { STAT_UP, ABILITY, STAT_DOWN, SPECIAL }

const RARITY_NAMES: PackedStringArray = ["Común", "Rara", "Épica"]

var kind: Kind
var rarity: Rarity
var stat: int = -1
var amount: int = 0
## Id de la habilidad o de la desventaja especial.
var ref_id: StringName


static func make_stat(card_rarity: Rarity, target_stat: int, is_boon: bool) -> Card:
	var card := Card.new()
	card.kind = Kind.STAT_UP if is_boon else Kind.STAT_DOWN
	card.rarity = card_rarity
	card.stat = target_stat
	var b := GameData.balance
	card.amount = (b.boon_amounts if is_boon else b.drawback_amounts)[card_rarity]
	return card


static func make_ability(id: StringName) -> Card:
	var card := Card.new()
	card.kind = Kind.ABILITY
	card.ref_id = id
	card.rarity = GameData.ability(id).rarity as Rarity
	return card


static func make_special(id: StringName) -> Card:
	var card := Card.new()
	card.kind = Kind.SPECIAL
	card.ref_id = id
	card.rarity = GameData.drawback(id).rarity as Rarity
	return card


func is_drawback() -> bool:
	return kind == Kind.STAT_DOWN or kind == Kind.SPECIAL


func key() -> String:
	if stat >= 0:
		return "%s%d_%s" % ["-" if is_drawback() else "+", amount, Stats.SHORT[stat]]
	return String(ref_id)


## Texto vacío si la carta se puede aplicar; si no, el motivo.
func block_reason(unit: UnitState) -> String:
	var b := GameData.balance
	match kind:
		Kind.STAT_UP:
			if unit.stats[stat] >= b.stat_max:
				return "Ya está al máximo"
		Kind.STAT_DOWN:
			if unit.stats[stat] - amount < b.stat_min:
				return "No tiene puntos suficientes"
		Kind.ABILITY:
			if unit.abilities.has(ref_id):
				return "Ya la tiene"
		Kind.SPECIAL:
			if unit.drawbacks.has(ref_id):
				return "Ya la tiene"
			if GameData.drawback(ref_id).requires_ability and unit.abilities.is_empty():
				return "Requiere una habilidad"
	return ""


func can_apply(unit: UnitState) -> bool:
	return block_reason(unit).is_empty()


func needs_replacement(unit: UnitState) -> bool:
	return kind == Kind.ABILITY and unit.abilities.size() >= GameData.balance.ability_slots


func apply(unit: UnitState, replace_index := 0) -> void:
	match kind:
		Kind.STAT_UP:
			unit.stats[stat] = mini(unit.stats[stat] + amount, GameData.balance.stat_max)
		Kind.STAT_DOWN:
			unit.stats[stat] -= amount
		Kind.ABILITY:
			if needs_replacement(unit):
				unit.abilities[replace_index] = ref_id
			else:
				unit.abilities.append(ref_id)
		Kind.SPECIAL:
			unit.drawbacks.append(ref_id)


func title() -> String:
	match kind:
		Kind.STAT_UP:
			return "+%d %s" % [amount, Stats.NAMES[stat]]
		Kind.STAT_DOWN:
			return "−%d %s" % [amount, Stats.NAMES[stat]]
		Kind.ABILITY:
			return GameData.ability(ref_id).display_name
	return GameData.drawback(ref_id).display_name


func description() -> String:
	match kind:
		Kind.STAT_UP, Kind.STAT_DOWN:
			return [
				"Vida máxima en combate.",
				"Daño de cada golpe y de las habilidades.",
				"Reduce el daño recibido.",
				"Ataques por segundo.",
				"Acorta los cooldowns. No hace nada en una unidad sin habilidades.",
			][stat]
		Kind.ABILITY:
			var data := GameData.ability(ref_id)
			return "%s\nCooldown: %d s" % [data.description, int(data.cooldown)]
	return GameData.drawback(ref_id).description
