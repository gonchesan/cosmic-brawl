extends SceneTree
## godot --headless --path . -s res://tests/run_tests.gd [-- parte/partes]
## Con "2/4" corre solo la segunda de cuatro partes, para lanzarlas a la vez.

var _checks := 0
var _failures := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var shard := args[0].split("/") if not args.is_empty() else PackedStringArray(["1", "1"])
	var index := 0
	for method in get_method_list():
		var method_name: String = method.name
		if method_name.begins_with("test_"):
			index += 1
			if index % int(shard[1]) != int(shard[0]) % int(shard[1]):
				continue
			var before := _failures
			var started := Time.get_ticks_msec()
			call(method_name)
			print("%s %s (%.1f s)" % ["ok   " if _failures == before else "FALLA", method_name, (Time.get_ticks_msec() - started) / 1000.0])
	print("%d comprobaciones, %d fallas" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("  - ", message)


func near(actual: float, expected: float, message: String, tolerance := 0.01) -> void:
	check(absf(actual - expected) <= tolerance, "%s: %f, se esperaba %f" % [message, actual, expected])


## Especie sin rasgo, para medir las reglas comunes con números redondos.
func plain(id: StringName) -> SpeciesData:
	var data: SpeciesData = GameData.species(id).duplicate()
	data.trait_id = &""
	data.reach = 4 if data.is_ranged() else 1
	return data


func unit(species: StringName, slot: Vector2i, points := 12, abilities: Array[StringName] = [],
		drawbacks: Array[StringName] = []) -> UnitState:
	var u := UnitState.new()
	u.species = plain(species)
	# Sin Defensa, para medir los golpes con números redondos.
	u.stats = [points, points, 0, points, points]
	u.set_meta("slot", slot)
	u.abilities = abilities
	u.drawbacks = drawbacks
	return u


func fight(a: Array[UnitState], b: Array[UnitState]) -> CombatSim.Result:
	return sim_for(a, b, true).resolve()


func casts(result: CombatSim.Result, id: StringName) -> Array:
	return result.events.filter(func(e: Dictionary) -> bool: return e.type == "ability" and e.id == id)


## Enfrenta a dos equipos en el centro de una arena sin obstáculos. Las casillas de cada unidad son
## (columna, profundidad) y los dos frentes quedan pegados.
func sim_for(a: Array[UnitState], b: Array[UnitState], record := false) -> CombatSim:
	var sim := CombatSim.new()
	sim.record = record
	sim.setup([a, b])
	for f in sim.fighters:
		sim._set_occupied(f.cell, false)
		f.cell = -1
	for f in sim.fighters:
		if f.unit.has_meta("slot"):
			sim.put(f, cell_of(f.unit.get_meta("slot"), f.side))
		else:
			sim.put(f, HexGrid.nearest(Vector2(0, 3.0 if f.side == 0 else -3.0), sim._occupied))
	return sim


func cell_of(slot: Vector2i, side: int) -> int:
	var row := 15 + slot.y
	var col := 8 + slot.x
	return row * HexGrid.COLS + col if side == 0 else (29 - row) * HexGrid.COLS + 21 - col


## Varios equipos completos en la arena con obstáculos.
func crowd(count: int, seed_value: int, fluid := 60, record := false) -> CombatSim:
	var teams := range(count).map(func(i: int) -> Array: return player_team(seed_value + i * 50).units)
	var fluids := range(count).map(func(_i: int) -> int: return fluid)
	var sim := CombatSim.new()
	sim.record = record
	sim.setup(teams, seed_value, fluids, [], seed_value)
	return sim


## Combate con capitán propio. `slot` es su lugar de salida.
func live(enemies: Array[UnitState], species: StringName = &"martian", abilities: Array[StringName] = [],
		drawbacks: Array[StringName] = [], slot := Vector2i(2, 0)) -> CombatSim:
	var captain := unit(species, slot, 12, abilities, drawbacks)
	captain.is_captain = true
	var sim := sim_for([captain], enemies, true)
	for ability in sim.fighters[0].abilities:
		ability.remaining = 0
	return sim


func press(sim: CombatSim, steps: int, move := Vector2.ZERO, order := CaptainInput.Order.NONE) -> void:
	for i in steps:
		if not sim.is_over():
			sim.advance(CaptainInput.create(move, order if i == 0 else CaptainInput.Order.NONE))


func events(sim: CombatSim, type: String) -> Array:
	return sim.result().events.filter(func(e: Dictionary) -> bool: return e.type == type)


## Deja quietos a todos menos a la unidad 0.
func freeze(sim: CombatSim) -> void:
	for f in sim.fighters:
		if f.index > 0:
			f.wake_tick = 99999


func banner_team(id: StringName) -> CombatSim:
	var captain := unit(&"martian", Vector2i(2, 0))
	captain.is_captain = true
	captain.banner = id
	return sim_for([captain, unit(&"martian", Vector2i(3, 0)), unit(&"martian", Vector2i(-1, 2))], [dummy(Vector2i(2, 0))])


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
		check(GameData.profile(id).stat_weights.size() == Stats.COUNT, "perfil %s" % id)


func test_gdd_formulas() -> void:
	var u := unit(&"martian", Vector2i.ZERO)
	near(u.max_hp(), 440, "vida")
	near(u.attack_damage(), 34, "ataque")
	near(u.attacks_per_second(), 0.74, "velocidad")
	near(u.cooldown_reduction(), 0.18, "energía")
	u.stats[Stats.DEFENSE] = 30
	near(u.damage_reduction(), 0.5, "defensa")
	near(u.toughness(), 880, "vida efectiva")
	near(unit(&"watcher", Vector2i.ZERO).attack_damage(), 27.2, "ataque a distancia")
	check(GameData.balance.round_loss(5, 1) == 0 and GameData.balance.round_loss(5, 2) == 13 and GameData.balance.round_loss(5, 4) == 15, "líquido que cuesta cada puesto")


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
		manager.round_number = GameData.balance.reinforcement_rounds[0]
		for options: Array in [manager.captain_options, manager.reinforcement_options(manager.player())]:
			var species := {}
			for option: UnitState in options:
				species[option.species.id] = true
			check(species.size() == 3, "candidatos de especies distintas")
		manager.round_number = 0
		manager.choose_captain(s % 3)
		for team in manager.teams:
			var ranged := team.units.filter(func(u: UnitState) -> bool: return u.species.is_ranged()).size()
			check(team.units.size() == 3 and ranged >= 1 and ranged <= 2, "alcances mezclados")
			check(team.units[0].is_captain and team.units[0].total_points() == 75, "capitán")
			for u in team.units:
				check(u.banner.is_empty() != u.is_captain, "solo el capitán trae estandarte")
				check(u.abilities.size() == (1 if u.is_captain else 0), "solo el capitán trae habilidad")


func test_hex_grid() -> void:
	var middle := HexGrid.nearest(Vector2.ZERO)
	near(HexGrid.center(middle).length(), 0.0, "celda central", 0.9)
	for cell in HexGrid.CELL_COUNT:
		if not HexGrid.is_inside(cell):
			continue
		check(HexGrid.cell_at(HexGrid.center(cell) + Vector2(0.4, -0.4)) == cell, "ida y vuelta")
		for next in HexGrid.neighbors(cell):
			near(HexGrid.center(cell).distance_to(HexGrid.center(next)), CombatSim.CELL_SPACING, "vecina")
			check(HexGrid.neighbors(next).has(cell), "vecindad en los dos sentidos")
	check(HexGrid.neighbors(middle).size() == 6, "6 vecinos")
	var sim := sim_for([dummy(Vector2i.ZERO)], [dummy(Vector2i.ZERO)])
	for next in HexGrid.neighbors(middle):
		sim._set_occupied(next, true)
	check(sim.route(middle, sim.fighters[0].cell).size() == 1, "encerrado")


## Ninguna puerta ni camino queda tapado, y la distribución es pareja.
func test_layouts() -> void:
	for index in ArenaLayout.COUNT:
		var sim := CombatSim.new()
		sim.setup([[dummy(Vector2i.ZERO)], [dummy(Vector2i.ZERO)]], 0, [], [], index)
		check(sim.layout.obstacles.size() >= 12, "tiene obstáculos")
		var middle := HexGrid.nearest(Vector2(0, 0.5), sim._occupied)
		for count in range(2, 9):
			for i in count:
				var at := ArenaLayout.gate(i, count)
				check(not sim.layout.blocks(at, 1.0), "puerta libre")
				var path := sim.route(HexGrid.cell_at(at), middle)
				check(path[-1] == middle, "se llega al centro")
		var moved := sim.layout.obstacles.map(func(o: ArenaLayout.Obstacle) -> Vector2: return o.at.rotated(TAU / 4.0))
		check(moved.all(func(at: Vector2) -> bool:
			return sim.layout.obstacles.any(func(o: ArenaLayout.Obstacle) -> bool: return o.at.distance_to(at) < 0.01)), "igual desde los cuatro lados")


func test_stat_cards() -> void:
	var u := unit(&"martian", Vector2i.ZERO)
	Card.make_stat(Card.Rarity.EPIC, Stats.HP, true).apply(u)
	check(u.stats[0] == 27, "+15")
	Card.make_stat(Card.Rarity.EPIC, Stats.HP, true).apply(u)
	check(u.stats[0] == 40, "tope 40")
	check(not Card.make_stat(Card.Rarity.COMMON, Stats.HP, true).can_apply(u), "al máximo")
	var down := Card.make_stat(Card.Rarity.EPIC, Stats.ATTACK, false)
	check(down.can_apply(u), "12 paga 5")
	down.apply(u)
	check(u.stats[1] == 7, "-5")
	down.apply(u)
	check(not down.can_apply(u), "sin puntos")


func test_offers_keep_rarity_table() -> void:
	var before := GameData.balance.rarity_early.duplicate()
	CardSystem.offer_pacts(player_team(), player_team().units[1], 1)
	check(GameData.balance.rarity_early == before, "ofrecer una habilidad no cambia las rarezas")


func test_ability_and_special_cards() -> void:
	var u := unit(&"martian", Vector2i.ZERO)
	Card.make_ability(&"leap").apply(u)
	check(not Card.make_ability(&"leap").can_apply(u), "habilidad repetida")
	Card.make_ability(&"acid").apply(u)
	check(Card.make_ability(&"frenzy").needs_replacement(u), "sin espacio")
	Card.make_ability(&"frenzy").apply(u, 0)
	check(u.abilities[0] == &"frenzy" and u.abilities[1] == &"acid", "reemplazo")
	for id: StringName in [&"charge", &"leap", &"taunt"]:
		check(not Card.make_ability(id).can_apply(unit(&"watcher", Vector2i.ZERO)), "%s no va a distancia" % id)
	Card.make_special(&"scent").apply(u)
	check(not Card.make_special(&"scent").can_apply(u), "no se acumula")


func test_offers() -> void:
	for s in 200:
		var team := player_team(s)
		for r in range(1, 21):
			var target := team.units[(r + s) % team.units.size()]
			var others := team.units.filter(func(u: UnitState) -> bool: return u != target)
			var frozen := str(others.map(func(u: UnitState) -> Array: return [u.stats, u.abilities, u.drawbacks]))
			var pacts := CardSystem.offer_pacts(team, target, r)
			check(pacts.size() == 3, "3 pactos")
			var keys := {}
			for pact in pacts:
				keys[pact.boon.key()] = true
				check(not pact.boon.is_drawback() and pact.drawback.is_drawback(), "una mejora y una desventaja")
				check(pact.drawback.rarity <= pact.rarity(), "rareza de la desventaja")
				check(pact.boon.stat < 0 or pact.boon.stat != pact.drawback.stat, "no sube y baja lo mismo")
				check(pact.boon.can_apply(target) and pact.drawback.can_apply(target), "la unidad puede recibir las dos")
			check(keys.size() == 3, "mejoras distintas")
			if r == 1:
				check(pacts[0].boon.kind == Card.Kind.ABILITY, "la primera subida ofrece una habilidad")
			CardSystem.apply_pact(pacts[r % 3], target, team, r)
			check(frozen == str(others.map(func(u: UnitState) -> Array: return [u.stats, u.abilities, u.drawbacks])), "las dos cartas van a la misma unidad")
			for u in team.units:
				for value in u.stats:
					check(value >= 1 and value <= 40, "rango 1 a 40")


## Un golpe básico de cada especie contra un rival adyacente, con otro al lado.
func test_species_traits() -> void:
	var seen := {}
	for id in GameData.SPECIES_IDS:
		var data := GameData.species(id)
		check(not data.trait_text.is_empty() and not seen.has(data.trait_id), "%s tiene un rasgo propio" % id)
		seen[data.trait_id] = true
	var strike := func(id: StringName, hits := 1) -> CombatSim:
		var own := unit(&"martian", Vector2i(2, 0))
		own.species = GameData.species(id)
		var sim := sim_for([own, unit(&"martian", Vector2i(1, 0))],
			[unit(&"martian", Vector2i(3, 0)), unit(&"martian", Vector2i(2, 0))])
		sim.fighters[0].hp = 200.0
		sim.fighters[1].hp = 100.0
		sim.fighters[0].target = sim.fighters[2]
		for i in hits:
			sim._basic_hit(sim.fighters[0])
		sim._resolve_pending()
		return sim
	near(sim_for([_of(&"titan")], [dummy(Vector2i.ZERO)]).fighters[0].damage_taken, 0.94, "titán")
	check(strike.call(&"kraken", 3).fighters[2].stunned_until == 0, "kraken, 3 golpes")
	check(strike.call(&"kraken", 4).fighters[2].stunned_until == 10, "kraken aturde al 4.º")
	near(strike.call(&"reaper").fighters[0].hp, 200.0 + 34.0 * 0.15, "segador se cura")
	near(strike.call(&"gunner").fighters[3].hp, 440.0 - 27.2 * 0.3, "artillero salpica")
	near(strike.call(&"medusa").fighters[1].hp, 100.0 + 27.2 * 0.2, "medusa cura al más herido")
	var dazed: CombatSim = strike.call(&"psychic")
	near(dazed.fighters[2].slow, 0.25, "psíquico frena")
	check(dazed.fighters[2].slow_until == 40, "durante 2 s")
	check(GameData.species(&"martian").reach == 2 and not GameData.species(&"martian").is_ranged(), "marciano a 2 celdas")
	var hunt: CombatSim = strike.call(&"watcher")
	hunt.fighters[3].hp = 50.0
	check(hunt._pick_target(hunt.fighters[0]) == hunt.fighters[3], "vigía busca al más débil")


func _of(id: StringName) -> UnitState:
	var u := unit(&"martian", Vector2i.ZERO)
	u.species = GameData.species(id)
	return u


func test_combat_is_fair_and_deterministic() -> void:
	var mirror := fight([unit(&"martian", Vector2i(2, 0))], [unit(&"martian", Vector2i(2, 0))])
	check(mirror.life_fraction == [0.0, 0.0] and mirror.ranking.size() == 2, "espejo: caen a la vez y hay puestos igual")
	var a := player_team(3).units
	var b := player_team(4).units
	var first := fight(a, b)
	check(describe(first) == describe(fight(a, b)), "mismo combate")
	check(sim_for(a, b).resolve().ticks == first.ticks, "grabar no cambia el resultado")


func test_no_shared_cells() -> void:
	for s in 6:
		var sim := crowd(8 - s, s)
		while not sim.is_over():
			sim.advance(sim.pilot(0))
			_check_places(sim)


## Nadie comparte celda, pisa un obstáculo ni sale de la arena.
func _check_places(sim: CombatSim) -> void:
	var seen := {}
	var fine := true
	for f in sim.fighters:
		if f.alive():
			fine = fine and not seen.has(f.cell) and sim._paths.has_point(f.cell) and sim._occupied[f.cell] == 1
			seen[f.cell] = true
			fine = fine and f.position.length() <= CombatSim.WALK_RADIUS + 0.7
			if f.unit.is_captain:
				fine = fine and f.position.length() <= CombatSim.WALK_RADIUS + 0.01 and not sim.layout.blocks(f.position, 0.3)
	check(fine, "lugares válidos en el paso %d" % sim.tick)


func test_movement_speed() -> void:
	var normal := fight([unit(&"martian", Vector2i(2, 2))], [unit(&"watcher", Vector2i(2, 2))])
	var steps := func(r: CombatSim.Result) -> Array:
		return r.events.filter(func(e: Dictionary) -> bool: return e.type == "move" and e.unit == 0)
	var n: Array = steps.call(normal)
	check(n[1].tick - n[0].tick == 10, "2 celdas por segundo")


func test_overtime_and_limit() -> void:
	var tank := func() -> UnitState:
		var u := unit(&"martian", Vector2i(2, 0), 1)
		u.stats[Stats.HP] = 40
		u.stats[Stats.DEFENSE] = 40
		return u
	var strong: UnitState = tank.call()
	strong.stats[Stats.ATTACK] = 3
	var duel := sim_for([strong], [tank.call()])
	for f in duel.fighters:
		f.max_hp *= 3.0
		f.hp = f.max_hp
	var result := duel.resolve()
	check(result.timed_out and result.ticks == 2400, "llega a 120 s")
	check(result.winner == 0, "gana el de más vida")
	var sim := sim_for([unit(&"martian", Vector2i.ZERO)], [unit(&"martian", Vector2i.ZERO)])
	sim.tick = 1400
	near(sim._overtime(), 2.0, "daño a los 70 s")


func test_every_ability() -> void:
	for id in GameData.ABILITY_IDS:
		var with_ability := fight([unit(&"martian", Vector2i(2, 0), 14, [id]), unit(&"martian", Vector2i(3, 0), 14)],
			[unit(&"martian", Vector2i(2, 0), 14), unit(&"watcher", Vector2i(3, 2), 14)])
		var plain := fight([unit(&"martian", Vector2i(2, 0), 14), unit(&"martian", Vector2i(3, 0), 14)],
			[unit(&"martian", Vector2i(2, 0), 14), unit(&"watcher", Vector2i(3, 2), 14)])
		var used := casts(with_ability, id)
		check(not used.is_empty(), "%s se usa" % id)
		check(str(with_ability.events) != str(plain.events), "%s cambia el combate" % id)
		var half := GameData.ability(id).cooldown * (1.0 - 14 * 0.015) * 0.5 * 20
		check(not used.is_empty() and used[0].tick >= int(half), "%s respeta el cooldown inicial" % id)


## Un combate armado a mano: la unidad 0 usa la habilidad apenas empieza.
func cast_now(id: StringName, enemies: Array[UnitState], slot := Vector2i(2, 0)) -> CombatSim:
	var sim := sim_for([unit(&"martian", slot, 12, [id])], enemies)
	sim.fighters[0].abilities[0].remaining = 0
	for f in sim.fighters:
		f.attack_timer = 999
	sim.step()
	return sim


func test_ability_effects() -> void:
	var hit := 34.0
	var sim := cast_now(&"charge", [unit(&"martian", Vector2i(3, 0))])
	near(sim.fighters[1].max_hp - sim.fighters[1].hp, hit * 1.5, "embestida")
	check(sim.fighters[1].stunned_until == 21, "aturde 1 s")
	sim = cast_now(&"leap", [unit(&"martian", Vector2i(3, 0)), unit(&"watcher", Vector2i(3, 2))])
	near(sim.fighters[2].max_hp - sim.fighters[2].hp, hit * 1.3, "salto al más lejano")
	check(HexGrid.distance(sim.fighters[0].cell, sim.fighters[2].cell) == 1, "cae al lado")
	sim = cast_now(&"shell", [unit(&"martian", Vector2i(3, 0))])
	near(sim.fighters[0].shield, 88.0, "escudo")
	sim._hit(sim.fighters[1], sim.fighters[0], 1.0)
	sim._resolve_pending()
	near(sim.fighters[0].hp, 440, "el escudo absorbe")
	sim = cast_now(&"taunt", [unit(&"martian", Vector2i(3, 0))])
	check(sim.fighters[1].taunter == sim.fighters[0] and sim.fighters[1].taunted_until == 61, "provoca 3 s")
	sim = cast_now(&"acid", [unit(&"martian", Vector2i(3, 0)), unit(&"martian", Vector2i(4, 0)), unit(&"martian", Vector2i(0, 2))])
	near(sim.fighters[2].max_hp - sim.fighters[2].hp, hit * 1.8, "ácido en área")
	near(sim.fighters[3].hp, 440, "ácido fuera del área")
	sim = cast_now(&"volley", [unit(&"martian", Vector2i(1, 0)), unit(&"martian", Vector2i(2, 0)),
		unit(&"martian", Vector2i(3, 0)), unit(&"martian", Vector2i(4, 0))])
	check(sim.fighters.filter(func(f: CombatSim.Fighter) -> bool: return f.hp < 440).size() == 3, "ráfaga a 3")
	sim = cast_now(&"jelly", [unit(&"martian", Vector2i(3, 0))])
	check(sim.fighters[0].abilities[0].remaining <= 0, "la jalea espera a un herido")
	sim.fighters[0].hp = 100
	sim.step()
	near(sim.fighters[0].hp, 166.0, "cura 15%")
	sim = cast_now(&"frenzy", [unit(&"martian", Vector2i(3, 0))])
	near(sim.fighters[0].haste, 1.0, "frenesí")
	check(sim.fighters[0].haste_until == 101, "dura 5 s")


func test_special_drawbacks() -> void:
	var enemy: Array[UnitState] = [unit(&"martian", Vector2i(3, 0))]
	var sim := sim_for([unit(&"martian", Vector2i(2, 0), 12, [&"charge"], GameData.DRAWBACK_IDS)], enemy)
	var f := sim.fighters[0]
	check(f.wake_tick == 20, "despertar lento")
	near(f.damage_taken, 1.06 * 1.12, "daño recibido")
	near(f.bleed * 20, 3.52, "parásitos por segundo")
	# El que huele es elegido aunque haya otro más cerca.
	sim = sim_for([unit(&"martian", Vector2i(2, 0))],
		[unit(&"martian", Vector2i(3, 0)), unit(&"martian", Vector2i(3, 1), 12, [], [&"scent"])])
	check(sim._pick_target(sim.fighters[0]) == sim.fighters[2], "olor delator")
	var late := fight([unit(&"martian", Vector2i(2, 0), 12, [], [&"slow_start"])], enemy)
	var own := late.events.filter(func(e: Dictionary) -> bool: return e.type in ["attack", "move"] and e.unit == 0)
	check(own[0].tick == 21, "actúa después de 1 s")


## Las partidas van en ocho tests para poder correrlos a la vez.
func test_full_matches_1() -> void:
	_check_full_match(0)
	_check_full_match(1)


func test_full_matches_2() -> void:
	_check_full_match(2)
	_check_full_match(3)


func test_full_matches_3() -> void:
	_check_full_match(4)
	_check_full_match(5)


func test_full_matches_4() -> void:
	_check_full_match(6)
	_check_full_match(7)


func test_full_matches_5() -> void:
	_check_full_match(8)
	_check_full_match(9)


func test_full_matches_6() -> void:
	_check_full_match(10)
	_check_full_match(11)


func test_full_matches_7() -> void:
	_check_full_match(12)
	_check_full_match(13)


func test_full_matches_8() -> void:
	_check_full_match(14)
	_check_full_match(15)


func _check_full_match(match_seed: int) -> void:
	var manager := MatchManager.new(match_seed, false)
	var b := GameData.balance
	while not manager.is_over() and manager.round_number < 60:
		var before := {}
		for t in manager.alive_teams():
			before[t] = t.life
		manager.begin_round()
		check(manager.entrants == manager.alive_teams(), "pelean todos los equipos vivos")
		var size := b.starting_minions + 1
		for r in b.reinforcement_rounds:
			size += int(manager.round_number >= r)
		for t in manager.entrants:
			check(t.units.size() == size, "tamaño del equipo")
		manager.resolve_round()
		var result := manager.result
		var places := result.ranking.duplicate()
		places.sort()
		check(places == range(manager.entrants.size()), "un puesto por equipo")
		var total := 0
		var spent := 0
		for side in manager.entrants.size():
			var t := manager.entrants[side]
			total += before[t] - result.fluid[side]
			spent += result.fluid_spent[side]
			check(result.fluid[side] >= 0 and result.fluid_spent[side] <= b.clone_cap, "líquido dentro de sus límites")
			var expected := result.fluid[side] - b.round_loss(manager.round_number, t.round_place)
			check(t.life == maxi(expected, 1 if t.round_place == 1 else 0), "el puesto descuenta líquido")
		check(total == spent, "matar mueve líquido entre equipos: solo los clones lo gastan")
	check(manager.is_over() and manager.alive_teams().size() == 1, "la partida termina con un ganador")
	var placements := manager.teams.map(func(t: TeamState) -> int: return t.placement)
	placements.sort()
	check(placements == range(1, 9), "posiciones 1 a 8: %s" % [placements])


func test_same_seed_same_match() -> void:
	var play := func() -> String:
		var manager := MatchManager.new(77, false)
		while not manager.is_over():
			manager.begin_round()
			manager.resolve_round()
		return str(manager.teams.map(func(t: TeamState) -> Array: return [t.placement, t.life, t.card_log]))
	check(play.call() == play.call(), "misma semilla")


## Un enemigo que no actúa, para probar golpes y distancias.
func dummy(slot: Vector2i) -> UnitState:
	return unit(&"martian", slot, 12)


func test_ability_cooldown_matches_simulator() -> void:
	for id in GameData.ABILITY_IDS:
		for points: int in [1, 12, 40]:
			var u := unit(&"martian", Vector2i(2, 0), points, [id])
			var sim := sim_for([u], [dummy(Vector2i(0, 2))])
			near(sim.fighters[0].abilities[0].cooldown, u.ability_cooldown(id) * 20.0, "cooldown de %s" % id)
	near(unit(&"martian", Vector2i.ZERO).ability_cooldown(&"charge"), 8 * 0.82, "embestida con 12 de Energía")


func test_captain_ability() -> void:
	var seen := {}
	for s in 60:
		var options := MatchManager.new(s).captain_options
		var again := MatchManager.new(s).captain_options
		for i in options.size():
			check(options[i].abilities == again[i].abilities, "misma semilla, misma habilidad")
			seen[options[i].abilities[0]] = true
			check(not (options[i].species.is_ranged() and GameData.ability(options[i].abilities[0]).melee_only), "habilidad útil para su alcance")
	check(seen.size() == GameData.ABILITY_IDS.size(), "pueden salir las 8 habilidades")


## Los créditos suman lo que perdió o recuperó cada unidad, y coinciden con los eventos.
func test_damage_and_healing_credits() -> void:
	for s in 30:
		var a := player_team(s).units
		var b := player_team(s + 50).units
		a[1].abilities = [&"jelly", &"volley"] as Array[StringName]
		b[1].abilities = [&"shell", &"acid"] as Array[StringName]
		var result := fight(a, b)
		var damage := {}
		var healing := {}
		var healed_on := [0.0, 0.0]
		for event in result.events:
			if event.type == "damage" or event.type == "heal":
				for index: int in event.credits:
					var target := result.fighters[event.unit]
					var totals: Dictionary = damage if event.type == "damage" else healing
					totals[index] = totals.get(index, 0.0) + event.credits[index]
					check(event.credits[index] >= 0.0, "crédito positivo")
					check((result.fighters[index].side != target.side) == (event.type == "damage"), "daña a rivales y cura aliados")
					if event.type == "heal":
						healed_on[target.side] += event.credits[index]
		var dealt := [0.0, 0.0]
		var lost := [0.0, 0.0]
		var has_shell := [false, false]
		var shielded := [false, false]
		for event in result.events:
			if event.type == "crate_take" and event.data.id == &"team_shield":
				shielded[result.fighters[event.unit].side] = true
		for f in result.fighters:
			near(damage.get(f.index, 0.0), f.damage_dealt, "daño de los eventos", 0.05)
			near(healing.get(f.index, 0.0), f.healing_done, "curación de los eventos", 0.05)
			dealt[f.side] += f.damage_dealt
			lost[f.side] += f.max_hp - f.hp + f.clones * f.max_hp * GameData.balance.clone_life
			has_shell[f.side] = has_shell[f.side] or f.unit.abilities.has(&"shell") or shielded[f.side]
		for side in 2:
			if not has_shell[side]:
				near(dealt[1 - side], lost[side] + healed_on[side], "daño igual a vida perdida", 0.1)
			else:
				check(dealt[1 - side] >= lost[side] + healed_on[side] - 0.1, "el escudo cuenta como daño")


func test_credit_edge_cases() -> void:
	var sim := sim_for([unit(&"martian", Vector2i(2, 0)), unit(&"martian", Vector2i(3, 0))], [unit(&"martian", Vector2i(2, 0))])
	var target := sim.fighters[2]
	target.hp = 10.0
	sim._hit(sim.fighters[0], target, 1.0)
	sim._hit(sim.fighters[1], target, 3.0)
	sim._resolve_pending()
	near(sim.fighters[0].damage_dealt, 2.5, "el golpe mortal se reparte sin el sobrante")
	near(sim.fighters[1].damage_dealt, 7.5, "en proporción a cada golpe")
	sim.fighters[0].hp = 430.0
	sim._heal(sim.fighters[1], sim.fighters[0], 66.0)
	sim._resolve_pending()
	near(sim.fighters[1].healing_done, 10.0, "solo cuenta la vida recuperada")
	sim.tick = 1
	sim.fighters[0].shield = 50.0
	sim.fighters[0].shield_until = 99
	var before := target.damage_dealt
	sim._hit(target, sim.fighters[0], 1.0)
	sim._resolve_pending()
	near(target.damage_dealt - before, 34.0, "lo absorbido cuenta como daño")


func test_random_choice_on_timeout() -> void:
	Settings.persistent = false
	for s in 40:
		var team := player_team(s)
		for u in team.units:
			u.abilities = [&"shell", &"jelly"] as Array[StringName]
		var panel := CardPanel.new()
		var count := [0]
		panel.confirmed.connect(func() -> void: count[0] += 1)
		for r in range(1, 9):
			var target := team.units[r % team.units.size()]
			var offer := CardSystem.offer_pacts(team, target, r)
			panel.open(offer, target)
			var chosen: Pact = null
			if r % 3 > 0:
				chosen = offer[r % offer.size()]
				panel.pick_card_at(r % offer.size())
				check(panel.pact == chosen, "elige por posición")
			if r % 3 > 1:
				panel.step_back()
				check(panel.pact == null, "atrás suelta el pacto")
				chosen = null
			count[0] = 0
			panel.finish_at_random(team.rng)
			check(count[0] == 1, "confirma una vez")
			check(offer.has(panel.pact) and (chosen == null or panel.pact == chosen), "respeta el pacto elegido")
			CardSystem.apply_pact(panel.pact, target, team, r, panel.replace_index)
		panel.free()


func test_captain_input_encoding() -> void:
	for turn in 8:
		for order in 4:
			var input := CaptainInput.create(Vector2.from_angle(turn * PI / 4.0 + 0.2), order as CaptainInput.Order)
			var copy := CaptainInput.decode(input.encode())
			check(copy.move.is_equal_approx(input.move) and copy.order == input.order, "entrada")
	check(CaptainInput.decode(CaptainInput.new().encode()).move == Vector2.ZERO, "entrada vacía")


func test_captain_moves_and_attacks() -> void:
	var sim := live([dummy(Vector2i(0, 2))])
	freeze(sim)
	var start := sim.fighters[0].position
	press(sim, 20, Vector2(1, 1))
	near(start.distance_to(sim.fighters[0].position), GameData.balance.captain_speed, "un segundo en diagonal", 0.02)
	var fighting := live([dummy(Vector2i(3, 0)), dummy(Vector2i(2, 0))])
	freeze(fighting)
	press(fighting, 1)
	check(events(fighting, "swing").size() == 1, "ataca solo")
	near(440 - minf(fighting.fighters[1].hp, fighting.fighters[2].hp), 34.0, "daño completo al más cercano")
	near(440 - maxf(fighting.fighters[1].hp, fighting.fighters[2].hp), 34.0 * GameData.balance.captain_cleave, "daño reducido al otro")
	press(fighting, 28)
	check(events(fighting, "swing").size() == 2, "respeta la velocidad de ataque")
	var walking := live([dummy(Vector2i(3, 0))])
	freeze(walking)
	press(walking, 2, Vector2.LEFT)
	check(events(walking, "swing").size() == 1, "también ataca caminando")
	for id in GameData.ABILITY_IDS:
		var able := live([dummy(Vector2i(3, 0)), dummy(Vector2i(4, 0))], &"martian", [id])
		freeze(able)
		able.fighters[0].hp = 200
		press(able, 1)
		check(events(able, "ability").size() == 1, "%s se usa sola" % id)


## Un capitán caminando al azar: nunca sale, ni comparte celda, ni atraviesa obstáculos.
func test_captain_stays_inside() -> void:
	var rng := RandomNumberGenerator.new()
	for s in 6:
		rng.seed = s
		var sim := crowd(4, s, 100)
		var direction := Vector2.ZERO
		while not sim.is_over():
			if sim.tick % 25 == 0:
				direction = Vector2.from_angle(rng.randf() * TAU)
			sim.advance(CaptainInput.create(direction))
			_check_places(sim)


func test_captain_dodges() -> void:
	for species: StringName in [&"martian", &"watcher"]:
		var still := live([unit(species, Vector2i(3, 0))])
		press(still, 12)
		check(events(still, "windup").size() == 1 and events(still, "miss").is_empty() and still.fighters[0].hp < 440, "%s: quieto recibe el golpe" % species)
		var away := live([unit(species, Vector2i(3, 0))])
		press(away, 12, Vector2(1, 1) if species == &"watcher" else Vector2.DOWN)
		check(events(away, "miss").size() == 1 and away.fighters[0].hp == 440, "%s: moverse lo esquiva" % species)
		check(away.sides[0].favor > 0.0, "esquivar suma Favor")


func test_banners() -> void:
	var wrath := banner_team(&"wrath")
	wrath._update_banners()
	check(wrath.fighters[1].in_banner and not wrath.fighters[2].in_banner and not wrath.fighters[3].in_banner, "alcance del estandarte")
	near(wrath._hit(wrath.fighters[1], wrath.fighters[3], 1.0), 34.0 * 1.15, "ira")
	near(wrath._hit(wrath.fighters[2], wrath.fighters[3], 1.0), 34.0, "lejos no ayuda")
	var bastion := banner_team(&"bastion")
	bastion._update_banners()
	near(bastion._hit(bastion.fighters[3], bastion.fighters[1], 1.0), 34.0 * 0.88, "bastión")
	bastion.fighters[0].hp = 0.0
	bastion._update_banners()
	near(bastion._hit(bastion.fighters[3], bastion.fighters[1], 1.0), 34.0, "se apaga sin capitán")
	var life := banner_team(&"life")
	life.fighters[1].hp = 100.0
	life.tick = 20
	life._update_banners()
	life._resolve_pending()
	near(life.fighters[1].hp, 104.4, "vital")
	var haste := banner_team(&"haste")
	haste._update_banners()
	haste.fighters[1].attack_timer = 10.0
	haste.fighters[1].wake_tick = 99
	haste._act(haste.fighters[1])
	near(haste.fighters[1].attack_timer, 8.85, "rayo")


func test_crates() -> void:
	var sim := live([dummy(Vector2i(0, 2))], &"watcher", [], [], Vector2i(0, 2))
	freeze(sim)
	while sim.tick < 170 and not sim.is_over():
		sim.advance(CaptainInput.new())
	var warned := events(sim, "crate_warn")
	check(warned.size() == 2 and warned[0].until - warned[0].tick == 60, "avisa 3 s antes")
	check(warned[0].until == 160, "la primera cae a los 8 s")
	check(warned[0].at.distance_to(-warned[1].at) < 2.0 and warned[0].data == warned[1].data, "iguales y en puntos opuestos")
	var many := crowd(8, 1, 60, true)
	while many.tick < 100:
		many.advance(many.pilot(0))
	check(events(many, "crate_warn").size() == 4, "más equipos, más cajas")
	for id in GameData.CRATE_IDS:
		sim = live([dummy(Vector2i(0, 2))], &"martian", [&"shell"])
		freeze(sim)
		var me := sim.fighters[0]
		me.hp = 100.0
		me.abilities[0].remaining = 500
		sim._drop_crate(GameData.crate(id), me.position)
		press(sim, 59)
		check(events(sim, "crate_take").is_empty(), "no se recoge en el aire")
		press(sim, 1)
		check(events(sim, "crate_take").size() == 1 and sim.crates.is_empty(), "%s se recoge al caer" % id)
		var changed: bool = me.hp > 100.0 or tick_active(sim, me.power_until) or tick_active(sim, me.shield_until) or tick_active(sim, me.haste_until) or me.abilities[0].remaining <= 0
		check(changed, "%s tiene efecto" % id)
	sim = live([dummy(Vector2i(0, 2))])
	freeze(sim)
	sim._drop_crate(GameData.crate(&"team_heal"), sim.fighters[0].position, 1)
	press(sim, 70)
	check(events(sim, "crate_take").is_empty(), "la caja del Emperador es de su equipo")


func tick_active(sim: CombatSim, until: int) -> bool:
	return until > sim.tick


func test_orders() -> void:
	var team := func() -> Array[UnitState]:
		var captain := unit(&"watcher", Vector2i(-1, 2))
		captain.is_captain = true
		return [captain, unit(&"martian", Vector2i(5, 0))]
	var sim := sim_for(team.call(), [dummy(Vector2i(2, 2)), dummy(Vector2i(5, 1))], true)
	sim.fighters[2].wake_tick = 9999
	sim.fighters[3].wake_tick = 9999
	var me := sim.fighters[0]
	var ally := sim.fighters[1]
	press(sim, 60, Vector2.ZERO, CaptainInput.Order.REGROUP)
	check(HexGrid.distance(me.cell, ally.cell) <= 2, "reagruparse acerca a los aliados")
	press(sim, 5, Vector2.ZERO, CaptainInput.Order.DEFEND)
	check(events(sim, "order").size() == 1, "las órdenes comparten la espera")
	# Defender: se quedan aunque el capitán se vaya.
	sim = sim_for(team.call(), [dummy(Vector2i(-5, 9))], true)
	freeze(sim)
	sim.fighters[1].wake_tick = 0
	var cell := sim.fighters[1].cell
	press(sim, 60, Vector2.DOWN, CaptainInput.Order.DEFEND)
	check(sim.fighters[1].cell == cell, "defender mantiene el lugar")
	press(sim, 140)
	check(HexGrid.distance(sim.fighters[1].cell, sim.fighters[0].cell) <= 3, "al terminar vuelve con el capitán")
	sim = sim_for(team.call(), [dummy(Vector2i(4, 2)), dummy(Vector2i(0, 1))], true)
	freeze(sim)
	sim.fighters[1].wake_tick = 0
	press(sim, 2, Vector2.ZERO, CaptainInput.Order.ADVANCE)
	check(sim.fighters[1].target == sim._nearest_enemy(sim.fighters[0]), "avanzar concentra el ataque")


## Los esbirros acompañan al capitán, pelean con quien se acerca y no persiguen lejos.
func test_squad_follows() -> void:
	var captain := unit(&"martian", Vector2i(2, 0))
	captain.is_captain = true
	var sim := sim_for([captain, unit(&"martian", Vector2i(3, 0)), unit(&"watcher", Vector2i(1, 0))], [dummy(Vector2i(2, 10))], true)
	sim.fighters[3].wake_tick = 99999
	press(sim, 60, Vector2.DOWN)
	press(sim, 40)
	for i in [1, 2]:
		check(HexGrid.distance(sim.fighters[i].cell, sim.fighters[0].cell) <= 3, "sigue al capitán")
		check(sim.fighters[i].target == null, "nadie cerca, nadie a quien atacar")
	sim = sim_for([captain, unit(&"martian", Vector2i(3, 0))], [dummy(Vector2i(2, 2))], true)
	freeze(sim)
	sim.fighters[1].wake_tick = 0
	press(sim, 60)
	check(sim.fighters[1].target == sim.fighters[2], "pelea con el que está cerca")
	sim.put(sim.fighters[0], HexGrid.nearest(Vector2(0, 17), sim._occupied))
	sim.put(sim.fighters[2], HexGrid.nearest(Vector2(0, -12), sim._occupied))
	sim.fighters[1].target = sim.fighters[2]
	press(sim, 200)
	check(HexGrid.distance(sim.fighters[1].cell, sim.fighters[0].cell) <= 3, "deja de perseguir y vuelve")
	sim.fighters[0].hp = 0.0
	press(sim, 30)
	check(sim.fighters[1].target == sim.fighters[2], "sin capitán busca pelea por su cuenta")


## Los obstáculos tapan los disparos y se rodean.
func test_cover() -> void:
	var place := func(species: StringName) -> CombatSim:
		var sim := sim_for([unit(species, Vector2i.ZERO)], [dummy(Vector2i.ZERO)], true)
		sim.fighters[1].wake_tick = 99999
		sim.put(sim.fighters[0], HexGrid.nearest(Vector2(-2.6, 0)))
		sim.put(sim.fighters[1], HexGrid.nearest(Vector2(2.6, 0)))
		var rock := ArenaLayout.Obstacle.new()
		rock.at = (sim.fighters[0].position + sim.fighters[1].position) / 2.0
		rock.radius = 1.0
		sim.layout.obstacles.append(rock)
		for cell in HexGrid.CELL_COUNT:
			if sim._paths.has_point(cell) and sim.layout.blocks(HexGrid.center(cell)):
				sim._paths.remove_point(cell)
				sim._occupied[cell] = 1
		return sim
	var shooter: CombatSim = place.call(&"watcher")
	check(HexGrid.distance(shooter.fighters[0].cell, shooter.fighters[1].cell) <= 4, "a distancia de tiro")
	press(shooter, 5)
	check(events(shooter, "attack").is_empty(), "tapado no dispara")
	press(shooter, 100)
	check(not events(shooter, "attack").is_empty(), "rodea hasta ver al objetivo")
	var walker: CombatSim = place.call(&"martian")
	press(walker, 160)
	check(not events(walker, "attack").is_empty(), "cuerpo a cuerpo rodea el obstáculo")


## Los puestos siguen el orden en que caen los equipos.
func test_ranking() -> void:
	for s in 3:
		var sim := crowd(6, s, 40, true)
		var result := sim.resolve()
		var outs := events(sim, "out").map(func(e: Dictionary) -> int: return e.side)
		check(outs.size() >= 5 or result.timed_out, "pelean hasta que queda uno")
		var place := {}
		for i in result.ranking.size():
			place[result.ranking[i]] = i
		for i in range(1, outs.size()):
			var a: Dictionary = events(sim, "out")[i - 1]
			var b: Dictionary = events(sim, "out")[i]
			check(a.tick == b.tick or place[a.side] > place[b.side], "caer después da mejor puesto")
		check(not outs.has(result.winner) or outs.size() == 6, "gana el último en pie")
	# Al límite de tiempo decide la vida.
	var late := sim_for([dummy(Vector2i.ZERO)], [dummy(Vector2i(0, 9))])
	late.fighters[0].hp = 100.0
	late.tick = 2400
	var ended := late.finish()
	check(ended.timed_out and ended.ranking == [1, 0], "por vida al límite")


## Matar pasa líquido del que cae a quien lo mata.
func test_steal() -> void:
	var b := GameData.balance
	var captain := dummy(Vector2i(1, 2))
	captain.is_captain = true
	var sim := sim_for([dummy(Vector2i(0, 2))], [captain, dummy(Vector2i(2, 2)), dummy(Vector2i(3, 2))], true)
	freeze(sim)
	sim.sides[0].fluid = 10
	sim.sides[1].fluid = b.steal_captain + 1
	for i in [1, 2]:
		sim._hit(sim.fighters[0], sim.fighters[i], 100.0)
		sim._resolve_pending()
	check(sim.sides[1].fluid == 0, "hasta dejarlo en 0")
	check(sim.sides[0].fluid == 10 + b.steal_captain + 1 and sim.sides[0].stolen == b.steal_captain + 1, "solo lo que tenía la víctima")
	check(events(sim, "steal").size() == 2, "se avisa")
	sim._update_clones()
	check(sim.fighters[1].respawn_tick == 0, "sin líquido no hay clones")


func test_clones() -> void:
	var b := GameData.balance
	var start := func(fluid: int) -> CombatSim:
		var sim := live([dummy(Vector2i(0, 2))], &"martian", [], [], Vector2i(4, 2))
		freeze(sim)
		sim.sides[0].fluid = fluid
		return sim
	# Sin autor, para que nadie robe líquido.
	var kill := func(sim: CombatSim) -> void:
		sim.fighters[0].pending_damage = 9999.0
		press(sim, 1)
	var sim: CombatSim = start.call(100)
	kill.call(sim)
	check(not sim.fighters[0].alive() and not sim.is_over() and sim.sides[0].spent == b.clone_captain_cost and sim.sides[0].fluid == 100 - b.clone_captain_cost, "gasta y espera al clon, sin pedirlo")
	press(sim, 119)
	check(not sim.fighters[0].alive(), "tarda 6 s")
	press(sim, 1)
	near(sim.fighters[0].hp, 440 * b.clone_life, "vuelve con parte de la vida")
	check(sim.fighters[0].position.distance_to(sim.sides[0].gate) < 2.0, "por su puerta")
	check(sim.clone_cost(sim.fighters[0]) == b.clone_captain_cost + b.clone_repeat_cost, "repetir cuesta más")
	sim.sides[0].spent = b.clone_cap - sim.clone_cost(sim.fighters[0]) + 1
	kill.call(sim)
	check(sim.is_over() and sim.sides[0].spent <= b.clone_cap, "respeta el tope")
	sim = start.call(b.clone_captain_cost)
	kill.call(sim)
	check(sim.is_over() and sim.sides[0].spent == 0, "no gasta el último punto")
	sim = start.call(b.clone_captain_cost + 1)
	kill.call(sim)
	check(not sim.is_over(), "alcanza justo")


func test_favor() -> void:
	var b := GameData.balance
	var sim := live([dummy(Vector2i(0, 2)), dummy(Vector2i(1, 2))])
	freeze(sim)
	for i in [1, 2]:
		sim._hit(sim.fighters[0], sim.fighters[i], 100.0)
	sim._resolve_pending()
	near(sim.sides[0].favor, b.favor_kill * 2 + b.favor_streak, "bajas seguidas")
	check(sim.fighters[0].kills == 2, "cuenta bajas")
	sim._add_favor(0, 100.0)
	near(sim.sides[0].favor, b.favor_kill * 2 + b.favor_streak, "se vacía al llenarse")
	check(sim.crates.size() == 1 and sim.crates[0].owner == 0 and sim.crates[0].bonus > 1.0, "llega una caja propia y mejor")
	sim = live([dummy(Vector2i(0, 2))], &"martian", [], [], Vector2i(4, 2))
	freeze(sim)
	sim.sides[0].favor = 50.0
	press(sim, 200)
	near(sim.sides[0].favor, 50.0, "10 s de margen")
	press(sim, 20)
	near(sim.sides[0].favor, 48.0, "no pelear lo baja", 0.11)


func test_experience() -> void:
	var u := unit(&"martian", Vector2i.ZERO)
	var needed := GameData.balance.xp_needed(1)
	check(not u.gain_xp(needed - 1.0) and u.gain_xp(1.0) and u.level == 2, "sube al llegar")
	check(u.gain_xp(9999.0) and u.level == 3 and u.xp < GameData.balance.xp_needed(3), "un nivel por combate")
	var manager := MatchManager.new(5)
	manager.choose_captain(0)
	manager.begin_round()
	manager.resolve_round()
	for unit_state in manager.player().units:
		check(unit_state.xp >= GameData.balance.xp_fight or unit_state.level > 1, "todas aprenden")


func test_live_fight_replays() -> void:
	for s in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var teams := range(5).map(func(i: int) -> Array: return player_team(s + i * 20).units)
		var fluids := [60, 60, 40, 3, 0]
		var favors := [90.0, 20.0]
		var sim := CombatSim.new()
		sim.record = true
		sim.setup(teams, s, fluids, favors, s)
		while not sim.is_over():
			sim.advance(CaptainInput.create(Vector2.from_angle(rng.randf() * TAU), rng.randi_range(0, 3) as CaptainInput.Order))
		var played := sim.finish()
		var again := CombatSim.replay(teams, sim.input_log, s, fluids, favors, s)
		check(describe(played) == describe(again) and played.ranking == again.ranking, "repetir las entradas da lo mismo")


## Los eventos sin los recursos, que se escriben con su dirección de memoria.
func describe(result: CombatSim.Result) -> String:
	return str(result.events.map(func(e: Dictionary) -> Dictionary:
		var copy := e.duplicate()
		copy.erase("data")
		return copy))


func test_live_round() -> void:
	var manager := MatchManager.new(5)
	manager.choose_captain(0)
	manager.begin_round()
	check(manager.entrants.size() == 8 and manager.entrants[0] == manager.player(), "el jugador es el lado 0")
	var sim := manager.create_fight(true)
	while not sim.is_over():
		sim.advance(CaptainInput.new())
	var result := sim.finish()
	manager.resolve_round(result)
	var player := manager.player()
	check(player.life == 100 - result.fluid_spent[0] + result.fluid_stolen[0] - _taken(sim) - player.round_loss, "clones, bajas y puesto salen de la misma reserva")
	check(player.round_place == result.ranking.find(0) + 1 and player.rounds_played == 1, "una ronda")


## Líquido que los rivales le quitaron al jugador.
func _taken(sim: CombatSim) -> int:
	var total := 0
	for event in events(sim, "steal"):
		if sim.fighters[event.unit].side == 0:
			total += event.amount
	return total