class_name CardSystem
## Ofertas de pactos. Solo ofrece los que al menos una unidad del equipo puede recibir enteros.


## Mejoras de stats o habilidades distintas, cada una con una desventaja leve para la misma unidad.
static func offer_pacts(team: TeamState, round_number: int) -> Array[Pact]:
	var b := GameData.balance
	var out: Array[Pact] = []
	var used: Array[Card] = []
	for attempt in 200:
		if out.size() == b.offer_size:
			break
		var boon := _draw_boon(team, round_number, round_number == b.guaranteed_ability_round and out.is_empty())
		if boon == null or out.any(func(pact: Pact) -> bool: return pact.boon.stat == boon.stat and pact.boon.ref_id == boon.ref_id):
			continue
		var drawback := _match_drawback(boon, used, team)
		if drawback != null:
			used.append(drawback)
			out.append(Pact.make(boon, drawback))
	return out


static func valid_targets(pact: Pact, team: TeamState) -> Array[UnitState]:
	return team.units.filter(pact.can_apply)


static func apply_pact(pact: Pact, unit: UnitState, team: TeamState, round_number: int, replace_index := 0) -> void:
	pact.apply(unit, replace_index)
	for card: Card in [pact.boon, pact.drawback]:
		team.card_keys.append(card.key())
	team.card_log.append("Ronda %d: %s → %s" % [round_number, pact.title(), unit.title()])


static func _draw_boon(team: TeamState, round_number: int, force_ability: bool) -> Card:
	var b := GameData.balance
	# Copia: la tabla de rarezas es de toda la partida.
	var weights := b.rarity_weights(round_number).duplicate()
	if force_ability:
		weights[Card.Rarity.COMMON] = 0.0
	var rarity := team.rng.rand_weighted(weights) as Card.Rarity
	var wants_ability := force_ability or (rarity != Card.Rarity.COMMON and team.rng.randf() < b.ability_chance)
	return _draw(_abilities(rarity) if wants_ability else _stat_cards(rarity, true), team,
		func(card: Card) -> bool: return team.units.any(card.can_apply))


## Costo de la misma rareza que la mejora. Si nadie puede pagarlo, baja una rareza.
## Nunca resta el stat que sube, y evita repetir los costos `used` de los otros pactos.
static func _match_drawback(boon: Card, used: Array[Card], team: TeamState) -> Card:
	var used_keys := used.map(func(card: Card) -> String: return card.key())
	for level in range(boon.rarity, -1, -1):
		for avoided: Array in [used_keys, []]:
			var pools: Array = [_specials(level), _stat_cards(level as Card.Rarity, false)]
			if team.rng.randf() >= GameData.balance.special_drawback_chance:
				pools.reverse()
			for pool: Array[Card] in pools:
				var card := _draw(pool, team, func(option: Card) -> bool:
					return (option.stat < 0 or option.stat != boon.stat) and not avoided.has(option.key()) \
						and not valid_targets(Pact.make(boon, option), team).is_empty())
				if card != null:
					return card
	return null


static func _draw(pool: Array[Card], team: TeamState, accepts: Callable) -> Card:
	var candidates := pool.filter(accepts)
	return null if candidates.is_empty() else candidates[team.rng.randi_range(0, candidates.size() - 1)]


static func _stat_cards(rarity: Card.Rarity, is_boon: bool) -> Array[Card]:
	var out: Array[Card] = []
	for stat in Stats.COUNT:
		out.append(Card.make_stat(rarity, stat, is_boon))
	return out


static func _abilities(rarity: Card.Rarity) -> Array[Card]:
	var out: Array[Card] = []
	for id in GameData.ABILITY_IDS:
		if GameData.ability(id).rarity == rarity:
			out.append(Card.make_ability(id))
	return out


static func _specials(rarity: int) -> Array[Card]:
	var out: Array[Card] = []
	for id in GameData.DRAWBACK_IDS:
		if GameData.drawback(id).rarity == rarity:
			out.append(Card.make_special(id))
	return out
