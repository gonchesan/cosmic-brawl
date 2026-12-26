class_name MatchManager
extends RefCounted
## Rondas, líquido y eliminación. En cada ronda pelean todos los equipos vivos a la vez.
## No conoce la interfaz.

const PLAYER_ID := 0
const RIVALS := [
	["Reina Nova", Color(0.92, 0.28, 0.25)], ["Don Viridio", Color(0.35, 0.72, 0.30)],
	["Doña Solar", Color(0.98, 0.62, 0.15)], ["Quásar", Color(0.95, 0.88, 0.25)],
	["Nébula", Color(0.66, 0.40, 0.92)], ["Barón Marte", Color(0.62, 0.42, 0.28)],
	["Rosa Cósmica", Color(0.97, 0.50, 0.72)], ["Eclipse", Color(0.55, 0.60, 0.68)],
]


var seed_value: int
var round_number := 0
var teams: Array[TeamState] = []
## Equipos de la ronda actual, en el orden de los lados del combate. El jugador es el primero.
var entrants: Array[TeamState] = []
var result: CombatSim.Result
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
			captain_options = _generate_options(team, b.captain_points, true)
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


## Reúne a los equipos y resuelve los refuerzos de las IA.
func begin_round() -> void:
	round_number += 1
	result = null
	entrants = alive_teams()
	for team in entrants:
		team.life_at_round_start = team.life
		if has_reinforcement() and not team.is_player:
			var options := reinforcement_options(team)
			team.add_unit(options[AIController.choose_reinforcement(team, options)])


func has_reinforcement() -> bool:
	return GameData.balance.reinforcement_rounds.has(round_number)


func reinforcement_options(team: TeamState) -> Array[UnitState]:
	var b := GameData.balance
	return _generate_options(team, b.reinforcement_points[b.reinforcement_rounds.find(round_number)])


## Prepara el combate de la ronda. Al terminar hay que pasar su resultado a resolve_round().
func create_fight(record := false) -> CombatSim:
	var sim := CombatSim.new()
	sim.record = record
	sim.setup(entrants.map(func(team: TeamState) -> Array: return team.units), hash([seed_value, round_number]),
		entrants.map(func(team: TeamState) -> int: return team.life),
		entrants.map(func(team: TeamState) -> float: return team.favor), round_number + seed_value % ArenaLayout.COUNT)
	return sim


## Aplica las consecuencias del combate. Sin resultado, lo resuelve con la IA.
func resolve_round(fought: CombatSim.Result = null) -> void:
	result = fought if fought != null else create_fight().resolve()
	for team in teams:
		team.level_ups.clear()
	for side in entrants.size():
		_apply_result(entrants[side], side)
	_assign_placements()
	for team in alive_teams():
		if not team.is_player:
			for unit in team.level_ups:
				AIController.play_level(team, unit, round_number)
			team.level_ups.clear()


func _apply_result(team: TeamState, side: int) -> void:
	team.round_place = result.ranking.find(side) + 1
	team.round_loss = mini(GameData.balance.round_loss(round_number, team.round_place), result.fluid[side])
	team.life = result.fluid[side] - team.round_loss
	team.fluid_spent += result.fluid_spent[side]
	team.fluid_stolen += result.fluid_stolen[side]
	team.favor = result.favor[side]
	team.rounds_played += 1
	if side == result.winner:
		team.wins += 1
		# Siempre queda alguien para la próxima ronda.
		team.life = maxi(team.life, 1)
	var gained := CombatSim.experience(result, side)
	for i in team.units.size():
		if team.units[i].gain_xp(gained[i]):
			team.level_ups.append(team.units[i])


func _assign_placements() -> void:
	var fallen: Array[TeamState] = teams.filter(func(team: TeamState) -> bool:
		return not team.is_alive() and team.placement == 0)
	fallen.sort_custom(func(a: TeamState, b: TeamState) -> bool: return a.round_place < b.round_place)
	var alive := alive_teams()
	for i in fallen.size():
		fallen[i].placement = alive.size() + i + 1
	if alive.size() == 1:
		alive[0].placement = 1


func _fill_team(team: TeamState, captain: UnitState) -> void:
	var b := GameData.balance
	team.add_unit(captain)
	for i in b.starting_minions:
		# El primero cubre el alcance que le falta al capitán.
		var reach := UnitGenerator.Reach.ANY
		if i == 0:
			reach = UnitGenerator.Reach.MELEE if captain.species.is_ranged() else UnitGenerator.Reach.RANGED
		team.add_unit(_generate(team, b.minion_points, false, reach))


## Candidatos de especies distintas: cada uno ofrece un rasgo diferente.
func _generate_options(team: TeamState, points: int, captain := false) -> Array[UnitState]:
	var options: Array[UnitState] = []
	while options.size() < GameData.balance.offer_size:
		var candidate := _generate(team, points, captain)
		if not options.any(func(other: UnitState) -> bool: return other.species == candidate.species):
			options.append(candidate)
	return options


func _generate(team: TeamState, points: int, captain := false, reach := UnitGenerator.Reach.ANY) -> UnitState:
	_next_unit_id += 1
	return UnitGenerator.generate(team.rng, points, _next_unit_id, captain, reach)


func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var swap: Variant = list[i]
		list[i] = list[j]
		list[j] = swap
