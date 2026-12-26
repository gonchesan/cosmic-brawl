extends SceneTree
## godot --headless --path . -s res://tools/simulate_captain.gd -- [partidas] [tanda] [tandas]
## Compara al capitán automático con jugadores simulados en los mismos combates: el equipo del
## jugador y sus rivales salen de partidas entre IA, así llevan cartas y formaciones reales.

const PILOTS: Array[String] = ["automatico", "simple", "habil", "huidor"]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var matches := int(args[0]) if args.size() > 0 else 12
	var shard := int(args[1]) if args.size() > 1 else 0
	var shards := int(args[2]) if args.size() > 2 else 1
	# Por piloto y alcance: [combates, ganados, segundos, llegan al límite, capitán vivo].
	var totals := {}
	for index in matches:
		if index % shards != shard:
			continue
		var manager := MatchManager.new(5000 + index, false)
		while not manager.is_over() and manager.round_number < 40:
			manager.begin_round()
			for pairing in manager.pairings:
				var reach := "distancia" if pairing.home.units[0].species.is_ranged() else "cuerpo"
				for pilot in PILOTS:
					var result := _fight(pairing, pilot)
					var row: Array = totals.get_or_add("%s %s" % [pilot, reach], [0, 0, 0.0, 0, 0])
					row[0] += 1
					row[1] += int(result.winner == 0)
					row[2] += result.seconds()
					row[3] += int(result.timed_out)
					row[4] += int(result.fighters[0].alive())
			manager.resolve_round()
	for key: String in totals:
		var row: Array = totals[key]
		print("DATO %s %d %d %.1f %d %d" % [key, row[0], row[1], row[2], row[3], row[4]])
	quit()


func _fight(pairing: MatchManager.Pairing, pilot: String) -> CombatSim.Result:
	if pilot == "automatico":
		return CombatSim.run(pairing.home.units, pairing.away.units)
	var sim := CombatSim.new()
	sim.setup(pairing.home.units, pairing.away.units)
	sim.control_captain()
	while not sim.is_over():
		sim.advance(CaptainPilot.play(sim, pilot))
	return sim.finish()
