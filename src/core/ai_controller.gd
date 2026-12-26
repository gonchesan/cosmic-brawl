class_name AIController
## IA Normal: puntúa cada pacto y cada refuerzo según perfil y unidad.

const ABILITY_VALUE: Array[float] = [0.0, 10.0, 15.0]
const FAVORITE_BONUS := 1.3
const REPLACE_PENALTY := 0.35


static func play_level(team: TeamState, unit: UnitState, round_number: int) -> void:
	var pact := choose(team, unit, CardSystem.offer_pacts(team, unit, round_number))
	if pact != null:
		var replace_index := _weakest_ability(unit, team.profile) if pact.boon.needs_replacement(unit) else 0
		CardSystem.apply_pact(pact, unit, team, round_number, replace_index)


## El pacto que más le conviene a la unidad: lo que gana menos lo que cuesta.
static func choose(team: TeamState, unit: UnitState, offer: Array[Pact]) -> Pact:
	var best: Pact = null
	var best_score := -INF
	for pact in offer:
		var noise := 1.0 + team.rng.randf_range(-team.profile.noise, team.profile.noise)
		var score := score_card(pact.boon, unit, team.profile) * noise + score_card(pact.drawback, unit, team.profile)
		if score > best_score:
			best_score = score
			best = pact
	return best


static func score_card(card: Card, unit: UnitState, profile: AIProfile) -> float:
	match card.kind:
		Card.Kind.STAT_UP:
			var gain := mini(card.amount, GameData.balance.stat_max - unit.stats[card.stat])
			var epic := profile.epic_bonus if card.rarity == Card.Rarity.EPIC else 0.0
			return gain * _stat_value(card.stat, unit, profile) + epic
		Card.Kind.STAT_DOWN:
			return -card.amount * _stat_value(card.stat, unit, profile)
		Card.Kind.ABILITY:
			var value := _ability_value(card.ref_id, unit, profile)
			var epic := profile.epic_bonus if card.rarity == Card.Rarity.EPIC else 0.0
			return value * (REPLACE_PENALTY if card.needs_replacement(unit) else 1.0) + epic
	return -GameData.drawback(card.ref_id).ai_cost


static func choose_reinforcement(team: TeamState, options: Array[UnitState]) -> int:
	var best := 0
	var best_score := -INF
	for i in options.size():
		var score := 0.0
		for stat in Stats.COUNT:
			score += options[i].stats[stat] * team.profile.stat_weights[stat]
		if score > best_score:
			best_score = score
			best = i
	return best


static func _stat_value(stat: int, unit: UnitState, profile: AIProfile) -> float:
	var value := profile.stat_weights[stat] * (FAVORITE_BONUS if unit.favorites.has(stat) else 1.0)
	# Sin habilidades la Energía no hace nada.
	if stat == Stats.ENERGY and unit.abilities.is_empty():
		value *= 0.25
	return value


static func _ability_value(id: StringName, unit: UnitState, profile: AIProfile) -> float:
	var value: float = ABILITY_VALUE[GameData.ability(id).rarity] * profile.ability_weights.get(String(id), 1.0)
	match id:
		&"taunt", &"shell":
			value *= unit.stats[Stats.HP] / 14.0
		&"charge", &"leap", &"acid", &"volley", &"frenzy":
			value *= 0.5 + unit.stats[Stats.ATTACK] / 28.0
	return value


static func _weakest_ability(unit: UnitState, profile: AIProfile) -> int:
	var worst := 0
	for i in unit.abilities.size():
		if _ability_value(unit.abilities[i], unit, profile) < _ability_value(unit.abilities[worst], unit, profile):
			worst = i
	return worst
