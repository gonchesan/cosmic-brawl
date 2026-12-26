extends SceneTree
## godot --headless --path . -s res://tests/run_tests.gd

var _checks := 0
var _failures := 0


func _init() -> void:
	for method in get_method_list():
		var method_name: String = method.name
		if method_name.begins_with("test_"):
			var before := _failures
			call(method_name)
			print("%s %s" % ["ok   " if _failures == before else "FALLA", method_name])
	print("%d comprobaciones, %d fallas" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("  - ", message)


func near(actual: float, expected: float, message: String, tolerance := 0.01) -> void:
	check(absf(actual - expected) <= tolerance, "%s: %f, se esperaba %f" % [message, actual, expected])


func unit(species: StringName, slot: Vector2i, points := 12, abilities: Array[StringName] = [],
		drawbacks: Array[StringName] = []) -> UnitState:
	var u := UnitState.new()
	u.species = GameData.species(species)
	u.stats = [points, points, points, points, points]
	u.slot = slot
	u.abilities = abilities
	u.drawbacks = drawbacks
	return u


func fight(a: Array[UnitState], b: Array[UnitState]) -> CombatSim.Result:
	return CombatSim.run(a, b, true)


func casts(result: CombatSim.Result, id: StringName) -> Array:
	return result.events.filter(func(e: Dictionary) -> bool: return e.type == "ability" and e.id == id)


func sim_for(a: Array[UnitState], b: Array[UnitState]) -> CombatSim:
	var sim := CombatSim.new()
	sim.setup(a, b)
	return sim


func player_team(seed_value := 5) -> TeamState:
	var manager := MatchManager.new(seed_value)
	manager.choose_captain(0)
	return manager.player()


func test_data_loads() -> void:
	for id in GameData.SPECIES_IDS:
		check(GameData.species(id).id == id, "especie %s" % id)
	for id in GameData.ABILITY_IDS:
		check(GameData.ability(id).id == id and GameData.ability(id).rarity > 0, "habilidad %s" % id)
	for id in GameData.DRAWBACK_IDS:
		check(GameData.drawback(id).id == id, "desventaja %s" % id)
	for id in GameData.PROFILE_IDS:
		check(GameData.profile(id).stat_weights.size() == 5, "perfil %s" % id)


func test_gdd_formulas() -> void:
	var u := unit(&"ant", Vector2i.ZERO)
	near(u.max_hp(), 440, "vida")
	near(u.attack_damage(), 34, "ataque")
	near(u.damage_reduction(), 0.23, "defensa")
	near(u.attacks_per_second(), 0.74, "velocidad")
	near(u.cooldown_reduction(), 0.12, "energía")
	near(unit(&"wasp", Vector2i.ZERO).attack_damage(), 27.2, "ataque a distancia")
	check(GameData.balance.loss_damage(5, 3) == 16, "daño del ejemplo")


func test_generator() -> void:
	var rng := RandomNumberGenerator.new()
	for i in 500:
		for points: int in [60, 64, 68, 75]:
			var u := UnitGenerator.generate(rng, points, i)
			check(u.total_points() == points, "suma %d" % points)
			for value in u.stats:
				check(value >= 5 and value <= 25, "rango inicial")


func test_starting_teams() -> void:
	for s in 60:
		var manager := MatchManager.new(s)
		check(manager.captain_options.size() == 3, "3 capitanes")
		manager.choose_captain(s % 3)
		for team in manager.teams:
			var ranged := team.units.filter(func(u: UnitState) -> bool: return u.species.is_ranged()).size()
			check(team.units.size() == 3 and ranged >= 1 and ranged <= 2, "alcances mezclados")
			check(team.units[0].is_captain and team.units[0].total_points() == 75, "capitán")


func test_hex_grid() -> void:
	for cell in HexGrid.CELL_COUNT:
		for side in 2:
			if HexGrid.cell_to_formation(cell, side).y >= 0:
				check(HexGrid.formation_to_cell(HexGrid.cell_to_formation(cell, side), side) == cell, "ida y vuelta")
		for other in HexGrid.CELL_COUNT:
			check(HexGrid.distance(cell, other) == HexGrid.distance(35 - cell, 35 - other), "simetría")
	check(HexGrid.neighbors(14).size() == 6, "6 vecinos")
	var blocked := PackedByteArray()
	blocked.resize(36)
	for n in HexGrid.neighbors(0):
		blocked[n] = 1
	check(HexGrid.next_step(0, 35, 1, blocked) == -1, "encerrado")


func test_move_units() -> void:
	var team := player_team()
	var a := team.units[0]
	var b := team.units[1]
	var old := a.slot
	var target := b.slot
	team.move_unit(a, target)
	check(a.slot == target and b.slot == old, "intercambio")
	team.move_unit(a, Vector2i(0, 3))
	check(a.slot == target, "no sale de su mitad")


func test_stat_cards() -> void:
	var u := unit(&"ant", Vector2i.ZERO)
	Card.make_stat(Card.Rarity.EPIC, Stats.HP, true).apply(u)
	check(u.stats[0] == 27, "+15")
	Card.make_stat(Card.Rarity.EPIC, Stats.HP, true).apply(u)
	check(u.stats[0] == 40, "tope 40")
	check(not Card.make_stat(Card.Rarity.COMMON, Stats.HP, true).can_apply(u), "al máximo")
	var down := Card.make_stat(Card.Rarity.EPIC, Stats.ATTACK, false)
	down.apply(u)
	check(u.stats[1] == 7, "-5")
	down.apply(u)
	check(u.stats[1] == 2 and not down.can_apply(u), "sin puntos")


func test_ability_and_special_cards() -> void:
	var u := unit(&"ant", Vector2i.ZERO)
	check(not Card.make_special(&"lethargic").can_apply(u), "requiere habilidad")
	Card.make_ability(&"leap").apply(u)
	check(not Card.make_ability(&"leap").can_apply(u), "habilidad repetida")
	check(Card.make_special(&"lethargic").can_apply(u), "ya tiene habilidad")
	Card.make_ability(&"acid").apply(u)
	check(Card.make_ability(&"frenzy").needs_replacement(u), "sin espacio")
	Card.make_ability(&"frenzy").apply(u, 0)
	check(u.abilities[0] == &"frenzy" and u.abilities[1] == &"acid", "reemplazo")
	Card.make_special(&"scent").apply(u)
	check(not Card.make_special(&"scent").can_apply(u), "no se acumula")


func test_pact_needs_both_halves() -> void:
	var u := unit(&"ant", Vector2i.ZERO)
	var up := Card.make_stat(Card.Rarity.RARE, Stats.HP, true)
	var pact := Pact.make(up, Card.make_stat(Card.Rarity.RARE, Stats.ATTACK, false))
	pact.apply(u)
	check(u.stats[0] == 22 and u.stats[1] == 9, "las dos mitades van a la misma unidad")
	check(pact.can_apply(u), "puede repetir en la ronda siguiente")
	u.stats[1] = 3
	check(not pact.can_apply(u), "no puede pagar")
	u.stats[1] = 12
	u.stats[0] = 40
	check(not pact.can_apply(u), "no puede mejorar")
	var fresh := unit(&"ant", Vector2i.ZERO)
	var lethargic := Card.make_special(&"lethargic")
	check(not Pact.make(Card.make_stat(Card.Rarity.RARE, Stats.HP, true), lethargic).can_apply(fresh), "aletargado sin habilidad")
	check(Pact.make(Card.make_ability(&"leap"), lethargic).can_apply(fresh), "la habilidad ganada alcanza")
	check(fresh.abilities.is_empty(), "consultar no cambia la unidad")
	for rarity in 3:
		check(GameData.balance.drawback_amounts[rarity] * 2 < GameData.balance.boon_amounts[rarity], "el costo es menor que la mitad")


func test_offers() -> void:
	var early := GameData.balance.rarity_early.duplicate()
	for s in 200:
		var team := player_team(s)
		for r in range(1, 21):
			var offer := CardSystem.offer_pacts(team, r)
			check(offer.size() == 3, "3 pactos")
			if r == 2:
				check(offer.any(func(p: Pact) -> bool: return p.boon.kind == Card.Kind.ABILITY), "habilidad en ronda 2")
			var keys := {}
			for pact in offer:
				keys[[pact.boon.stat, pact.boon.ref_id]] = true
				check(not pact.boon.is_drawback() and pact.drawback.is_drawback(), "mejora y costo")
				check(pact.drawback.rarity <= pact.boon.rarity, "rareza del costo")
				check(pact.boon.stat < 0 or pact.boon.stat != pact.drawback.stat, "no sube y baja el mismo stat")
				check(not CardSystem.valid_targets(pact, team).is_empty(), "objetivo válido")
			check(keys.size() == 3, "mejoras distintas")
			var chosen: Pact = offer[r % 3]
			CardSystem.apply_pact(chosen, CardSystem.valid_targets(chosen, team)[0], team, r)
			check(team.card_keys.size() == r * 2, "registra las dos mitades")
			for u in team.units:
				for value in u.stats:
					check(value >= 1 and value <= 40, "rango 1 a 40")
	check(GameData.balance.rarity_early == early, "la tabla de rarezas no cambia")


## Vence el reloj con nada elegido, mirando el tablero, con carta, con unidad y con reemplazo decidido.
func test_timeout_finishes_choice() -> void:
	for s in 20:
		for stage in 5:
			var team := player_team(s)
			for u in team.units:
				u.abilities = [&"leap", &"acid"] as Array[StringName]
			var offer: Array[Pact] = [Pact.make(Card.make_ability(&"frenzy"), Card.make_stat(Card.Rarity.EPIC, Stats.ATTACK, false)),
				Pact.make(Card.make_ability(&"shell"), Card.make_stat(Card.Rarity.RARE, Stats.SPEED, false))]
			for u in team.units:
				u.stats.fill(12)
			team.units[2].stats[Stats.ATTACK] = 1
			var panel := CardPanel.new()
			var confirms := [0]
			panel.confirmed.connect(func() -> void: confirms[0] += 1)
			panel.open(offer, team)
			if stage == 1:
				panel.toggle_peek()
			if stage >= 2:
				panel.pick_card_at(0)
			if stage >= 3:
				panel.pick_unit(team.units[1])
			if stage == 4:
				panel.replace_index = 1
				panel._replace_chosen = true
			panel.finish_at_random(team.rng)
			check(confirms[0] == 1 and not panel.is_peeking(), "confirma una vez")
			check(panel.pact != null and panel.pact.can_apply(panel.unit), "carta y unidad válidas")
			check(panel.replace_index in [0, 1] and panel._replace_chosen, "decide el reemplazo")
			check(stage < 2 or panel.pact == offer[0], "respeta la carta")
			check(stage < 3 or panel.unit == team.units[1], "respeta la unidad")
			check(stage < 4 or panel.replace_index == 1, "respeta el reemplazo")
			panel.free()


func test_phase_timer() -> void:
	var timer := PhaseTimer.new()
	var fired := [0]
	timer.timeout.connect(func() -> void: fired[0] += 1)
	timer.start(1.0)
	timer._process(0.6)
	check(fired[0] == 0 and timer.visible, "sigue corriendo")
	timer._process(0.6)
	timer._process(0.6)
	check(fired[0] == 1 and not timer.visible, "vence una sola vez")
	timer.start(1.0)
	timer.stop()
	timer._process(2.0)
	check(fired[0] == 1, "detenido no vence")
	timer.free()


func test_combat_is_fair_and_deterministic() -> void:
	var mirror := fight([unit(&"ant", Vector2i(2, 0))], [unit(&"ant", Vector2i(2, 0))])
	check(mirror.winner == -1 and mirror.survivors == [0, 0], "espejo termina en empate")
	var a := player_team(3).units
	var b := player_team(4).units
	var first := fight(a, b)
	check(str(first.events) == str(fight(a, b).events), "mismo combate")
	check(CombatSim.run(a, b).ticks == first.ticks, "grabar no cambia el resultado")


func test_no_shared_cells() -> void:
	for s in 40:
		var sim := sim_for(player_team(s).units, player_team(s + 100).units)
		while sim.tick < 900 and sim._count_alive(0) > 0 and sim._count_alive(1) > 0:
			sim.step()
			var seen := {}
			for f in sim.fighters:
				if f.alive():
					check(not seen.has(f.cell), "celda compartida")
					seen[f.cell] = true


func test_movement_speed() -> void:
	var normal := fight([unit(&"ant", Vector2i(2, 2))], [unit(&"wasp", Vector2i(2, 2))])
	var slow := fight([unit(&"ant", Vector2i(2, 2), 12, [], [&"heavy_legs"])], [unit(&"wasp", Vector2i(2, 2))])
	var steps := func(r: CombatSim.Result) -> Array:
		return r.events.filter(func(e: Dictionary) -> bool: return e.type == "move" and e.unit == 0)
	var n: Array = steps.call(normal)
	var s: Array = steps.call(slow)
	check(n[1].tick - n[0].tick == 10, "2 celdas por segundo")
	check(s[1].tick - s[0].tick == 13, "20% más lento")


func test_overtime_and_limit() -> void:
	var tank := func() -> UnitState:
		var u := unit(&"ant", Vector2i(2, 0), 1)
		u.stats[Stats.HP] = 40
		u.stats[Stats.DEFENSE] = 40
		return u
	var strong: UnitState = tank.call()
	strong.stats[Stats.ATTACK] = 3
	var result := fight([strong], [tank.call()])
	check(result.timed_out and result.ticks == 900, "llega a 45 s")
	check(result.winner == 0, "gana el de más vida")
	var sim := sim_for([unit(&"ant", Vector2i.ZERO)], [unit(&"ant", Vector2i.ZERO)])
	sim.tick = 800
	near(sim._overtime(), 2.0, "daño a los 40 s")


func test_every_ability() -> void:
	for id in GameData.ABILITY_IDS:
		var with_ability := fight([unit(&"ant", Vector2i(2, 0), 14, [id]), unit(&"ant", Vector2i(3, 0), 14)],
			[unit(&"ant", Vector2i(2, 0), 14), unit(&"wasp", Vector2i(3, 2), 14)])
		var plain := fight([unit(&"ant", Vector2i(2, 0), 14), unit(&"ant", Vector2i(3, 0), 14)],
			[unit(&"ant", Vector2i(2, 0), 14), unit(&"wasp", Vector2i(3, 2), 14)])
		var used := casts(with_ability, id)
		check(not used.is_empty(), "%s se usa" % id)
		check(str(with_ability.events) != str(plain.events), "%s cambia el combate" % id)
		var half := GameData.ability(id).cooldown * 0.86 * 0.5 * 20
		check(not used.is_empty() and used[0].tick >= int(half), "%s respeta el cooldown inicial" % id)


## Un combate armado a mano: la unidad 0 usa la habilidad apenas empieza.
func cast_now(id: StringName, enemies: Array[UnitState], slot := Vector2i(2, 0)) -> CombatSim:
	var sim := sim_for([unit(&"ant", slot, 12, [id])], enemies)
	sim.fighters[0].abilities[0].remaining = 0
	for f in sim.fighters:
		f.attack_timer = 999
	sim.step()
	return sim


func test_ability_effects() -> void:
	var hit := 34.0 * (1.0 - 12.0 / 52.0)
	var sim := cast_now(&"charge", [unit(&"ant", Vector2i(3, 0))])
	near(sim.fighters[1].max_hp - sim.fighters[1].hp, hit * 1.5, "embestida")
	check(sim.fighters[1].stunned_until == 21, "aturde 1 s")
	sim = cast_now(&"leap", [unit(&"ant", Vector2i(3, 0)), unit(&"wasp", Vector2i(3, 2))])
	near(sim.fighters[2].max_hp - sim.fighters[2].hp, hit * 1.3, "salto al más lejano")
	check(HexGrid.distance(sim.fighters[0].cell, sim.fighters[2].cell) == 1, "cae al lado")
	sim = cast_now(&"shell", [unit(&"ant", Vector2i(3, 0))])
	near(sim.fighters[0].shield, 88, "escudo")
	sim._hit(sim.fighters[1], sim.fighters[0], 1.0)
	sim._resolve_pending()
	near(sim.fighters[0].hp, 440, "el escudo absorbe")
	sim = cast_now(&"taunt", [unit(&"ant", Vector2i(3, 0))])
	check(sim.fighters[1].taunter == sim.fighters[0] and sim.fighters[1].taunted_until == 61, "provoca 3 s")
	sim = cast_now(&"acid", [unit(&"ant", Vector2i(3, 0)), unit(&"ant", Vector2i(4, 0)), unit(&"ant", Vector2i(0, 2))])
	near(sim.fighters[2].max_hp - sim.fighters[2].hp, hit * 1.8, "ácido en área")
	near(sim.fighters[3].hp, 440, "ácido fuera del área")
	sim = cast_now(&"volley", [unit(&"ant", Vector2i(1, 0)), unit(&"ant", Vector2i(2, 0)),
		unit(&"ant", Vector2i(3, 0)), unit(&"ant", Vector2i(4, 0))])
	check(sim.fighters.filter(func(f: CombatSim.Fighter) -> bool: return f.hp < 440).size() == 3, "ráfaga a 3")
	sim = cast_now(&"jelly", [unit(&"ant", Vector2i(3, 0))])
	check(sim.fighters[0].abilities[0].remaining <= 0, "la jalea espera a un herido")
	sim.fighters[0].hp = 100
	sim.step()
	near(sim.fighters[0].hp, 166, "cura 15%")
	sim = cast_now(&"frenzy", [unit(&"ant", Vector2i(3, 0))])
	near(sim.fighters[0].haste, 0.6, "frenesí")
	check(sim.fighters[0].haste_until == 101, "dura 5 s")


func test_special_drawbacks() -> void:
	var enemy: Array[UnitState] = [unit(&"ant", Vector2i(3, 0))]
	var sim := sim_for([unit(&"ant", Vector2i(2, 0), 12, [&"charge"], GameData.DRAWBACK_IDS)], enemy)
	var f := sim.fighters[0]
	check(f.wake_tick == 20, "despertar lento")
	near(f.damage_taken, 1.06 * 1.05, "daño recibido")
	near(f.bleed * 20, 3.52, "parásitos por segundo")
	near(f.abilities[0].cooldown, 8 * 0.88 * 1.12 * 20, "aletargado")
	# El que huele es elegido aunque haya otro más cerca.
	sim = sim_for([unit(&"ant", Vector2i(2, 0))],
		[unit(&"ant", Vector2i(3, 0)), unit(&"ant", Vector2i(3, 1), 12, [], [&"scent"])])
	check(sim._pick_target(sim.fighters[0]) == sim.fighters[2], "olor delator")
	var late := fight([unit(&"ant", Vector2i(2, 0), 12, [], [&"slow_start"])], enemy)
	var own := late.events.filter(func(e: Dictionary) -> bool: return e.unit == 0 and e.type in ["attack", "move"])
	check(own[0].tick == 21, "actúa después de 1 s")


func test_full_matches() -> void:
	for s in 25:
		var manager := MatchManager.new(s, false)
		var previous := {}
		while not manager.is_over() and manager.round_number < 60:
			var alive := manager.alive_teams()
			manager.begin_round()
			var fought := {}
			for p in manager.pairings:
				check(p.home != p.away, "no pelea contra sí mismo")
				if alive.size() >= 3:
					check(previous.get(p.home.id, -1) != p.away.id, "no repite rival")
				fought[p.home.id] = p.away.id
				if not p.is_ghost:
					fought[p.away.id] = p.home.id
			check(fought.size() == alive.size(), "todos pelean una vez")
			previous = fought
			var before := {}
			for t in alive:
				before[t.id] = t.life
				check(t.units.size() == (5 if manager.round_number >= 8 else (4 if manager.round_number >= 4 else 3)), "tamaño del equipo")
				var slots := {}
				for u in t.units:
					slots[u.slot] = true
				check(slots.size() == t.units.size(), "formación sin choques")
			manager.resolve_round()
			for p in manager.pairings:
				if p.is_ghost and p.result.winner == 0:
					var own: Array = manager.pairings.filter(func(q: MatchManager.Pairing) -> bool:
						return not q.is_ghost and (q.home == p.away or q.away == p.away))
					var lost: int = 0
					for q: MatchManager.Pairing in own:
						if q.result.winner >= 0 and [q.home, q.away][q.result.winner] != p.away:
							lost = q.damage
					check(p.away.life == maxi(before[p.away.id] - lost, 0), "la copia no quita vida")
		check(manager.is_over(), "la partida termina")
		var places := manager.teams.map(func(t: TeamState) -> int: return t.placement)
		places.sort()
		check(places == range(1, 9), "posiciones 1 a 8: %s" % [places])


func test_same_seed_same_match() -> void:
	var play := func() -> String:
		var manager := MatchManager.new(77, false)
		while not manager.is_over():
			manager.begin_round()
			manager.resolve_round()
		return str(manager.teams.map(func(t: TeamState) -> Array: return [t.placement, t.life, t.card_log]))
	check(play.call() == play.call(), "misma semilla")


## Combate con el capitán en manos del jugador. `slot` es su lugar de salida.
func live(enemies: Array[UnitState], species: StringName = &"ant", abilities: Array[StringName] = [],
		drawbacks: Array[StringName] = [], slot := Vector2i(2, 0)) -> CombatSim:
	var captain := unit(species, slot, 12, abilities, drawbacks)
	captain.is_captain = true
	var sim := CombatSim.new()
	sim.record = true
	sim.setup([captain], enemies)
	sim.control_captain()
	for ability in sim.captain.abilities:
		ability.remaining = 0
	return sim


func press(sim: CombatSim, steps: int, move := Vector2.ZERO, attack := false, cast := -1) -> void:
	for i in steps:
		if not sim.is_over():
			sim.advance(CaptainInput.create(move, attack, cast))


func events(sim: CombatSim, type: String) -> Array:
	return sim.result().events.filter(func(e: Dictionary) -> bool: return e.type == type)


## Un enemigo que no actúa, para probar golpes y distancias.
func dummy(slot: Vector2i) -> UnitState:
	return unit(&"ant", slot, 12)


func freeze(sim: CombatSim) -> void:
	for f in sim.fighters:
		if f != sim.captain:
			f.wake_tick = 99999


func test_ability_cooldown_matches_simulator() -> void:
	for id in GameData.ABILITY_IDS:
		for points: int in [1, 12, 40]:
			for drawbacks: Array in [[], [&"lethargic"]]:
				var u := unit(&"ant", Vector2i(2, 0), points, [id])
				u.drawbacks.assign(drawbacks)
				var sim := sim_for([u], [dummy(Vector2i(0, 2))])
				near(sim.fighters[0].abilities[0].cooldown, u.ability_cooldown(id) * 20.0, "cooldown de %s" % id)
	near(unit(&"ant", Vector2i.ZERO).ability_cooldown(&"charge"), 8 * 0.88, "embestida con 12 de Energía")


func test_captain_input_encoding() -> void:
	for turn in 8:
		var input := CaptainInput.create(Vector2.from_angle(turn * PI / 4.0 + 0.2), turn % 2 == 0, turn % 3 - 1)
		var copy := CaptainInput.decode(input.encode())
		check(copy.move.is_equal_approx(input.move) and copy.attack == input.attack and copy.cast == input.cast, "entrada %d" % turn)
	check(CaptainInput.decode(CaptainInput.new().encode()).move == Vector2.ZERO, "entrada vacía")


func test_captain_moves_freely() -> void:
	var sim := live([dummy(Vector2i(0, 2))])
	freeze(sim)
	var start := sim.captain_position
	press(sim, 20, Vector2(1, 1))
	near(start.distance_to(sim.captain_position), GameData.balance.captain_speed, "un segundo en diagonal", 0.02)
	var slow := live([dummy(Vector2i(0, 2))], &"ant", [], [&"heavy_legs"])
	freeze(slow)
	start = slow.captain_position
	press(slow, 20, Vector2.RIGHT)
	near(start.distance_to(slow.captain_position), GameData.balance.captain_speed * 0.8, "patas pesadas", 0.02)
	var sleepy := live([dummy(Vector2i(0, 2))], &"ant", [], [&"slow_start"])
	start = sleepy.captain_position
	press(sleepy, 19, Vector2.RIGHT, true)
	check(sleepy.captain_position == start and events(sleepy, "swing").is_empty(), "dormido no actúa")


## Camina al azar entre muchas unidades: nunca sale, nunca comparte celda y no se encima sobre quien está quieto.
func test_captain_stays_inside() -> void:
	var rng := RandomNumberGenerator.new()
	for s in 30:
		rng.seed = s
		var sim := CombatSim.new()
		sim.setup(player_team(s).units, player_team(s + 50).units)
		sim.control_captain()
		if s % 2 == 0:
			freeze(sim)
		var direction := Vector2.ZERO
		while not sim.is_over() and sim.captain.alive():
			if sim.tick % 12 == 0:
				direction = Vector2.from_angle(rng.randf() * TAU)
			sim.advance(CaptainInput.create(direction, rng.randf() < 0.3))
			check(absf(sim.captain_position.x) <= CombatSim.BOUNDS.x + 0.001 and absf(sim.captain_position.y) <= CombatSim.BOUNDS.y + 0.001, "dentro del tablero")
			var seen := {}
			for f in sim.fighters:
				if f.alive():
					check(not seen.has(f.cell), "celda compartida con el capitán")
					seen[f.cell] = true
					if s % 2 == 0 and f != sim.captain:
						var room := CombatSim.ENEMY_SPACING if f.side == 1 else CombatSim.ALLY_SPACING
						check(sim.captain_position.distance_to(sim.position_of(f)) >= room - 0.02, "no se encima")
			if s % 2 == 0 and sim.tick > 400:
				break


func test_captain_swing() -> void:
	# La celda (3, 0) rival es la 14: arriba a la derecha de la 20, donde sale el capitán.
	var sim := live([dummy(Vector2i(3, 0))])
	freeze(sim)
	var enemy := sim.fighters[1]
	press(sim, 1, Vector2.DOWN, true)
	near(enemy.hp, 440, "de espaldas no pega")
	press(sim, 8)
	press(sim, 1, Vector2.UP, true)
	near(440 - enemy.hp, 34.0 * 40.0 / 52.0, "golpe al frente")
	press(sim, 20, Vector2.ZERO, true)
	check(events(sim, "damage").size() == 1, "respeta la velocidad de ataque")
	press(sim, 8, Vector2.ZERO, true)
	check(events(sim, "damage").size() == 2, "mantener encadena")
	var pair := live([dummy(Vector2i(3, 0)), dummy(Vector2i(2, 0))])
	freeze(pair)
	press(pair, 1, Vector2.UP, true)
	check(events(pair, "damage").size() == 2, "el arco alcanza a dos")
	near(440 - minf(pair.fighters[1].hp, pair.fighters[2].hp), 34.0 * 40.0 / 52.0, "daño completo al primero")
	near(440 - maxf(pair.fighters[1].hp, pair.fighters[2].hp), 34.0 * 40.0 / 52.0 * GameData.balance.captain_cleave, "daño reducido al segundo")
	var archer := live([dummy(Vector2i(3, 0)), dummy(Vector2i(3, 2))], &"wasp", [], [], Vector2i(2, 2))
	freeze(archer)
	press(archer, 1, Vector2.UP, true)
	check(archer.fighters[1].hp < 440 and archer.fighters[2].hp == 440, "el disparo da al primero")


func test_captain_dodges() -> void:
	for species: StringName in [&"ant", &"wasp"]:
		var still := live([unit(species, Vector2i(3, 0))])
		press(still, 15)
		check(events(still, "windup").size() == 1 and events(still, "miss").is_empty() and still.captain.hp < 440, "%s: quieto recibe el golpe" % species)
		var away := live([unit(species, Vector2i(3, 0))])
		press(away, 15, Vector2(1, 1) if species == &"wasp" else Vector2.DOWN)
		check(events(away, "miss").size() == 1 and away.captain.hp == 440, "%s: moverse lo esquiva" % species)
	var stunned := live([dummy(Vector2i(3, 0))])
	press(stunned, 3)
	stunned.fighters[1].stunned_until = 30
	press(stunned, 20)
	check(stunned.captain.hp == 440, "aturdir corta el golpe avisado")


func test_captain_abilities() -> void:
	var hit := 34.0 * 40.0 / 52.0
	for id in GameData.ABILITY_IDS:
		var sim := live([dummy(Vector2i(3, 0)), dummy(Vector2i(4, 0))], &"ant", [id])
		freeze(sim)
		sim.captain.hp = 200
		press(sim, 1, Vector2.UP, false, 0)
		check(events(sim, "ability").size() == 1, "%s se lanza a mano" % id)
		check(sim.captain.abilities[0].remaining > 100, "%s gasta el cooldown" % id)
		press(sim, 1, Vector2.ZERO, false, 0)
		check(events(sim, "ability").size() == 1 and events(sim, "denied").size() <= 1, "%s espera el cooldown" % id)
	for id: StringName in [&"charge", &"acid", &"volley"]:
		var behind := live([dummy(Vector2i(3, 0))], &"ant", [id])
		freeze(behind)
		press(behind, 1, Vector2.DOWN, false, 0)
		check(events(behind, "ability").is_empty() and behind.captain.abilities[0].remaining <= 0.0, "%s no se gasta sin objetivo al frente" % id)
		check(events(behind, "denied").size() == 1, "%s avisa" % id)
	var dash := live([dummy(Vector2i(3, 2))], &"ant", [&"charge"], [], Vector2i(2, 0))
	freeze(dash)
	var from := dash.captain_position
	press(dash, 1, Vector2.UP, false, 0)
	near(440 - dash.fighters[1].hp, hit * 1.5, "embestida")
	check(dash.fighters[1].stunned_until == 21 and dash.captain_position.distance_to(from) > 1.5, "recorre y aturde")
	var leap := live([dummy(Vector2i(3, 0)), dummy(Vector2i(0, 2))], &"ant", [&"leap"])
	freeze(leap)
	press(leap, 1, Vector2.DOWN, false, 0)
	near(440 - leap.fighters[2].hp, hit * 1.3, "salto al más lejano")
	check(leap.captain_position == HexGrid.center(leap.captain.cell), "cae en una celda libre")


func test_captain_taunted() -> void:
	var sim := live([dummy(Vector2i(3, 0))])
	freeze(sim)
	sim.captain.taunter = sim.fighters[1]
	sim.captain.taunted_until = 40
	press(sim, 1, Vector2.DOWN, true)
	check(sim.fighters[1].hp < 440, "provocado pega a quien lo provocó")


func test_live_fight_replays() -> void:
	for s in 12:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var a := player_team(s).units
		var b := player_team(s + 20).units
		a[0].abilities = [&"charge", &"acid"] as Array[StringName]
		var sim := CombatSim.new()
		sim.record = true
		sim.setup(a, b)
		sim.control_captain()
		while not sim.is_over():
			sim.advance(CaptainInput.create(Vector2.from_angle(rng.randf() * TAU), rng.randf() < 0.5, rng.randi_range(-1, 1)))
		var played := sim.finish()
		var again := CombatSim.replay(a, b, sim.input_log)
		check(str(played.events) == str(again.events) and played.winner == again.winner, "repetir las entradas da lo mismo")


func test_fight_goes_on_without_captain() -> void:
	var captain := unit(&"ant", Vector2i(2, 0), 1)
	captain.is_captain = true
	var strong := unit(&"ant", Vector2i(3, 2), 40)
	var sim := CombatSim.new()
	sim.setup([captain, strong], [unit(&"ant", Vector2i(3, 0), 14)])
	sim.control_captain()
	while not sim.is_over():
		sim.advance(CaptainInput.new())
	check(not sim.captain.alive() and sim.finish().winner == 0, "los esbirros ganan sin el capitán")


func test_live_round() -> void:
	var manager := MatchManager.new(5)
	manager.choose_captain(0)
	manager.begin_round()
	var sim := manager.begin_live_fight()
	while not sim.is_over():
		sim.advance(CaptainInput.new())
	var pairing := manager.pairing_of(manager.player())
	pairing.result = sim.finish()
	manager.resolve_round()
	check(manager.pairings.all(func(p: MatchManager.Pairing) -> bool: return p.result != null), "todos los combates tienen resultado")
	var lost := 0 if pairing.result.winner != 1 else pairing.damage
	check(manager.player().life == 100 - lost, "la vida sale del combate en vivo")
