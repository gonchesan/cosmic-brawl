class_name CardSystem
## Pactos para una unidad que subió de nivel. Solo ofrece cartas que esa unidad pueda recibir.


## Mejoras distintas, cada una con una desventaja leve para la misma unidad.
static func offer_pacts(team: TeamState, unit: UnitState, round_number: int) -> Array[Pact]:
	var out: Array[Pact] = []
	var used: Array[Card] = []
	# La primera subida de nivel del equipo siempre ofrece una habilidad.
	var needs_ability := team.card_keys.is_empty()
	for attempt in 200:
		if out.size() == GameData.balance.offer_size:
			break
		var boon := _draw_boon(team, unit, round_number, needs_ability and out.is_empty())
		if boon == null or out.any(func(pact: Pact) -> bool: return pact.boon.key() == boon.key()):
			continue
		var drawback := _match_drawback(boon, used, team, unit)
		if drawback != null:
			used.append(drawback)
			out.append(Pact.make(boon, drawback))
	return out


static func _draw_boon(team: TeamState, unit: UnitState, round_number: int, force_ability: bool) -> Card:
	var b := GameData.balance
	# Copia: la tabla de rarezas es de toda la partida.
	var weights := b.rarity_weights(round_number).duplicate()
	if force_ability:
		weights[Card.Rarity.COMMON] = 0.0
	var rarity := team.rng.rand_weighted(weights) as Card.Rarity
	var wants_ability := force_ability or (rarity != Card.Rarity.COMMON and team.rng.randf() < b.ability_chance)
	return _draw(_abilities(rarity) if wants_ability else _stat_cards(rarity, true), [], team, unit)


## Costo de la misma rareza que la mejora. Si la unidad no puede pagarlo, baja una rareza.
## Nunca resta el stat que sube, y evita repetir los costos `used` de los otros pactos.
static func _match_drawback(boon: Card, used: Array[Card], team: TeamState, unit: UnitState) -> Card:
	var differs := func(card: Card) -> bool: return card.stat < 0 or card.stat != boon.stat
	for level in range(boon.rarity, -1, -1):
		for avoided: Array[Card] in [used, [] as Array[Card]]:
			var pools: Array = [_specials(level), _stat_cards(level as Card.Rarity, false).filter(differs)]
			if team.rng.randf() >= GameData.balance.special_drawback_chance:
				pools.reverse()
			for pool: Array[Card] in pools:
				var card := _draw(pool, avoided, team, unit)
				if card != null:
					return card
	return null


static func apply_pact(pact: Pact, unit: UnitState, team: TeamState, round_number: int, replace_index := 0) -> void:
	pact.apply(unit, replace_index)
	for card: Card in [pact.boon, pact.drawback]:
		team.card_keys.append(card.key())
	team.card_log.append("Ronda %d, %s: %s" % [round_number, unit.title(), pact.title()])


static func _draw(pool: Array[Card], avoided: Array[Card], team: TeamState, unit: UnitState) -> Card:
	var candidates: Array[Card] = []
	for card in pool:
		var repeated := avoided.any(func(other: Card) -> bool: return other.key() == card.key())
		if not repeated and card.can_apply(unit):
			candidates.append(card)
	if candidates.is_empty():
		return null
	return candidates[team.rng.randi_range(0, candidates.size() - 1)]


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
