class_name CombatSim
extends RefCounted
## Combate puro y determinista a 20 pasos por segundo, sin nodos.
## Con `record` activo guarda los eventos que CombatView reproduce.
## Con control_captain(), el capitán del lado 0 obedece a un CaptainInput por paso y se mueve
## libremente; los demás siguen en celdas y lo ven en la celda libre más cercana.

const TICKS_PER_SECOND := 20
const CELL_SPACING := 1.7320508
## Límites del capitán y separación mínima con otras unidades.
const BOUNDS := Vector2(4.9, 3.9)
const ENEMY_SPACING := 1.0
const ALLY_SPACING := 0.75


class Ability:
	var data: AbilityData
	var cooldown: float
	var remaining: float


class Fighter:
	var index: int
	var side: int
	var unit: UnitState
	var cell: int
	var max_hp: float
	var hp: float
	var damage: float
	var reduction: float
	var attack_interval: float
	var reach: int
	var damage_taken := 1.0
	var step_ticks: int
	var wake_tick := 0
	var bleed := 0.0
	var scent_radius := 0
	var abilities: Array[Ability] = []
	var attack_timer := 0.0
	var move_ticks := 0
	var path_retry_tick := 0
	var target: Fighter
	var last_in_reach_tick := 0
	var stunned_until := 0
	var taunter: Fighter
	var taunted_until := 0
	var shield := 0.0
	var shield_until := 0
	var haste := 0.0
	var haste_until := 0
	var pending_damage := 0.0
	var pending_heal := 0.0
	var from_cell := 0
	## Golpe avisado contra el capitán controlado; 0 si no hay.
	var windup_until := 0
	var windup_at := Vector2.ZERO
	var windup_radius := 0.0

	func alive() -> bool:
		return hp > 0.0


class Result:
	## 0 o 1; -1 en empate.
	var winner := -1
	var ticks := 0
	var timed_out := false
	var survivors := [0, 0]
	var life_fraction := [0.0, 0.0]
	var events: Array[Dictionary] = []
	var fighters: Array[Fighter] = []

	func seconds() -> float:
		return float(ticks) / TICKS_PER_SECOND


var record := false
var tick := 0
var fighters: Array[Fighter] = []
## Capitán controlado por el jugador; null si pelea solo.
var captain: Fighter
var captain_position := Vector2.ZERO
var captain_facing := Vector2(0, -1)
## Una entrada codificada por paso: basta para repetir el combate.
var input_log := PackedInt32Array()
var _input := CaptainInput.new()
var _captain_speed := 0.0
var _swing_until := 0
var _result := Result.new()
var _occupied := PackedByteArray()
var _sides: Array = [[], []]
var _retarget_ticks := GameData.balance.retarget_seconds * TICKS_PER_SECOND


static func run(team_a: Array[UnitState], team_b: Array[UnitState], record_events := false) -> Result:
	var sim := CombatSim.new()
	sim.record = record_events
	sim.setup(team_a, team_b)
	return sim.resolve()


func setup(team_a: Array[UnitState], team_b: Array[UnitState]) -> void:
	_occupied.resize(HexGrid.CELL_COUNT)
	for unit in team_a:
		_add_fighter(unit, 0)
	for unit in team_b:
		_add_fighter(unit, 1)
	_result.fighters = fighters


func resolve() -> Result:
	while not is_over():
		step()
	return finish()


func is_over() -> bool:
	return tick >= int(GameData.balance.time_limit * TICKS_PER_SECOND) or _count_alive(0) == 0 or _count_alive(1) == 0


## Resultado en curso: los eventos se agregan a medida que avanza.
func result() -> Result:
	return _result


## Entrega el capitán del lado 0 al jugador. Se llama después de setup().
func control_captain() -> void:
	for fighter: Fighter in _sides[0]:
		if fighter.unit.is_captain:
			captain = fighter
			captain_position = HexGrid.center(fighter.cell)
			_captain_speed = GameData.balance.captain_speed
			if fighter.unit.drawbacks.has(&"heavy_legs"):
				_captain_speed *= 1.0 - GameData.drawback(&"heavy_legs").value


## Un paso con las órdenes del jugador.
func advance(input: CaptainInput) -> void:
	_input = input
	input_log.append(input.encode())
	step()


## Repite un combate a partir de sus entradas grabadas.
static func replay(team_a: Array[UnitState], team_b: Array[UnitState], inputs: PackedInt32Array) -> Result:
	var sim := CombatSim.new()
	sim.record = true
	sim.setup(team_a, team_b)
	sim.control_captain()
	for code in inputs:
		sim.advance(CaptainInput.decode(code))
	return sim.finish()


func finish() -> Result:
	for side in 2:
		_result.survivors[side] = _count_alive(side)
		var hp := 0.0
		var max_hp := 0.0
		for fighter: Fighter in _sides[side]:
			hp += maxf(fighter.hp, 0.0)
			max_hp += fighter.max_hp
		_result.life_fraction[side] = hp / max_hp
	_result.ticks = tick
	_result.timed_out = _result.survivors[0] > 0 and _result.survivors[1] > 0
	var difference: float = _result.life_fraction[0] - _result.life_fraction[1]
	if difference != 0.0:
		_result.winner = 0 if difference > 0.0 else 1
	# Rompe los ciclos de referencias entre combatientes para liberar memoria.
	for fighter in fighters:
		fighter.target = null
		fighter.taunter = null
	return _result


func step() -> void:
	tick += 1
	# Se alterna quién actúa primero para no favorecer un lado.
	var first := tick % 2
	for side: int in [first, 1 - first]:
		for fighter: Fighter in _sides[side]:
			if fighter.alive():
				_act(fighter)
	_resolve_pending()


func _add_fighter(unit: UnitState, side: int) -> void:
	var b := GameData.balance
	var f := Fighter.new()
	f.index = fighters.size()
	f.side = side
	f.unit = unit
	f.cell = HexGrid.formation_to_cell(unit.slot, side)
	f.from_cell = f.cell
	f.max_hp = unit.max_hp()
	f.hp = f.max_hp
	f.damage = unit.attack_damage()
	f.reduction = unit.damage_reduction()
	f.attack_interval = TICKS_PER_SECOND / unit.attacks_per_second()
	f.reach = unit.species.reach
	var move_speed := b.cells_per_second
	for id in unit.drawbacks:
		var data := GameData.drawback(id)
		match id:
			&"slow_start":
				f.wake_tick = int(data.value * TICKS_PER_SECOND)
			&"heavy_legs":
				move_speed *= 1.0 - data.value
			&"cracked_shell":
				f.damage_taken *= 1.0 + data.value
			&"parasites":
				f.bleed = data.value * f.max_hp / TICKS_PER_SECOND
			&"scent":
				f.scent_radius = data.radius
				f.damage_taken *= 1.0 + data.value
	f.step_ticks = roundi(TICKS_PER_SECOND / move_speed)
	for id in unit.abilities:
		var ability := Ability.new()
		ability.data = GameData.ability(id)
		ability.cooldown = unit.ability_cooldown(id) * TICKS_PER_SECOND
		ability.remaining = ability.cooldown * b.initial_cooldown_fraction
		f.abilities.append(ability)
	_occupied[f.cell] = 1
	fighters.append(f)
	_sides[side].append(f)


func _act(f: Fighter) -> void:
	for ability in f.abilities:
		ability.remaining -= 1.0
	f.attack_timer -= 1.0 + (f.haste if tick < f.haste_until else 0.0)
	if f.move_ticks > 0:
		f.move_ticks -= 1
		return
	if tick <= f.wake_tick or tick < f.stunned_until:
		f.windup_until = 0
		return
	if f == captain:
		_act_captain(f)
		return
	if f.windup_until > 0:
		if tick >= f.windup_until:
			_release_windup(f)
		return
	_update_target(f)
	if f.target == null:
		return
	for ability in f.abilities:
		if ability.remaining <= 0.0 and _cast(f, ability):
			ability.remaining = ability.cooldown
			return
	if HexGrid.distance(f.cell, f.target.cell) <= f.reach:
		if f.attack_timer <= 0.0:
			f.attack_timer = f.attack_interval
			if f.target == captain:
				_start_windup(f)
				return
			_emit({"type": "attack", "unit": f.index, "target": f.target.index})
			_hit(f, f.target, 1.0)
		return
	if tick < f.path_retry_tick:
		return
	var next := HexGrid.next_step(f.cell, f.target.cell, f.reach, _occupied)
	if next >= 0:
		_move(f, next)
		f.move_ticks = f.step_ticks - 1
		_emit({"type": "move", "unit": f.index, "cell": next, "ticks": f.step_ticks})
	else:
		# Encerrado: buscar camino es caro y el tablero no cambia en cada paso.
		f.path_retry_tick = tick + 4


func _update_target(f: Fighter) -> void:
	if f.taunter != null:
		if f.taunter.alive() and tick < f.taunted_until:
			f.target = f.taunter
			f.last_in_reach_tick = tick
			return
		f.taunter = null
	if f.target != null and f.target.alive():
		if HexGrid.distance(f.cell, f.target.cell) <= f.reach:
			f.last_in_reach_tick = tick
			return
		if tick - f.last_in_reach_tick < _retarget_ticks:
			return
	f.last_in_reach_tick = tick
	f.target = _pick_target(f)


func _pick_target(f: Fighter) -> Fighter:
	var best: Fighter = null
	var best_scent := false
	var best_distance := 0
	for enemy: Fighter in _sides[1 - f.side]:
		if not enemy.alive():
			continue
		var d := HexGrid.distance(f.cell, enemy.cell)
		var scent := d <= enemy.scent_radius
		var better := best == null
		if not better:
			if scent != best_scent:
				better = scent
			elif d != best_distance:
				better = d < best_distance
			else:
				better = enemy.hp < best.hp
		if better:
			best = enemy
			best_scent = scent
			best_distance = d
	return best


## Devuelve false si no hay un objetivo válido; en ese caso no gasta el cooldown.
func _cast(f: Fighter, ability: Ability) -> bool:
	var data := ability.data
	var targets: Array[Fighter] = []
	var manual := f == captain
	var in_reach := manual or HexGrid.distance(f.cell, f.target.cell) <= f.reach
	match data.id:
		&"charge":
			if manual:
				if not _dash(f, data.reach):
					return false
			else:
				var landing := _landing_cell(f, f.target, data.reach)
				if landing < 0:
					return false
				_move(f, landing)
			targets = [f.target]
			_hit(f, f.target, data.power)
			f.target.stunned_until = maxi(f.target.stunned_until, _until(data.duration))
		&"leap":
			var farthest: Fighter = null
			for enemy in _enemies_within(f, data.reach):
				if _landing_cell(f, enemy, data.reach) >= 0:
					farthest = enemy
			if farthest == null:
				return false
			_move(f, _landing_cell(f, farthest, data.reach))
			f.target = farthest
			f.last_in_reach_tick = tick
			targets = [farthest]
			_hit(f, farthest, data.power)
		&"shell":
			if not in_reach:
				return false
			f.shield = f.max_hp * data.power
			f.shield_until = _until(data.duration)
			targets = [f]
		&"taunt":
			targets = _enemies_within(f, data.radius)
			if targets.is_empty():
				return false
			for enemy in targets:
				enemy.taunter = f
				enemy.taunted_until = _until(data.duration)
		&"acid":
			if manual:
				var ahead := _enemies_ahead(f, data.reach)
				f.target = null if ahead.is_empty() else ahead[0]
			if f.target == null or HexGrid.distance(f.cell, f.target.cell) > data.reach:
				return false
			for enemy: Fighter in _sides[1 - f.side]:
				if enemy.alive() and HexGrid.distance(enemy.cell, f.target.cell) <= data.radius:
					targets.append(enemy)
					_hit(f, enemy, data.power)
		&"volley":
			targets = _enemies_ahead(f, data.reach) if manual else _enemies_within(f, data.reach)
			if targets.is_empty():
				return false
			targets = targets.slice(0, data.max_targets)
			for enemy in targets:
				_hit(f, enemy, data.power)
		&"jelly":
			var wounded := false
			for ally: Fighter in _sides[f.side]:
				if ally.alive() and HexGrid.distance(f.cell, ally.cell) <= data.radius:
					targets.append(ally)
					wounded = wounded or ally.hp < ally.max_hp
			if not wounded:
				return false
			for ally in targets:
				ally.pending_heal += ally.max_hp * data.power
		&"frenzy":
			if not in_reach:
				return false
			f.haste = data.power
			f.haste_until = _until(data.duration)
			targets = [f]
		_:
			return false
	if manual and data.id in [&"charge", &"leap"]:
		# El golpe ya se resolvió: esto solo le da tiempo al desplazamiento.
		f.move_ticks = 7 if data.id == &"leap" else 4
	if record:
		var indices: Array[int] = []
		for target in targets:
			indices.append(target.index)
		var event := {"type": "ability", "unit": f.index, "id": data.id, "targets": indices, "cell": f.cell,
			"cooldown": ability.cooldown, "until": _until(data.duration)}
		if manual:
			event["at"] = captain_position
		_emit(event)
	return true


## Enemigos vivos a `radius` celdas o menos, del más cercano al más lejano.
func _enemies_within(f: Fighter, radius: int) -> Array[Fighter]:
	var out: Array[Fighter] = []
	for enemy: Fighter in _sides[1 - f.side]:
		if enemy.alive() and HexGrid.distance(f.cell, enemy.cell) <= radius:
			out.append(enemy)
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		var da := HexGrid.distance(f.cell, a.cell)
		var db := HexGrid.distance(f.cell, b.cell)
		return da < db if da != db else a.index < b.index)
	return out


## Celda libre junto al objetivo más cercana a la unidad; -1 si no hay.
func _landing_cell(f: Fighter, target: Fighter, reach: int) -> int:
	if HexGrid.distance(f.cell, target.cell) <= 1:
		return f.cell
	var best := -1
	for cell in HexGrid.neighbors(target.cell):
		if _occupied[cell] != 0 or HexGrid.distance(f.cell, cell) > reach:
			continue
		if best < 0 or HexGrid.distance(f.cell, cell) < HexGrid.distance(f.cell, best):
			best = cell
	return best


func _move(f: Fighter, cell: int) -> void:
	_occupied[f.cell] = 0
	f.from_cell = f.cell
	f.cell = cell
	_occupied[cell] = 1
	if f == captain:
		captain_position = HexGrid.center(cell)


func _hit(source: Fighter, target: Fighter, multiplier: float) -> void:
	target.pending_damage += (source.damage * multiplier * (1.0 - target.reduction)
		* target.damage_taken * _overtime())


func _overtime() -> float:
	var b := GameData.balance
	var extra := float(tick) / TICKS_PER_SECOND - b.overtime_start
	return 1.0 + maxf(extra, 0.0) * b.overtime_per_second


## Aplica todo junto al final del paso: dos unidades pueden caer a la vez.
func _resolve_pending() -> void:
	for f in fighters:
		if f.hp <= 0.0 or (f.pending_damage == 0.0 and f.pending_heal == 0.0 and f.bleed == 0.0):
			continue
		var bleed := f.bleed * _overtime()
		var incoming := f.pending_damage
		if tick < f.shield_until and f.shield > 0.0:
			var absorbed := minf(f.shield, incoming)
			f.shield -= absorbed
			incoming -= absorbed
		f.hp = minf(f.hp + f.pending_heal, f.max_hp) - incoming - bleed
		if record:
			if f.pending_damage > 0.0:
				_emit({"type": "damage", "unit": f.index, "amount": f.pending_damage, "hp": f.hp, "shield": f.shield})
			if f.pending_heal > 0.0:
				_emit({"type": "heal", "unit": f.index, "amount": f.pending_heal, "hp": f.hp})
			if f.bleed > 0.0 and tick % TICKS_PER_SECOND == 0:
				_emit({"type": "bleed", "unit": f.index, "hp": f.hp})
		f.pending_damage = 0.0
		f.pending_heal = 0.0
		if not f.alive():
			f.hp = 0.0
			_occupied[f.cell] = 0
			_emit({"type": "death", "unit": f.index})


func _until(seconds: float) -> int:
	return tick + roundi(seconds * TICKS_PER_SECOND)


func _count_alive(side: int) -> int:
	var count := 0
	for fighter: Fighter in _sides[side]:
		if fighter.alive():
			count += 1
	return count


func _emit(event: Dictionary) -> void:
	if record:
		event["tick"] = tick
		_result.events.append(event)


## Dónde se ve una unidad ahora mismo, también a mitad de un paso entre celdas.
func position_of(f: Fighter) -> Vector2:
	if f == captain:
		return captain_position
	var to := HexGrid.center(f.cell)
	if f.move_ticks <= 0:
		return to
	return HexGrid.center(f.from_cell).lerp(to, 1.0 - float(f.move_ticks) / f.step_ticks)


func _act_captain(f: Fighter) -> void:
	if f.taunter != null and (not f.taunter.alive() or tick >= f.taunted_until):
		f.taunter = null
	if _input.move != Vector2.ZERO:
		captain_facing = _input.move
	if _input.cast >= 0 and _input.cast < f.abilities.size():
		var ability := f.abilities[_input.cast]
		if ability.remaining <= 0.0 and _cast(f, ability):
			ability.remaining = ability.cooldown
			return
		_emit({"type": "denied", "unit": f.index, "ready": ability.remaining <= 0.0})
	if _input.attack and f.attack_timer <= 0.0:
		_swing(f)
	if _input.move != Vector2.ZERO:
		var speed := _captain_speed * (GameData.balance.captain_swing_slow if tick < _swing_until else 1.0)
		_walk_captain(_input.move * speed / TICKS_PER_SECOND)


## Golpe en arco, o disparo recto al primer enemigo si el capitán pelea a distancia.
func _swing(f: Fighter) -> void:
	var b := GameData.balance
	var ranged := f.unit.species.is_ranged()
	var reach := f.reach * CELL_SPACING if ranged else b.captain_melee_range
	var aim := _aim(f, reach)
	var targets: Array[Fighter] = []
	for enemy: Fighter in _sides[1 - f.side]:
		if not enemy.alive():
			continue
		var offset := position_of(enemy) - captain_position
		if offset.length() > reach:
			continue
		if ranged:
			if offset.dot(aim) > 0.0 and absf(offset.cross(aim)) <= b.captain_ranged_width:
				targets.append(enemy)
		elif absf(aim.angle_to(offset)) <= deg_to_rad(b.captain_arc_degrees) / 2.0:
			targets.append(enemy)
	_sort_by_distance(targets)
	if ranged:
		targets = targets.slice(0, 1)
	for i in targets.size():
		_hit(f, targets[i], 1.0 if i == 0 else b.captain_cleave)
	f.attack_timer = f.attack_interval if not targets.is_empty() else minf(b.captain_whiff_seconds * TICKS_PER_SECOND, f.attack_interval)
	_swing_until = tick + roundi(b.captain_swing_seconds * TICKS_PER_SECOND)
	if record:
		var indices: Array[int] = []
		for target in targets:
			indices.append(target.index)
		_emit({"type": "swing", "unit": f.index, "aim": aim, "targets": indices, "reach": reach})


## Dirección del golpe: la elegida, corregida hacia el enemigo más alineado. Provocado, hacia quien provoca.
func _aim(f: Fighter, reach: float) -> Vector2:
	if f.taunter != null:
		return (position_of(f.taunter) - captain_position).normalized()
	var best := captain_facing
	var best_angle := deg_to_rad(GameData.balance.captain_aim_assist_degrees)
	for enemy: Fighter in _sides[1 - f.side]:
		var offset := position_of(enemy) - captain_position
		if enemy.alive() and offset.length() <= reach and absf(captain_facing.angle_to(offset)) < best_angle:
			best_angle = absf(captain_facing.angle_to(offset))
			best = offset.normalized()
	return best


## Enemigos al frente del capitán, del más cercano al más lejano.
func _enemies_ahead(f: Fighter, reach: int) -> Array[Fighter]:
	var aim := _aim(f, reach * CELL_SPACING)
	var out: Array[Fighter] = _enemies_within(f, reach).filter(func(enemy: Fighter) -> bool:
		return absf(aim.angle_to(position_of(enemy) - captain_position)) <= PI / 3.0)
	_sort_by_distance(out)
	return out


func _sort_by_distance(list: Array[Fighter]) -> void:
	list.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		var da := position_of(a).distance_squared_to(captain_position)
		var db := position_of(b).distance_squared_to(captain_position)
		return da < db if da != db else a.index < b.index)


## Embestida: corre recto hasta tocar a un enemigo, que queda en f.target. Devuelve false si no hay ninguno en el camino.
func _dash(f: Fighter, reach: int) -> bool:
	var aim := _aim(f, reach * CELL_SPACING)
	var point := captain_position
	for i in ceili(reach * CELL_SPACING / 0.1):
		for enemy: Fighter in _sides[1 - f.side]:
			if enemy.alive() and position_of(enemy).distance_to(point) <= ENEMY_SPACING + 0.15:
				f.target = enemy
				captain_position = point
				_update_captain_cell()
				return true
		point += aim * 0.1
		if absf(point.x) > BOUNDS.x or absf(point.y) > BOUNDS.y:
			break
	return false


## Camina deslizándose alrededor de las demás unidades.
func _walk_captain(offset: Vector2) -> void:
	var goal := captain_position + offset
	for attempt in 2:
		for other in fighters:
			if other == captain or not other.alive():
				continue
			var spacing := _spacing(other)
			var away := goal - position_of(other)
			if away.length() < spacing and away.length() > 0.001:
				goal = position_of(other) + away.normalized() * spacing
	goal = goal.clamp(-BOUNDS, BOUNDS)
	# Encerrado entre dos unidades: solo puede separarse, nunca encimarse más.
	for other in fighters:
		if other == captain or not other.alive():
			continue
		var distance := goal.distance_to(position_of(other))
		if distance < _spacing(other) - 0.01 and distance < captain_position.distance_to(position_of(other)):
			return
	captain_position = goal
	_update_captain_cell()


func _spacing(other: Fighter) -> float:
	return ALLY_SPACING if other.side == captain.side else ENEMY_SPACING


## La celda libre más cercana es la que los demás ven ocupada.
func _update_captain_cell() -> void:
	var best := captain.cell
	var best_distance := HexGrid.center(best).distance_squared_to(captain_position)
	for cell in HexGrid.CELL_COUNT:
		var distance := HexGrid.center(cell).distance_squared_to(captain_position)
		if _occupied[cell] == 0 and distance < best_distance:
			best = cell
			best_distance = distance
	if best != captain.cell:
		_occupied[captain.cell] = 0
		captain.from_cell = captain.cell
		captain.cell = best
		_occupied[best] = 1


## Avisa el golpe. Cuerpo a cuerpo se esquiva alejándose de quien ataca; un disparo, saliendo del punto marcado.
func _start_windup(f: Fighter) -> void:
	var b := GameData.balance
	f.windup_until = tick + roundi(b.captain_warning_seconds * TICKS_PER_SECOND)
	if f.unit.species.is_ranged():
		f.windup_at = captain_position
		f.windup_radius = b.captain_dodge_ranged
	else:
		f.windup_at = position_of(f)
		# Quedarse quieto nunca esquiva, aunque el golpe empiece desde lejos.
		f.windup_radius = maxf(b.captain_dodge_melee, captain_position.distance_to(f.windup_at) + 0.25)
	_emit({"type": "windup", "unit": f.index, "at": f.windup_at, "radius": f.windup_radius, "until": f.windup_until})


func _release_windup(f: Fighter) -> void:
	f.windup_until = 0
	if not captain.alive():
		return
	_emit({"type": "attack", "unit": f.index, "target": captain.index, "at": f.windup_at if f.unit.species.is_ranged() else captain_position})
	if captain_position.distance_to(f.windup_at) <= f.windup_radius:
		_hit(f, captain, 1.0)
	else:
		_emit({"type": "miss", "unit": captain.index, "source": f.index})
