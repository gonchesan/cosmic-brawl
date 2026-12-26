extends SceneTree
## godot --headless --path . -s res://tools/simulate_matches.gd -- 300
## Juega partidas entre 8 IA e informa las metas de balance del GDD.

var _reports: Array[Dictionary] = []


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 4 and args[0] == "worker":
		_work(int(args[1]), int(args[2]), args[3])
		quit()
		return
	var matches := int(args[0]) if not args.is_empty() else 200
	var fights := 0
	var seconds := 0.0
	var timeouts := 0
	var rounds: Array[int] = []
	var by_round := {}
	var profile_wins := {}
	var profile_entries := {}
	var cards_all := {}
	var cards_won := {}
	var species_all := {}
	var species_won := {}
	_run_workers(matches)
	for report in _reports:
		rounds.append(report.rounds)
		for fight: Array in report.fights:
			fights += 1
			seconds += fight[1]
			timeouts += int(fight[2])
			var bucket: Array = by_round.get_or_add(fight[0], [0, 0.0])
			bucket[0] += 1
			bucket[1] += fight[1]
		for team: Array in report.teams:
			var won: bool = team[1] == 1
			profile_entries[team[0]] = profile_entries.get(team[0], 0) + 1
			if won:
				profile_wins[team[0]] = profile_wins.get(team[0], 0) + 1
			for id: StringName in team[3]:
				species_all[id] = species_all.get(id, 0) + 1
				if won:
					species_won[id] = species_won.get(id, 0) + 1
			for key: String in team[2]:
				cards_all[key] = cards_all.get(key, 0) + 1
				if won:
					cards_won[key] = cards_won.get(key, 0) + 1
	rounds.sort()
	print("Partidas: %d, combates: %d" % [_reports.size(), fights])
	var fluid := 0.0
	var stolen := 0.0
	var cards := 0.0
	var team_rounds := 0.0
	var banners_all := {}
	var banners_won := {}
	for report in _reports:
		for amount: int in report.stolen:
			stolen += amount
		for team: Array in report.teams:
			fluid += team[4]
			cards += team[2].size() / 2.0
			team_rounds += team[5]
			banners_all[team[6]] = banners_all.get(team[6], 0) + 1
			banners_won[team[6]] = banners_won.get(team[6], 0) + int(team[1] == 1)
	print("Duración media: %.1f s (meta 50 a 90)" % (seconds / fights))
	print("Por equipo y ronda: %.1f de líquido en clones, %.1f robado, %.2f cartas (meta 1 a 2)" % [fluid / team_rounds, stolen / team_rounds, cards / team_rounds])
	print("Estandartes: veces que ganan por cada aparición (x1 es parejo):")
	for id: StringName in banners_all:
		print("  %-14s x%.2f  (%d)" % [id, 8.0 * banners_won[id] / banners_all[id], banners_all[id]])
	print("Llegan al límite: %.1f%% (meta < 10%%)" % (100.0 * timeouts / fights))
	print("Rondas: mediana %d, p10 %d, p90 %d (meta 6 a 9)" % [
		rounds[rounds.size() / 2], rounds[rounds.size() / 10], rounds[rounds.size() * 9 / 10]])
	print("Duración por ronda:")
	for r: int in by_round:
		print("  %2d: %.1f s" % [r, by_round[r][1] / by_round[r][0]])
	print("Victorias por perfil (meta < 35%, 25% es parejo):")
	for profile: String in profile_entries:
		print("  %s: %.1f%%" % [profile, 100.0 * profile_wins.get(profile, 0) / _reports.size()])
	print("Especies: veces que ganan por cada aparición (x1 es parejo):")
	for id: StringName in species_all:
		print("  %-14s x%.2f  (%d)" % [id, 8.0 * species_won.get(id, 0) / species_all[id], species_all[id]])
	print("Cartas: veces en ganadores, comparadas con las de su tipo y rareza (x1 es parejo):")
	var keys := cards_all.keys()
	# Las épicas salen más tarde, cuando quedan menos equipos: compararlas con las comunes engaña.
	var group_all := {}
	var group_won := {}
	for key: String in keys:
		var group := _group(key)
		group_all[group] = group_all.get(group, 0) + cards_all[key]
		group_won[group] = group_won.get(group, 0) + cards_won.get(key, 0)
	var ratio := func(key: String) -> float:
		var group := _group(key)
		return (float(cards_won.get(key, 0)) / cards_all[key]) / (float(group_won[group]) / group_all[group])
	print("Estadísticas: mejoras en ganadores, comparadas con las de su rareza (x1 es parejo):")
	for stat in Stats.COUNT:
		var won := 0.0
		var expected := 0.0
		for key: String in keys:
			if key.begins_with("+") and key.ends_with(Stats.SHORT[stat]):
				won += cards_won.get(key, 0)
				expected += cards_all[key] * float(group_won[_group(key)]) / group_all[_group(key)]
		print("  %-14s x%.2f" % [Stats.NAMES[stat], won / expected])
	keys.sort_custom(func(a: String, b: String) -> bool: return ratio.call(a) > ratio.call(b))
	for key: String in keys:
		print("  %-14s x%.2f  (%d elegidas)" % [key, ratio.call(key), cards_all[key]])
	quit()


## Mejora o desventaja, y su rareza.
func _group(key: String) -> String:
	var b := GameData.balance
	if key[0] == "+":
		return "mejora %d" % b.boon_amounts.find(key.to_int())
	if key[0] == "-":
		return "desventaja %d" % b.drawback_amounts.find(-key.to_int())
	if GameData.ABILITY_IDS.has(StringName(key)):
		return "mejora %d" % GameData.ability(key).rarity
	return "desventaja %d" % GameData.drawback(key).rarity


## Reparte las partidas en procesos: los hilos compiten por los recursos compartidos.
func _run_workers(matches: int) -> void:
	var count := clampi(OS.get_processor_count() - 2, 1, matches)
	var pids: Array[int] = []
	var paths: Array[String] = []
	for i in count:
		var path := OS.get_user_data_dir().path_join("simulation_%d_%d.dat" % [OS.get_process_id(), i])
		paths.append(path)
		pids.append(OS.create_process(OS.get_executable_path(), ["--headless", "--path",
			ProjectSettings.globalize_path("res://"), "-s", "res://tools/simulate_matches.gd", "--",
			"worker", str(matches * i / count), str(matches * (i + 1) / count), path]))
	while pids.any(func(pid: int) -> bool: return OS.is_process_running(pid)):
		OS.delay_msec(100)
	for path in paths:
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			printerr("Un proceso no terminó: ", path)
			continue
		_reports.append_array(file.get_var())
		file.close()
		DirAccess.remove_absolute(path)


func _work(from: int, to: int, path: String) -> void:
	var reports: Array[Dictionary] = []
	for index in range(from, to):
		reports.append(_play(index))
	FileAccess.open(path, FileAccess.WRITE).store_var(reports)


func _play(index: int) -> Dictionary:
	var manager := MatchManager.new(index, false)
	var fights: Array = []
	while not manager.is_over() and manager.round_number < 60:
		manager.begin_round()
		manager.resolve_round()
		fights.append([manager.round_number, manager.result.seconds(), manager.result.timed_out])
	return {
		"rounds": manager.round_number,
		"fights": fights,
		"stolen": manager.teams.map(func(t: TeamState) -> int: return t.fluid_stolen),
		"teams": manager.teams.map(func(t: TeamState) -> Array:
			return [t.profile.display_name, t.placement, t.card_keys,
				t.units.map(func(u: UnitState) -> StringName: return u.species.id), t.fluid_spent, t.rounds_played, t.units[0].banner]),
	}
