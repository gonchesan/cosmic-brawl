class_name CaptainPilot
## Jugadores simulados para probar y medir al capitán controlado.
## simple: se acerca y golpea. hábil: además esquiva los avisos. huidor: escapa y casi no pelea.

const STYLES: Array[String] = ["simple", "habil", "huidor"]


static func play(sim: CombatSim, style: String) -> CaptainInput:
	var me := sim.captain
	var enemies: Array = sim.fighters.filter(func(f: CombatSim.Fighter) -> bool: return f.side == 1 and f.alive())
	if not me.alive() or enemies.is_empty():
		return CaptainInput.new()
	var target: CombatSim.Fighter = enemies[0]
	for enemy: CombatSim.Fighter in enemies:
		if _offset(sim, enemy).length() < _offset(sim, target).length():
			target = enemy
	var offset := _offset(sim, target)
	var ranged := me.unit.species.is_ranged()
	var reach := me.reach * CombatSim.CELL_SPACING if ranged else GameData.balance.captain_melee_range
	var move := offset if offset.length() > reach * 0.8 else Vector2.ZERO
	var facing := sim.captain_facing.angle_to(offset)
	if move == Vector2.ZERO and absf(facing) > deg_to_rad(30):
		move = offset
	if style == "habil":
		# A distancia, se aleja entre disparo y disparo de quien se le acerca.
		if ranged and offset.length() < 2.8 and me.attack_timer > 4.0:
			move = _flee(sim, enemies)
		move = _dodge(sim, enemies, move)
	elif style == "huidor":
		move = _flee(sim, enemies)
	var attack := offset.length() <= reach and absf(facing) <= deg_to_rad(40)
	var cast := -1
	for i in me.abilities.size():
		# De a una por vez y cada tanto, como apretaría una persona.
		if me.abilities[i].remaining <= 0.0 and sim.tick % 6 == i * 3 and offset.length() < 6.0:
			cast = i
	return CaptainInput.create(move, attack, cast)


static func _offset(sim: CombatSim, enemy: CombatSim.Fighter) -> Vector2:
	return sim.position_of(enemy) - sim.captain_position


## Sale de la zona marcada, un cuarto de segundo después de que aparece: lo que tarda una persona.
static func _dodge(sim: CombatSim, enemies: Array, move: Vector2) -> Vector2:
	for enemy: CombatSim.Fighter in enemies:
		if enemy.windup_until <= 0 or enemy.windup_until - sim.tick > GameData.balance.captain_warning_seconds * CombatSim.TICKS_PER_SECOND - 5:
			continue
		var away := sim.captain_position - enemy.windup_at
		if away.length() <= enemy.windup_radius:
			return away if away.length() > 0.2 else _offset(sim, enemy).orthogonal()
	return move


static func _flee(sim: CombatSim, enemies: Array) -> Vector2:
	var best := Vector2.ZERO
	var best_score := -INF
	for turn in 8:
		var direction := Vector2.from_angle(turn * PI / 4.0)
		var point := (sim.captain_position + direction * 1.6).clamp(-CombatSim.BOUNDS, CombatSim.BOUNDS)
		var score := -0.12 * point.length()
		for enemy: CombatSim.Fighter in enemies:
			score -= 1.0 / maxf(point.distance_to(sim.position_of(enemy)), 0.3)
		if score > best_score:
			best_score = score
			best = direction
	return best
