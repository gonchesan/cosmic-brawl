class_name AIController
## IA Normal: puntúa cada carta según perfil y unidad, y ordena por alcance y resistencia.

const ABILITY_VALUE: Array[float] = [0.0, 10.0, 15.0]
const FAVORITE_BONUS := 1.3
const REPLACE_PENALTY := 0.35


class Choice:
	var pact: Pact
	var unit: UnitState
	var replace_index := 0


static func play_cards(team: TeamState, round_number: int) -> void:
	var choice := choose(team, CardSystem.offer_pacts(team, round_number))
	if choice != null:
		CardSystem.apply_pact(choice.pact, choice.unit, team, round_number, choice.replace_index)


## El pacto y la unidad que más convienen: lo que se gana menos lo que cuesta.
static func choose(team: TeamState, offer: Array[Pact]) -> Choice:
	var best: Choice = null
	var best_score := -INF
	for pact in offer:
		for unit in CardSystem.valid_targets(pact, team):
			var noise := 1.0 + team.rng.randf_range(-team.profile.noise, team.profile.noise)
			var score := score_card(pact.boon, unit, team.profile) * noise + score_card(pact.drawback, unit, team.profile)
			if score > best_score:
				best_score = score
				best = Choice.new()
				best.pact = pact
				best.unit = unit
	if best != null and best.pact.boon.needs_replacement(best.unit):
		best.replace_index = _weakest_ability(best.unit, team.profile)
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


static func arrange(team: TeamState) -> void:
	var by_toughness := team.units.duplicate()
	by_toughness.sort_custom(func(a: UnitState, b: UnitState) -> bool: return a.toughness() > b.toughness())
	var free: Array[Vector2i] = []
	match team.profile.formation:
		&"front":
			_fill(by_toughness, [[2, 0], [3, 0], [1, 0], [4, 0], [0, 0]])
		&"corners":
			var melee := by_toughness.filter(func(u: UnitState) -> bool: return not u.species.is_ranged())
			var ranged := by_toughness.filter(func(u: UnitState) -> bool: return u.species.is_ranged())
			_fill(melee, [[2, 0], [3, 0], [1, 0], [4, 0], [2, 1]])
			_fill(ranged, [[0, 2], [5, 2], [1, 2], [4, 2], [2, 2]])
		&"random":
			for row in HexGrid.HALF_ROWS:
				for col in HexGrid.COLS:
					free.append(Vector2i(col, row))
			for unit in team.units:
				var pick := team.rng.randi_range(0, free.size() - 1)
				unit.slot = free[pick]
				free.remove_at(pick)
		_:
			var front: Array = []
			var back: Array = []
			var front_size := ceili(by_toughness.size() / 2.0)
			for unit: UnitState in by_toughness:
				if front.size() < front_size and not unit.species.is_ranged():
					front.append(unit)
				else:
					back.append(unit)
			back.sort_custom(func(a: UnitState, b: UnitState) -> bool:
				return not a.species.is_ranged() and b.species.is_ranged())
			_fill(front, [[2, 0], [3, 0], [1, 0], [4, 0], [0, 0]])
			_fill(back, [[2, 1], [3, 1], [1, 1], [4, 1], [2, 2]])


static func _fill(units: Array, slots: Array) -> void:
	for i in units.size():
		units[i].slot = Vector2i(slots[i][0], slots[i][1])


static func _stat_value(stat: int, unit: UnitState, profile: AIProfile) -> float:
	var value := profile.stat_weights[stat] * (FAVORITE_BONUS if unit.favorites.has(stat) else 1.0)
	# Sin habilidades la energía no hace nada.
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
	if unit.species.is_ranged() and id in [&"charge", &"leap", &"taunt"]:
		value *= 0.5
	return value


static func _weakest_ability(unit: UnitState, profile: AIProfile) -> int:
	var worst := 0
	for i in unit.abilities.size():
		if _ability_value(unit.abilities[i], unit, profile) < _ability_value(unit.abilities[worst], unit, profile):
			worst = i
	return worst
