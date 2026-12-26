class_name MatchManager
extends RefCounted
## Rondas, vida, emparejamientos y eliminación. No conoce la interfaz.

const PLAYER_ID := 0
const RIVALS := [
	["Reina Roja", Color(0.92, 0.28, 0.25)], ["Don Musgo", Color(0.35, 0.72, 0.30)],
	["Doña Ámbar", Color(0.98, 0.62, 0.15)], ["Zumbón", Color(0.95, 0.88, 0.25)],
	["Violeta", Color(0.66, 0.40, 0.92)], ["Barón Barro", Color(0.62, 0.42, 0.28)],
	["Rosita", Color(0.97, 0.50, 0.72)], ["Sombra", Color(0.55, 0.60, 0.68)],
]


class Pairing:
	var home: TeamState
	var away: TeamState
	## Si es una copia, `away` no pierde vida.
	var is_ghost := false
	var result: CombatSim.Result
	var damage := 0


var seed_value: int
var round_number := 0
var teams: Array[TeamState] = []
var pairings: Array[Pairing] = []
var captain_options: Array[UnitState] = []
var _rng := RandomNumberGenerator.new()
var _next_unit_id := 1


## Con `with_player` en false, los 8 equipos son IA (para medir el balance).
func _init(match_seed: int, with_player := true) -> void:
	seed_value = match_seed
	_rng.seed = match_seed
	var b := GameData.balance
	var profile_order := range(b.team_count)
	_shuffle(profile_order)
	for i in b.team_count:
		var team := TeamState.new()
		team.id = i
		team.rng.seed = hash([match_seed, i])
		team.life = b.team_life
		team.is_player = with_player and i == PLAYER_ID
		if team.is_player:
			team.display_name = "Tu equipo"
			team.color = Color(0.25, 0.62, 0.98)
			for option in b.offer_size:
				captain_options.append(_generate(team, b.captain_points, true))
		else:
			var rival: Array = RIVALS[(i - 1) if with_player else i]
			team.display_name = rival[0]
			team.color = rival[1]
			team.profile = GameData.profile(GameData.PROFILE_IDS[profile_order[i] % GameData.PROFILE_IDS.size()])
			_fill_team(team, _generate(team, b.captain_points, true))
		teams.append(team)


func player() -> TeamState:
	return teams[PLAYER_ID]


func choose_captain(index: int) -> void:
	_fill_team(player(), captain_options[index])


func alive_teams() -> Array[TeamState]:
	return teams.filter(func(team: TeamState) -> bool: return team.is_alive())


func is_over() -> bool:
	return alive_teams().size() <= 1


## Sortea rivales y resuelve los refuerzos y cartas de todas las IA.
func begin_round() -> void:
	round_number += 1
	for team in alive_teams():
		team.life_at_round_start = team.life
	_make_pairings()
	for team in alive_teams():
		if team.is_player:
			continue
		if has_reinforcement():
			var options := reinforcement_options(team)
			team.add_unit(options[AIController.choose_reinforcement(team, options)])
		AIController.play_cards(team, round_number)
		AIController.arrange(team)


func has_reinforcement() -> bool:
	return GameData.balance.reinforcement_rounds.has(round_number)


func reinforcement_options(team: TeamState) -> Array[UnitState]:
	var b := GameData.balance
	var points := b.reinforcement_points[b.reinforcement_rounds.find(round_number)]
	var options: Array[UnitState] = []
	for i in b.offer_size:
		options.append(_generate(team, points))
	return options


func pairing_of(team: TeamState) -> Pairing:
	for pairing in pairings:
		if pairing.home == team or (pairing.away == team and not pairing.is_ghost):
			return pairing
	return null


## Prepara el combate del jugador para jugarlo en vivo y resuelve los demás.
## Al terminar hay que guardar su resultado en el emparejamiento y llamar a resolve_round().
func begin_live_fight() -> CombatSim:
	var own := pairing_of(player())
	for pairing in pairings:
		if pairing != own:
			pairing.result = CombatSim.run(pairing.home.units, pairing.away.units)
	var sim := CombatSim.new()
	sim.record = true
	sim.setup(own.home.units, own.away.units)
	sim.control_captain()
	return sim


## Resuelve los combates que falten y aplica sus consecuencias. Solo el del jugador guarda eventos.
func resolve_round() -> void:
	for pairing in pairings:
		if pairing.result == null:
			pairing.result = CombatSim.run(pairing.home.units, pairing.away.units, pairing.home.is_player)
	for pairing in pairings:
		_apply_result(pairing)
	for pairing in pairings:
		for team: TeamState in [pairing.home, pairing.away]:
			team.last_formation = team.snapshot()
			team.last_formation_round = round_number
	_assign_placements()


func _apply_result(pairing: Pairing) -> void:
	var winner := pairing.result.winner
	pairing.home.last_opponent_id = pairing.away.id
	if not pairing.is_ghost:
		pairing.away.last_opponent_id = pairing.home.id
	if winner < 0:
		return
	pairing.damage = GameData.balance.loss_damage(round_number, pairing.result.survivors[winner])
	var sides: Array[TeamState] = [pairing.home, pairing.away]
	for side in 2:
		if side == 1 and pairing.is_ghost:
			continue
		if side == winner:
			sides[side].wins += 1
		else:
			sides[side].losses += 1
			sides[side].life = maxi(sides[side].life - pairing.damage, 0)


func _assign_placements() -> void:
	var fallen: Array[TeamState] = teams.filter(func(team: TeamState) -> bool:
		return not team.is_alive() and team.placement == 0)
	# A igual ronda queda mejor quien la empezó con más vida; si empatan, quien ganó más.
	fallen.sort_custom(func(a: TeamState, b: TeamState) -> bool:
		if a.life_at_round_start != b.life_at_round_start:
			return a.life_at_round_start > b.life_at_round_start
		return a.wins > b.wins)
	var alive := alive_teams()
	for i in fallen.size():
		fallen[i].placement = alive.size() + i + 1
	if alive.size() == 1:
		alive[0].placement = 1


func _make_pairings() -> void:
	var order := alive_teams()
	var allow_repeat := order.size() < 3
	for attempt in 200:
		_shuffle(order)
		pairings = _pair_in_order(order)
		if allow_repeat or pairings.all(_is_fresh):
			break
	# El jugador siempre queda del lado de abajo.
	for pairing in pairings:
		if pairing.away.is_player and not pairing.is_ghost:
			pairing.away = pairing.home
			pairing.home = player()


func _pair_in_order(order: Array[TeamState]) -> Array[Pairing]:
	var out: Array[Pairing] = []
	for i in range(0, order.size() - 1, 2):
		var pairing := Pairing.new()
		pairing.home = order[i]
		pairing.away = order[i + 1]
		out.append(pairing)
	if order.size() % 2 == 1:
		var pairing := Pairing.new()
		pairing.home = order[-1]
		pairing.away = order[_rng.randi_range(0, order.size() - 2)]
		pairing.is_ghost = true
		out.append(pairing)
	return out


func _is_fresh(pairing: Pairing) -> bool:
	if pairing.home.last_opponent_id == pairing.away.id:
		return false
	return pairing.is_ghost or pairing.away.last_opponent_id != pairing.home.id


func _fill_team(team: TeamState, captain: UnitState) -> void:
	var b := GameData.balance
	team.add_unit(captain)
	for i in b.starting_minions:
		# El primero cubre el alcance que le falta al capitán.
		var reach := UnitGenerator.Reach.ANY
		if i == 0:
			reach = UnitGenerator.Reach.MELEE if captain.species.is_ranged() else UnitGenerator.Reach.RANGED
		team.add_unit(_generate(team, b.minion_points, false, reach))


func _generate(team: TeamState, points: int, captain := false, reach := UnitGenerator.Reach.ANY) -> UnitState:
	_next_unit_id += 1
	return UnitGenerator.generate(team.rng, points, _next_unit_id, captain, reach)


func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var swap: Variant = list[i]
		list[i] = list[j]
		list[j] = swap
