class_name CaptainPilot
## Maneja a los capitanes de la IA. También sirve de jugador simulado en pruebas y mediciones.
## skilled: pelea, esquiva, busca cajas y da órdenes. simple: solo se acerca y pelea.

## Distancia a la que vale la pena desviarse por una caja.
const CRATE_INTEREST := 7.0
## Los enemigos más lejanos no influyen en cómo esquiva ni hacia dónde escapa.
const DANGER := 9.0
const RETREAT_DISTANCE := 4.5


static func play(sim: CombatSim, side: int, skilled := true) -> CaptainInput:
	var me := sim.sides[side].captain
	if me == null or not me.alive():
		return CaptainInput.new()
	var enemies: Array[CombatSim.Fighter] = []
	var target: CombatSim.Fighter = null
	var nearest := INF
	for enemy in sim.fighters:
		if enemy.side != side and enemy.alive():
			var distance := me.position.distance_squared_to(enemy.position)
			if distance < DANGER * DANGER:
				enemies.append(enemy)
			if distance < nearest:
				nearest = distance
				target = enemy
	if target == null:
		return CaptainInput.create(_towards(sim, me, _to_crate(sim, me)))
	var offset := target.position - me.position
	var is_clear := not me.unit.species.is_ranged() or sim.layout.is_clear(me.position, target.position)
	var move := offset if not is_clear or offset.length() > CombatSim.attack_range(me) * 0.85 else Vector2.ZERO
	if not skilled:
		return CaptainInput.create(_towards(sim, me, move))
	if me.unit.species.is_ranged() and offset.length() < 2.8:
		move = _flee(sim, me, enemies)
	elif _is_weak(sim, me) and offset.length() < RETREAT_DISTANCE:
		move = _flee(sim, me, enemies)
	else:
		move = _towards(sim, me, move)
	var crate := _to_crate(sim, me)
	if crate != Vector2.ZERO:
		move = _towards(sim, me, crate)
	return CaptainInput.create(_dodge(sim, me, enemies, move), _order(sim, me, offset.length()))


## Con poca vida se aleja mientras los suyos pelean. En la Furia ya no sirve esperar.
static func _is_weak(sim: CombatSim, me: CombatSim.Fighter) -> bool:
	return (me.hp < me.max_hp * 0.3 and sim.count_alive(me.side) > 1
		and sim.tick < GameData.balance.overtime_start * CombatSim.TICKS_PER_SECOND)


## Derecho si no hay obstáculos; si los hay, por el camino que los rodea.
static func _towards(sim: CombatSim, me: CombatSim.Fighter, offset: Vector2) -> Vector2:
	if offset == Vector2.ZERO or sim.layout.is_clear(me.position, me.position + offset, CombatSim.OBSTACLE_SPACING):
		return offset
	var path := sim.route(me.cell, HexGrid.cell_at((me.position + offset).limit_length(CombatSim.WALK_RADIUS)))
	return HexGrid.center(path[mini(2, path.size() - 1)]) - me.position if path.size() > 1 else offset


static func _to_crate(sim: CombatSim, me: CombatSim.Fighter) -> Vector2:
	var best := Vector2.ZERO
	var best_distance := CRATE_INTEREST
	for crate in sim.crates:
		if crate.owner >= 0 and crate.owner != me.side:
			continue
		var offset := crate.position - me.position
		if offset.length() < best_distance:
			best_distance = offset.length()
			best = offset
	# Ya está encima, esperando que caiga.
	return Vector2.ZERO if best.length() < 0.6 else best


## Con poca vida llama a los suyos; si no, concentra el ataque.
static func _order(sim: CombatSim, me: CombatSim.Fighter, enemy_distance: float) -> CaptainInput.Order:
	var side := sim.sides[me.side]
	if sim.tick < side.order_ready or enemy_distance > 7.0 or sim.count_alive(me.side) < 2:
		return CaptainInput.Order.NONE
	return CaptainInput.Order.REGROUP if me.hp < me.max_hp * 0.45 else CaptainInput.Order.ADVANCE


## Sale de la zona marcada un cuarto de segundo después de que aparece: lo que tarda una persona.
static func _dodge(sim: CombatSim, me: CombatSim.Fighter, enemies: Array[CombatSim.Fighter], move: Vector2) -> Vector2:
	var notice := GameData.balance.captain_warning_seconds * CombatSim.TICKS_PER_SECOND - 5.0
	for enemy in enemies:
		if enemy.windup_until <= 0 or enemy.windup_target != me or enemy.windup_until - sim.tick > notice:
			continue
		var away := me.position - enemy.windup_at
		if away.length() <= enemy.windup_radius:
			return away if away.length() > 0.2 else (enemy.position - me.position).orthogonal()
	return move


static func _flee(sim: CombatSim, me: CombatSim.Fighter, enemies: Array[CombatSim.Fighter]) -> Vector2:
	var best := Vector2.ZERO
	var best_score := -INF
	for turn in 8:
		var direction := Vector2.from_angle(turn * PI / 4.0)
		var point := (me.position + direction * 1.6).limit_length(CombatSim.WALK_RADIUS)
		var score := -0.02 * point.length() - (1.0 if sim.layout.blocks(point, CombatSim.OBSTACLE_SPACING) else 0.0)
		for enemy in enemies:
			score -= 1.0 / maxf(point.distance_to(enemy.position), 0.3)
		if score > best_score:
			best_score = score
			best = direction
	return best
