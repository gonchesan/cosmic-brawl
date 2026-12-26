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
	var total_all := 0
	var total_won := 0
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
			for key: String in team[2]:
				cards_all[key] = cards_all.get(key, 0) + 1
				total_all += 1
				if won:
					cards_won[key] = cards_won.get(key, 0) + 1
					total_won += 1
	rounds.sort()
	print("Partidas: %d, combates: %d" % [_reports.size(), fights])
	print("Duración media: %.1f s (meta 20 a 30)" % (seconds / fights))
	print("Llegan a 45 s: %.1f%% (meta < 10%%)" % (100.0 * timeouts / fights))
	print("Rondas: mediana %d, p10 %d, p90 %d (meta 14 a 16)" % [
		rounds[rounds.size() / 2], rounds[rounds.size() / 10], rounds[rounds.size() * 9 / 10]])
	print("Duración por ronda:")
	for r: int in by_round:
		print("  %2d: %.1f s" % [r, by_round[r][1] / by_round[r][0]])
	print("Victorias por perfil (meta < 35%, 25% es parejo):")
	for profile: String in profile_entries:
		print("  %s: %.1f%%" % [profile, 100.0 * profile_wins.get(profile, 0) / _reports.size()])
	print("Cartas: peso en ganadores / peso en todos:")
	var keys := cards_all.keys()
	var ratio := func(key: String) -> float:
		return (float(cards_won.get(key, 0)) / total_won) / (float(cards_all[key]) / total_all)
	keys.sort_custom(func(a: String, b: String) -> bool: return ratio.call(a) > ratio.call(b))
	for key: String in keys:
		print("  %-14s x%.2f  (%d elegidas)" % [key, ratio.call(key), cards_all[key]])
	quit()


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
		for p in manager.pairings:
			fights.append([manager.round_number, p.result.seconds(), p.result.timed_out])
	return {
		"rounds": manager.round_number,
		"fights": fights,
		"teams": manager.teams.map(func(t: TeamState) -> Array:
			return [t.profile.display_name, t.placement, t.card_keys]),
	}
