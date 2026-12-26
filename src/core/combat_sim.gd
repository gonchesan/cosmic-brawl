class_name CombatSim
extends RefCounted
## Combate puro y determinista a 20 pasos por segundo, sin nodos.
## Con `record` activo guarda los eventos que CombatView reproduce.
## Pelean todos contra todos: cada equipo es un lado, y el 0 es el del jugador.
## Los capitanes se mueven libremente según un CaptainInput por paso; sus esbirros los siguen y
## pelean solos en celdas, y ven a cada capitán en la celda libre más cercana.

const TICKS_PER_SECOND := 20
const PILOT_TICKS := 3
const CELL_SPACING := 1.7320508
## Hasta dónde llegan los capitanes, y separación mínima con otras unidades y con los obstáculos.
const WALK_RADIUS := HexGrid.RADIUS - 0.8
const OBSTACLE_SPACING := 0.5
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
	## Duración del paso en curso.
	var move_total := 1
	## Lugar junto al capitán, relativo a él.
	var post := Vector2.ZERO
	var scan_tick := 0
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
	var slow := 0.0
	var slow_until := 0
	var basic_hits := 0
	var pending_damage := 0.0
	var pending_heal := 0.0
	## Índice de quien causó cada parte de lo pendiente -> cantidad.
	var damage_sources: Dictionary[int, float] = {}
	var heal_sources: Dictionary[int, float] = {}
	## Totales del combate. El daño incluye lo que absorbe un escudo, pero no lo que sobra al matar;
	## la curación, solo la vida recuperada.
	var damage_dealt := 0.0
	var healing_done := 0.0
	var kills := 0
	## Dónde está ahora mismo, también a mitad de un paso entre celdas, y hacia dónde mira un capitán.
	var position := Vector2.ZERO
	var facing := Vector2.UP
	var from_cell := 0
	var in_banner := false
	var power := 0.0
	var power_until := 0
	## Clones usados en este combate y paso en que vuelve; 0 si no hay uno en camino.
	var clones := 0
	var respawn_tick := 0
	## Golpe avisado contra un capitán; 0 si no hay.
	var windup_until := 0
	var windup_target: Fighter
	var windup_at := Vector2.ZERO
	var windup_radius := 0.0

	func alive() -> bool:
		return hp > 0.0


## Lo que comparte un equipo durante el combate.
class Squad:
	var fighters: Array[Fighter] = []
	var captain: Fighter
	var banner: BannerData
	## Líquido que tiene ahora, cuánto gastó en clones y cuánto ganó con sus bajas.
	var fluid := 0
	var spent := 0
	var stolen := 0
	## Puerta por la que entró.
	var gate := Vector2.ZERO
	## Paso en que se quedó sin nadie; 0 si sigue en la ronda.
	var out_tick := 0
	var favor := 0.0
	var last_kill_tick := -10000
	var last_action_tick := 0
	var order := CaptainInput.Order.NONE
	var order_until := 0
	var order_ready := 0
	var order_target: Fighter


class Crate:
	var id: int
	var data: CrateData
	var position: Vector2
	var lands_at: int
	var expires_at: int
	## Lado al que la envió el Emperador; -1 si es de quien llegue primero.
	var owner := -1
	var bonus := 1.0


class Result:
	## Lados del primero al último puesto.
	var ranking: Array[int] = []
	var winner := 0
	var ticks := 0
	var timed_out := false
	## Lo que sigue tiene una entrada por lado.
	var life_fraction: Array[float] = []
	var fluid: Array[int] = []
	var fluid_spent: Array[int] = []
	var fluid_stolen: Array[int] = []
	var favor: Array[float] = []
	var events: Array[Dictionary] = []
	var fighters: Array[Fighter] = []

	func seconds() -> float:
		return float(ticks) / TICKS_PER_SECOND


var record := false
var tick := 0
var fighters: Array[Fighter] = []
var sides: Array[Squad] = []
var layout: ArenaLayout
## Cajas anunciadas o en el suelo.
var crates: Array[Crate] = []
## Una entrada codificada por paso del lado 0: basta para repetir el combate.
var input_log := PackedInt32Array()
var _inputs: Array[CaptainInput] = []
var _rng := RandomNumberGenerator.new()
var _next_crate := 0
var _next_crate_tick := 0
var _result := Result.new()
## 1 en las celdas con unidades, con obstáculos o fuera de la arena.
var _occupied := PackedByteArray()
var _paths := AStar2D.new()
var _retarget_ticks := GameData.balance.retarget_seconds * TICKS_PER_SECOND


## `teams` tiene las unidades de cada equipo. `fluids` es su líquido: con 0 nadie revive.
## `layout_index` elige los obstáculos; negativo, sin ninguno.
func setup(teams: Array, fight_seed := 0, fluids := [], favors := [], layout_index := -1) -> void:
	_rng.seed = fight_seed
	_build_cells(layout_index)
	var gates := range(teams.size())
	for i in range(gates.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var swap: int = gates[i]
		gates[i] = gates[j]
		gates[j] = swap
	for i in teams.size():
		var side := Squad.new()
		side.gate = ArenaLayout.gate(gates[i], teams.size())
		side.fluid = fluids[i] if i < fluids.size() else 0
		side.favor = favors[i] if i < favors.size() else 0.0
		sides.append(side)
		_inputs.append(CaptainInput.new())
		for unit: UnitState in teams[i]:
			_add_fighter(unit, i)
		_place_squad(side)
	var b := GameData.balance
	_next_crate_tick = roundi((b.crate_first - b.crate_warning) * TICKS_PER_SECOND)
	_result.fighters = fighters


func _build_cells(layout_index: int) -> void:
	layout = ArenaLayout.create(layout_index)
	_occupied.resize(HexGrid.CELL_COUNT)
	for cell in HexGrid.CELL_COUNT:
		if HexGrid.is_inside(cell) and not layout.blocks(HexGrid.center(cell)):
			_paths.add_point(cell, HexGrid.center(cell))
		else:
			_occupied[cell] = 1
	for cell in _paths.get_point_ids():
		for next in HexGrid.neighbors(cell):
			if next > cell and _paths.has_point(next):
				_paths.connect_points(cell, next)


func _set_occupied(cell: int, taken: bool) -> void:
	_occupied[cell] = int(taken)
	_paths.set_point_disabled(cell, taken)


## El capitán en la puerta mirando al centro, y los suyos alrededor.
func _place_squad(side: Squad) -> void:
	var minions := side.fighters.filter(func(f: Fighter) -> bool: return not f.unit.is_captain)
	for i in minions.size():
		minions[i].post = Vector2.from_angle(TAU * (i + 0.5) / minions.size()) * GameData.balance.squad_spacing
	for f in side.fighters:
		f.facing = -side.gate.normalized()
		put(f, HexGrid.nearest(side.gate + f.post, _occupied))


## Pone a una unidad quieta en una celda libre.
func put(f: Fighter, cell: int) -> void:
	if f.cell >= 0:
		_set_occupied(f.cell, false)
	f.cell = cell
	f.from_cell = cell
	f.position = HexGrid.center(cell)
	f.move_ticks = 0
	_set_occupied(cell, true)


## Resuelve el combate con todos los capitanes en manos de la IA.
func resolve() -> Result:
	while not is_over():
		advance(pilot(0))
	return finish()


## Un paso con las órdenes del lado 0. A los rivales los maneja siempre la IA.
func advance(input: CaptainInput) -> void:
	input_log.append(input.encode())
	var next: Array[CaptainInput] = [input]
	for side in range(1, sides.size()):
		next.append(pilot(side))
	_inputs = next
	step()


## Lo que haría la IA con un capitán. Decide cada PILOT_TICKS y mientras tanto sigue caminando.
func pilot(side: int) -> CaptainInput:
	if tick % PILOT_TICKS == 0:
		return CaptainPilot.play(self, side)
	var input := CaptainInput.new()
	input.move = _inputs[side].move
	return input


## Repite un combate a partir de sus entradas grabadas.
static func replay(teams: Array, inputs: PackedInt32Array, fight_seed := 0, fluids := [], favors := [], layout_index := -1) -> Result:
	var sim := CombatSim.new()
	sim.record = true
	sim.setup(teams, fight_seed, fluids, favors, layout_index)
	for code in inputs:
		sim.advance(CaptainInput.decode(code))
	return sim.finish()


## Resultado en curso: los eventos se agregan a medida que avanza.
func result() -> Result:
	return _result


func is_over() -> bool:
	return tick >= int(GameData.balance.time_limit * TICKS_PER_SECOND) or count_standing() <= 1


## Equipos que siguen en la ronda.
func count_standing() -> int:
	var count := 0
	for side in sides:
		if side.out_tick == 0:
			count += 1
	return count


## Sin nadie en pie ni clones en camino.
func _is_out(side: Squad) -> bool:
	for fighter in side.fighters:
		if fighter.alive() or fighter.respawn_tick > 0:
			return false
	return true


func _update_fallen() -> void:
	for i in sides.size():
		if sides[i].out_tick == 0 and _is_out(sides[i]):
			sides[i].out_tick = tick
			_emit({"type": "out", "side": i})


## Puestos: primero los que siguen en pie, por vida; después los caídos, del último al primero.
func finish() -> Result:
	var damage: Array[float] = []
	for side in sides:
		var hp := 0.0
		var max_hp := 0.0
		var dealt := 0.0
		for fighter in side.fighters:
			hp += maxf(fighter.hp, 0.0)
			max_hp += fighter.max_hp
			dealt += fighter.damage_dealt
		damage.append(dealt)
		_result.life_fraction.append(hp / max_hp)
		_result.fluid.append(side.fluid)
		_result.fluid_spent.append(side.spent)
		_result.fluid_stolen.append(side.stolen)
		_result.favor.append(side.favor)
	_result.ticks = tick
	_result.timed_out = count_standing() > 1
	_result.ranking.assign(range(sides.size()))
	_result.ranking.sort_custom(func(a: int, b: int) -> bool:
		var out_a := sides[a].out_tick if sides[a].out_tick > 0 else tick + 1
		var out_b := sides[b].out_tick if sides[b].out_tick > 0 else tick + 1
		if out_a != out_b:
			return out_a > out_b
		if _result.life_fraction[a] != _result.life_fraction[b]:
			return _result.life_fraction[a] > _result.life_fraction[b]
		return damage[a] > damage[b] if damage[a] != damage[b] else a < b)
	_result.winner = _result.ranking[0]
	# Rompe los ciclos de referencias entre combatientes para liberar memoria.
	for fighter in fighters:
		fighter.target = null
		fighter.taunter = null
		fighter.windup_target = null
	for side in sides:
		side.order_target = null
	return _result


func step() -> void:
	tick += 1
	_update_crates()
	if tick % 4 == 0:
		_update_banners()
	for side in sides.size():
		_update_side(side)
	# Se turnan para actuar primero, para no favorecer a ninguno.
	for i in sides.size():
		for fighter in sides[(tick + i) % sides.size()].fighters:
			if fighter.alive():
				_act(fighter)
	_resolve_pending()
	_update_clones()
	_update_fallen()


func _add_fighter(unit: UnitState, side: int) -> void:
	var b := GameData.balance
	var f := Fighter.new()
	f.index = fighters.size()
	f.side = side
	f.unit = unit
	f.cell = -1
	f.max_hp = unit.max_hp()
	f.hp = f.max_hp
	f.reduction = unit.damage_reduction()
	f.damage = unit.attack_damage()
	f.attack_interval = TICKS_PER_SECOND / unit.attacks_per_second()
	f.reach = unit.species.reach
	if unit.species.trait_id == &"quartz":
		f.damage_taken *= 1.0 - unit.species.trait_value
	for id in unit.drawbacks:
		var data := GameData.drawback(id)
		match id:
			&"slow_start":
				f.wake_tick = int(data.value * TICKS_PER_SECOND)
			&"cracked_shell":
				f.damage_taken *= 1.0 + data.value
			&"parasites":
				f.bleed = data.value * f.max_hp / TICKS_PER_SECOND
			&"scent":
				f.scent_radius = data.radius
				f.damage_taken *= 1.0 + data.value
	f.step_ticks = roundi(TICKS_PER_SECOND / b.cells_per_second)
	for id in unit.abilities:
		var ability := Ability.new()
		ability.data = GameData.ability(id)
		ability.cooldown = unit.ability_cooldown(id) * TICKS_PER_SECOND
		ability.remaining = ability.cooldown * b.initial_cooldown_fraction
		f.abilities.append(ability)
	fighters.append(f)
	sides[side].fighters.append(f)
	if unit.is_captain:
		sides[side].captain = f
		if not unit.banner.is_empty():
			sides[side].banner = GameData.banner(unit.banner)


func _act(f: Fighter) -> void:
	for ability in f.abilities:
		ability.remaining -= 1.0
	f.attack_timer -= (1.0 + (f.haste if tick < f.haste_until else 0.0) + _banner(f, &"haste")) * (1.0 - (f.slow if tick < f.slow_until else 0.0))
	if f.move_ticks > 0:
		f.move_ticks -= 1
		_place_step(f)
		return
	if tick <= f.wake_tick or tick < f.stunned_until:
		f.windup_until = 0
		return
	if _is_captain(f):
		_act_captain(f)
		return
	if f.windup_until > 0:
		if tick >= f.windup_until:
			_release_windup(f)
		return
	_update_target(f)
	if _follow_order(f):
		return
	if f.target == null:
		_follow_captain(f)
		return
	for ability in f.abilities:
		if ability.remaining <= 0.0 and _cast(f, ability):
			ability.remaining = ability.cooldown
			return
	if _can_hit(f, f.target):
		if f.attack_timer <= 0.0:
			f.attack_timer = f.attack_interval
			if _is_captain(f.target):
				_start_windup(f)
				return
			_emit({"type": "attack", "unit": f.index, "target": f.target.index})
			_basic_hit(f)
		return
	if tick < f.path_retry_tick:
		return
	_step_towards(f, f.target.cell)


## A su alcance y, si dispara, sin obstáculos en el medio.
func _can_hit(f: Fighter, target: Fighter) -> bool:
	return HexGrid.distance(f.cell, target.cell) <= f.reach and _sees(f, target)


func _sees(f: Fighter, target: Fighter) -> bool:
	return f.reach <= 2 or layout.is_clear(HexGrid.center(f.cell), HexGrid.center(target.cell))


func _update_target(f: Fighter) -> void:
	if f.taunter != null:
		if f.taunter.alive() and tick < f.taunted_until:
			f.target = f.taunter
			f.last_in_reach_tick = tick
			return
		f.taunter = null
	var side := sides[f.side]
	if side.order == CaptainInput.Order.ADVANCE and side.order_target != null:
		f.target = side.order_target
		f.last_in_reach_tick = tick
		return
	if f.target != null and f.target.alive():
		if _can_hit(f, f.target):
			f.last_in_reach_tick = tick
			# El cazador vuelve a elegir antes de cada golpe.
			if f.unit.species.trait_id == &"hunter" and f.attack_timer <= 0.0:
				f.target = _pick_target(f)
			return
		if not _is_strayed(f) and tick - f.last_in_reach_tick < _retarget_ticks:
			return
	elif f.target == null and tick < f.scan_tick:
		return
	f.last_in_reach_tick = tick
	f.scan_tick = tick + 4
	f.target = _pick_target(f)


## Se alejó demasiado de su capitán: deja de perseguir.
func _is_strayed(f: Fighter) -> bool:
	var captain := sides[f.side].captain
	return captain != null and captain.alive() and HexGrid.distance(f.cell, captain.cell) > GameData.balance.squad_leash


## Con el capitán en pie solo cuentan los enemigos cercanos a la unidad o a él. Sin capitán, todos.
func _pick_target(f: Fighter) -> Fighter:
	var best: Fighter = null
	var best_scent := false
	var best_distance := 0
	var hunter := f.unit.species.trait_id == &"hunter"
	var captain := sides[f.side].captain
	var follows := captain != null and captain.alive()
	var strayed := _is_strayed(f)
	var engage := GameData.balance.squad_engage
	for enemy in fighters:
		if enemy.side == f.side or enemy.hp <= 0.0:
			continue
		var d := HexGrid.distance(f.cell, enemy.cell)
		if follows and d > f.reach and (strayed or d > engage) and HexGrid.distance(captain.cell, enemy.cell) > engage:
			continue
		var scent := d <= enemy.scent_radius
		# Para el cazador, todos los que tiene a su alcance están igual de cerca.
		if hunter:
			d = maxi(d, f.reach)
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
	var in_reach := _can_hit(f, f.target)
	match data.id:
		&"charge":
			var landing := _landing_cell(f, f.target, data.reach)
			if landing < 0 or not layout.is_clear(HexGrid.center(f.cell), HexGrid.center(landing)):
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
					# El capitán cae sobre el más cercano, para no alejarse de donde lo llevan.
					if _is_captain(f):
						break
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
			if HexGrid.distance(f.cell, f.target.cell) > data.reach:
				return false
			for enemy in fighters:
				if enemy.side != f.side and enemy.alive() and HexGrid.distance(enemy.cell, f.target.cell) <= data.radius:
					targets.append(enemy)
					_hit(f, enemy, data.power)
		&"volley":
			targets = _enemies_within(f, data.reach).filter(func(e: Fighter) -> bool:
				return layout.is_clear(HexGrid.center(f.cell), HexGrid.center(e.cell)))
			if targets.is_empty():
				return false
			targets = targets.slice(0, data.max_targets)
			for enemy in targets:
				_hit(f, enemy, data.power)
		&"jelly":
			var wounded := false
			for ally in sides[f.side].fighters:
				if ally.alive() and HexGrid.distance(f.cell, ally.cell) <= data.radius:
					targets.append(ally)
					wounded = wounded or ally.hp < ally.max_hp
			if not wounded:
				return false
			for ally in targets:
				_heal(f, ally, ally.max_hp * data.power)
		&"frenzy":
			if not in_reach:
				return false
			f.haste = data.power
			f.haste_until = _until(data.duration)
			targets = [f]
		_:
			return false
	if _is_captain(f) and data.id in [&"charge", &"leap"]:
		# El golpe ya se resolvió: esto solo le da tiempo al desplazamiento.
		f.move_ticks = 7 if data.id == &"leap" else 4
	if record:
		var indices: Array[int] = []
		for target in targets:
			indices.append(target.index)
		_emit({"type": "ability", "unit": f.index, "id": data.id, "targets": indices, "at": f.position,
			"cooldown": ability.cooldown, "until": _until(data.duration)})
	return true


## Enemigos vivos a `radius` celdas o menos, del más cercano al más lejano.
func _enemies_within(f: Fighter, radius: int) -> Array[Fighter]:
	var out: Array[Fighter] = []
	for enemy in fighters:
		if enemy.side != f.side and enemy.alive() and HexGrid.distance(f.cell, enemy.cell) <= radius:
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
	if cell == f.cell:
		return
	_set_occupied(f.cell, false)
	f.from_cell = f.cell
	f.cell = cell
	_set_occupied(cell, true)
	f.position = HexGrid.center(cell)


## Golpe básico con el rasgo de la especie. Las habilidades no lo activan.
func _basic_hit(f: Fighter) -> void:
	var target := f.target
	var value := f.unit.species.trait_value
	var dealt := _hit(f, target, 1.0)
	f.basic_hits += 1
	match f.unit.species.trait_id:
		&"grip":
			if f.basic_hits % int(value) == 0:
				target.stunned_until = maxi(target.stunned_until, _until(0.5))
				_emit({"type": "status", "unit": target.index, "status": "stun", "until": target.stunned_until})
		&"drain":
			if f.hp < f.max_hp:
				_heal(f, f, dealt * value)
		&"splash":
			for enemy in fighters:
				if enemy != target and enemy.side != f.side and enemy.alive() and HexGrid.distance(enemy.cell, target.cell) <= 1:
					_hit(f, enemy, value)
		&"glow":
			var wounded: Fighter = null
			for ally in sides[f.side].fighters:
				if ally.alive() and ally.hp < ally.max_hp and (wounded == null or ally.hp / ally.max_hp < wounded.hp / wounded.max_hp):
					wounded = ally
			if wounded != null:
				_heal(f, wounded, dealt * value)
		&"daze":
			target.slow = value
			target.slow_until = _until(2.0)
			_emit({"type": "status", "unit": target.index, "status": "daze", "until": target.slow_until})


## Devuelve el daño causado, antes de escudos.
func _hit(source: Fighter, target: Fighter, multiplier: float) -> float:
	var power := (1.0 + _banner(source, &"wrath")) * (1.0 + (source.power if tick < source.power_until else 0.0))
	var amount := (source.damage * power * multiplier * (1.0 - target.reduction) * target.damage_taken
		* (1.0 - _banner(target, &"bastion")) * _overtime())
	target.pending_damage += amount
	target.damage_sources[source.index] = target.damage_sources.get(source.index, 0.0) + amount
	return amount


func _heal(source: Fighter, target: Fighter, amount: float) -> void:
	target.pending_heal += amount
	target.heal_sources[source.index] = target.heal_sources.get(source.index, 0.0) + amount


## Reparte `effective` entre quienes causaron `total`, en proporción a su parte.
func _split(sources: Dictionary[int, float], total: float, effective: float) -> Dictionary[int, float]:
	var credits: Dictionary[int, float] = {}
	for index in sources:
		credits[index] = sources[index] / total * effective
	return credits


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
		var absorbed := 0.0
		if tick < f.shield_until and f.shield > 0.0:
			absorbed = minf(f.shield, incoming)
			f.shield -= absorbed
			incoming -= absorbed
		var healed := minf(f.hp + f.pending_heal, f.max_hp)
		var heal_credits := {}
		var damage_credits := {}
		if f.pending_heal > 0.0:
			heal_credits = _split(f.heal_sources, f.pending_heal, healed - f.hp)
			for index: int in heal_credits:
				fighters[index].healing_done += heal_credits[index]
		if f.pending_damage > 0.0:
			damage_credits = _split(f.damage_sources, f.pending_damage, absorbed + minf(incoming, healed))
			for index: int in damage_credits:
				fighters[index].damage_dealt += damage_credits[index]
		f.hp = healed - incoming - bleed
		if record:
			if f.pending_damage > 0.0:
				_emit({"type": "damage", "unit": f.index, "amount": f.pending_damage, "hp": f.hp, "shield": f.shield,
					"credits": damage_credits})
			if f.pending_heal > 0.0:
				_emit({"type": "heal", "unit": f.index, "amount": f.pending_heal, "hp": f.hp, "credits": heal_credits})
			if f.bleed > 0.0 and tick % TICKS_PER_SECOND == 0:
				_emit({"type": "bleed", "unit": f.index, "hp": f.hp})
		if not f.alive():
			_credit_kill(f, damage_credits)
		f.pending_damage = 0.0
		f.pending_heal = 0.0
		f.damage_sources.clear()
		f.heal_sources.clear()
		if not f.alive():
			f.hp = 0.0
			_set_occupied(f.cell, false)
			_emit({"type": "death", "unit": f.index})


func _until(seconds: float) -> int:
	return tick + roundi(seconds * TICKS_PER_SECOND)


func count_alive(side: int) -> int:
	var count := 0
	for fighter in sides[side].fighters:
		if fighter.alive():
			count += 1
	return count


func _emit(event: Dictionary) -> void:
	if record:
		event["tick"] = tick
		_result.events.append(event)


static func _is_captain(f: Fighter) -> bool:
	return f.unit.is_captain


static func attack_range(f: Fighter) -> float:
	return f.reach * CELL_SPACING + 0.4


func _place_step(f: Fighter) -> void:
	if not f.unit.is_captain:
		f.position = HexGrid.center(f.from_cell).lerp(HexGrid.center(f.cell), 1.0 - float(f.move_ticks) / f.move_total)


# --- Capitanes ---

func _act_captain(f: Fighter) -> void:
	var side := sides[f.side]
	var input := _inputs[f.side]
	if f.taunter != null and (not f.taunter.alive() or tick >= f.taunted_until):
		f.taunter = null
	f.target = f.taunter if f.taunter != null else _nearest_enemy(f)
	if f.target != null:
		for ability in f.abilities:
			if ability.remaining <= 0.0 and _cast(f, ability):
				ability.remaining = ability.cooldown
				side.last_action_tick = tick
				return
		if f.attack_timer <= 0.0 and f.target.position.distance_to(f.position) <= attack_range(f):
			_captain_attack(f)
			side.last_action_tick = tick
	if input.move != Vector2.ZERO:
		f.facing = input.move
		_walk(f, input.move * GameData.balance.captain_speed / TICKS_PER_SECOND)


## Golpe en arco cuerpo a cuerpo, o un disparo. Los rasgos solo actúan sobre el objetivo principal.
func _captain_attack(f: Fighter) -> void:
	f.attack_timer = f.attack_interval
	if f.unit.species.is_ranged():
		_emit({"type": "attack", "unit": f.index, "target": f.target.index})
		_basic_hit(f)
		return
	var aim := (f.target.position - f.position).normalized()
	var half_arc := deg_to_rad(GameData.balance.captain_arc_degrees) / 2.0
	var targets: Array[int] = [f.target.index]
	_basic_hit(f)
	for enemy in fighters:
		if enemy == f.target or enemy.side == f.side or not enemy.alive():
			continue
		var offset := enemy.position - f.position
		if offset.length() <= attack_range(f) and absf(aim.angle_to(offset)) <= half_arc + 0.001:
			targets.append(enemy.index)
			_hit(f, enemy, GameData.balance.captain_cleave)
	_emit({"type": "swing", "unit": f.index, "aim": aim, "targets": targets, "reach": attack_range(f)})


## Quien dispara se saltea a los que tiene a tiro pero tapados.
func _nearest_enemy(captain: Fighter) -> Fighter:
	var best: Fighter = null
	var best_distance := INF
	var shoots := captain.unit.species.is_ranged()
	for enemy in fighters:
		if enemy.side != captain.side and enemy.hp > 0.0:
			var distance := enemy.position.distance_squared_to(captain.position)
			if distance < best_distance and not (shoots and distance < 64.0 and not layout.is_clear(captain.position, enemy.position)):
				best = enemy
				best_distance = distance
	return best


## Camina deslizándose alrededor de las demás unidades y de los obstáculos.
func _walk(f: Fighter, offset: Vector2) -> void:
	var goal := f.position + offset
	var places := PackedVector2Array()
	var spacings := PackedFloat32Array()
	for other in fighters:
		if other != f and other.hp > 0.0:
			if other.position.distance_squared_to(f.position) < 4.0:
				places.append(other.position)
				spacings.append(ALLY_SPACING if other.side == f.side else ENEMY_SPACING)
	for obstacle in layout.obstacles:
		var spacing := obstacle.radius + OBSTACLE_SPACING
		if obstacle.at.distance_squared_to(f.position) < (spacing + 1.0) * (spacing + 1.0):
			places.append(obstacle.at)
			spacings.append(spacing)
	for attempt in 2:
		for i in places.size():
			var away := goal - places[i]
			if away.length_squared() < spacings[i] * spacings[i] and away.length_squared() > 0.000001:
				goal = places[i] + away.normalized() * spacings[i]
	goal = goal.limit_length(WALK_RADIUS)
	# Encerrado entre dos unidades: solo puede separarse, nunca encimarse más.
	for i in places.size():
		var distance := goal.distance_to(places[i])
		if distance < spacings[i] - 0.01 and distance < f.position.distance_to(places[i]):
			return
	f.position = goal
	_update_captain_cell(f)


## La celda libre más cercana es la que los demás ven ocupada.
func _update_captain_cell(f: Fighter) -> void:
	var best := f.cell
	var best_distance := HexGrid.center(best).distance_squared_to(f.position)
	# Casi siempre alcanza con mirar alrededor.
	if best_distance < 6.0:
		for cell in HexGrid.neighbors(f.cell):
			if _occupied[cell] == 0:
				var distance := HexGrid.center(cell).distance_squared_to(f.position)
				if distance < best_distance:
					best = cell
					best_distance = distance
	else:
		best = HexGrid.nearest(f.position, _occupied)
	if best != f.cell:
		_set_occupied(f.cell, false)
		f.from_cell = f.cell
		f.cell = best
		_set_occupied(best, true)


## Avisa el golpe. Cuerpo a cuerpo se esquiva alejándose de quien ataca; un disparo, saliendo del punto marcado.
func _start_windup(f: Fighter) -> void:
	var b := GameData.balance
	var captain := f.target
	f.windup_target = captain
	f.windup_until = tick + roundi(b.captain_warning_seconds * TICKS_PER_SECOND)
	if f.unit.species.is_ranged():
		f.windup_at = captain.position
		f.windup_radius = b.captain_dodge_ranged
	else:
		f.windup_at = f.position
		# Quedarse quieto nunca esquiva, aunque el golpe empiece desde lejos.
		f.windup_radius = maxf(b.captain_dodge_melee, captain.position.distance_to(f.windup_at) + 0.25)
	_emit({"type": "windup", "unit": f.index, "target": captain.index, "at": f.windup_at, "radius": f.windup_radius, "until": f.windup_until})


func _release_windup(f: Fighter) -> void:
	var captain := f.windup_target
	f.windup_until = 0
	if not captain.alive():
		return
	_emit({"type": "attack", "unit": f.index, "target": captain.index, "at": f.windup_at if f.unit.species.is_ranged() else captain.position})
	if captain.position.distance_to(f.windup_at) <= f.windup_radius:
		f.target = captain
		_basic_hit(f)
	else:
		_emit({"type": "miss", "unit": captain.index, "source": f.index})
		_add_favor(captain.side, GameData.balance.favor_dodge)


# --- Estandarte, órdenes, Favor, cajas y clones ---

## Valor del estandarte `id` para una unidad que está dentro de su círculo; 0 si no lo recibe.
func _banner(f: Fighter, id: StringName) -> float:
	if not f.in_banner:
		return 0.0
	var data := sides[f.side].banner
	return data.value if data.id == id else 0.0


func _update_banners() -> void:
	var radius := GameData.balance.banner_radius
	for side in sides:
		var active := side.banner != null and side.captain.alive()
		for f in side.fighters:
			f.in_banner = active and f.alive() and f.position.distance_to(side.captain.position) <= radius
			if f.in_banner and side.banner.id == &"life" and tick % TICKS_PER_SECOND == 0 and f.hp < f.max_hp:
				_heal(side.captain, f, f.max_hp * side.banner.value)


func _update_side(index: int) -> void:
	var b := GameData.balance
	var side := sides[index]
	var input := _inputs[index]
	if side.captain == null:
		return
	if input.order != CaptainInput.Order.NONE and tick >= side.order_ready and side.captain.alive():
		side.order = input.order
		var seconds: float = [0.0, b.regroup_seconds, b.advance_seconds, b.defend_seconds][input.order]
		side.order_until = _until(seconds)
		side.order_ready = _until(b.order_cooldown)
		_emit({"type": "order", "unit": side.captain.index, "order": input.order})
	if tick >= side.order_until or not side.captain.alive():
		side.order = CaptainInput.Order.NONE
	side.order_target = null
	if side.order == CaptainInput.Order.ADVANCE:
		side.order_target = _nearest_enemy(side.captain)
	if side.captain.alive() and tick - side.last_action_tick > b.favor_idle_seconds * TICKS_PER_SECOND:
		side.favor = maxf(side.favor - b.favor_idle_loss / TICKS_PER_SECOND, 0.0)


## Reagruparse y defender: pelean solo con quien tengan a mano. Devuelve true si la unidad ya
## hizo algo en este paso.
func _follow_order(f: Fighter) -> bool:
	var side := sides[f.side]
	if f.taunter != null or not side.order in [CaptainInput.Order.REGROUP, CaptainInput.Order.DEFEND]:
		return false
	if side.order == CaptainInput.Order.REGROUP and HexGrid.distance(f.cell, side.captain.cell) > 2:
		if tick < f.path_retry_tick:
			return true
		if _step_towards(f, side.captain.cell, true):
			return true
	return f.target == null or not _can_hit(f, f.target)


## Sin enemigos cerca, cada uno va a su lugar alrededor del capitán.
func _follow_captain(f: Fighter) -> void:
	var captain := sides[f.side].captain
	if captain == null or not captain.alive() or tick < f.path_retry_tick:
		return
	var goal := HexGrid.cell_at((captain.position + f.post).limit_length(WALK_RADIUS))
	if HexGrid.distance(f.cell, goal) > 1:
		_step_towards(f, goal, true)


## Un paso por el camino más corto. Al seguir al capitán se apura, para no perderlo.
func _step_towards(f: Fighter, goal: int, hurry := false) -> bool:
	var path := route(f.cell, goal)
	if path.size() < 2 or _occupied[path[1]] != 0:
		# Encerrado: no hace falta volver a buscar en cada paso.
		f.path_retry_tick = tick + 4
		return false
	_move(f, path[1])
	f.move_total = roundi(f.step_ticks * GameData.balance.squad_hurry) if hurry else f.step_ticks
	f.move_ticks = f.move_total - 1
	_place_step(f)
	_emit({"type": "move", "unit": f.index, "cell": path[1], "ticks": f.move_total})
	return true


## Celdas desde `from` hasta `goal`, o hasta lo más cerca que se pueda llegar.
func route(from: int, goal: int) -> PackedInt64Array:
	if not _paths.has_point(goal):
		goal = _paths.get_closest_point(HexGrid.center(goal), true)
	var ends: Array[int] = [from, goal]
	for cell in ends:
		_paths.set_point_disabled(cell, false)
	var path := _paths.get_id_path(from, goal, true)
	for cell in ends:
		_paths.set_point_disabled(cell, _occupied[cell] != 0)
	return path


func _credit_kill(victim: Fighter, credits: Dictionary) -> void:
	var killer: Fighter = null
	for index: int in credits:
		if killer == null or credits[index] > credits[killer.index]:
			killer = fighters[index]
	if killer == null:
		return
	var b := GameData.balance
	killer.kills += 1
	var side := sides[killer.side]
	var loser := sides[victim.side]
	var amount := mini(b.steal_captain if victim.unit.is_captain else b.steal_minion, loser.fluid)
	if amount > 0:
		loser.fluid -= amount
		side.fluid += amount
		side.stolen += amount
		_emit({"type": "steal", "unit": victim.index, "side": killer.side, "amount": amount})
	var streak := tick - side.last_kill_tick <= b.favor_streak_seconds * TICKS_PER_SECOND
	side.last_kill_tick = tick
	_add_favor(killer.side, b.favor_kill + (b.favor_streak if streak else 0.0))


## Al llenarse, el Emperador envía una caja mejorada cerca del capitán.
func _add_favor(index: int, amount: float) -> void:
	var side := sides[index]
	if side.captain == null:
		return
	side.favor += amount
	if side.favor < GameData.balance.favor_full or not side.captain.alive():
		side.favor = minf(side.favor, GameData.balance.favor_full)
		return
	side.favor -= GameData.balance.favor_full
	var spots: Array[int] = []
	for cell in HexGrid.CELL_COUNT:
		var d := HexGrid.distance(cell, side.captain.cell)
		if (d == 2 or d == 3) and _paths.has_point(cell):
			spots.append(cell)
	var crate := _drop_crate(_random_crate(), HexGrid.center(spots[_rng.randi_range(0, spots.size() - 1)]), index)
	_emit({"type": "favor", "side": index, "crate": crate.id})


func _random_crate() -> CrateData:
	return GameData.crate(GameData.CRATE_IDS[_rng.randi_range(0, GameData.CRATE_IDS.size() - 1)])


## Anuncia una caja: cae al terminar el aviso.
func _drop_crate(data: CrateData, at: Vector2, owner := -1) -> Crate:
	var b := GameData.balance
	var crate := Crate.new()
	crate.id = _next_crate
	_next_crate += 1
	crate.data = data
	crate.position = at
	crate.owner = owner
	crate.bonus = b.favor_crate_bonus if owner >= 0 else 1.0
	crate.lands_at = _until(b.crate_warning)
	crate.expires_at = crate.lands_at + roundi(b.crate_lifetime * TICKS_PER_SECOND)
	crates.append(crate)
	_emit({"type": "crate_warn", "crate": crate.id, "data": data, "at": at, "owner": owner, "until": crate.lands_at})
	return crate


func _update_crates() -> void:
	var b := GameData.balance
	var has_captains := sides.any(func(side: Squad) -> bool: return side.captain != null)
	if has_captains and tick >= _next_crate_tick:
		_next_crate_tick = tick + roundi(b.crate_every * TICKS_PER_SECOND)
		# Iguales y repartidas alrededor del centro: ningún equipo sale favorecido.
		var count := maxi(ceili(count_standing() / 2.0), 2)
		var at := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(3.0, GameData.balance.crate_radius)
		var data := _random_crate()
		for i in count:
			_drop_crate(data, HexGrid.center(_paths.get_closest_point(at.rotated(TAU * i / count), true)))
	for crate: Crate in crates.duplicate():
		if tick < crate.lands_at:
			continue
		if tick == crate.lands_at:
			_emit({"type": "crate_land", "crate": crate.id})
		var taker: Fighter = null
		for side in sides.size():
			var captain := sides[side].captain
			if captain == null or not captain.alive() or (crate.owner >= 0 and crate.owner != side):
				continue
			var distance := captain.position.distance_to(crate.position)
			if distance <= b.crate_pickup and (taker == null or distance < taker.position.distance_to(crate.position)):
				taker = captain
		if taker != null:
			_open_crate(crate, taker)
			crates.erase(crate)
		elif tick >= crate.expires_at:
			_emit({"type": "crate_gone", "crate": crate.id})
			crates.erase(crate)


func _open_crate(crate: Crate, taker: Fighter) -> void:
	var data := crate.data
	var value := data.value * crate.bonus
	var targets: Array[Fighter] = []
	for f in sides[taker.side].fighters:
		if f.alive() and (data.for_team or f == taker):
			targets.append(f)
	for f in targets:
		match data.id:
			&"team_heal", &"solo_heal":
				_heal(taker, f, f.max_hp * value)
			&"team_power":
				f.power = value
				f.power_until = _until(data.duration)
			&"team_shield":
				f.shield = f.max_hp * value
				f.shield_until = _until(data.duration)
			&"solo_rage":
				f.haste = value
				f.haste_until = _until(data.duration)
			&"solo_reset":
				for ability in f.abilities:
					ability.remaining = 0.0
	if record:
		var indices: Array[int] = []
		for f in targets:
			indices.append(f.index)
		_emit({"type": "crate_take", "crate": crate.id, "unit": taker.index, "data": data, "value": value,
			"targets": indices, "until": _until(data.duration)})
	if crate.owner < 0:
		_add_favor(taker.side, GameData.balance.favor_crate)


## Costo del próximo clon de una unidad.
func clone_cost(f: Fighter) -> int:
	var b := GameData.balance
	return (b.clone_captain_cost if f.unit.is_captain else b.clone_cost) + b.clone_repeat_cost * f.clones


## El líquido alcanza, sin pasar el tope de la ronda ni gastar el último punto.
func can_clone(f: Fighter) -> bool:
	var side := sides[f.side]
	var cost := clone_cost(f)
	return side.spent + cost <= GameData.balance.clone_cap and side.fluid > cost


func _update_clones() -> void:
	var b := GameData.balance
	for f in fighters:
		if f.alive():
			continue
		if f.respawn_tick == 0 and can_clone(f):
			var cost := clone_cost(f)
			sides[f.side].spent += cost
			sides[f.side].fluid -= cost
			f.clones += 1
			f.respawn_tick = _until(b.clone_captain_seconds if f.unit.is_captain else b.clone_seconds)
			_emit({"type": "clone", "unit": f.index, "cost": cost, "until": f.respawn_tick})
		elif f.respawn_tick > 0 and tick >= f.respawn_tick:
			_respawn(f)


## Los esbirros vuelven junto a su capitán; él, por su puerta.
func _respawn(f: Fighter) -> void:
	var side := sides[f.side]
	var home := side.gate
	if f != side.captain and side.captain != null and side.captain.alive():
		home = side.captain.position + f.post
	f.respawn_tick = 0
	# Su celda ya quedó libre al caer, y puede tener a otro.
	f.cell = -1
	put(f, HexGrid.nearest(home, _occupied))
	f.hp = f.max_hp * GameData.balance.clone_life
	f.target = null
	f.taunter = null
	f.windup_until = 0
	f.path_retry_tick = 0
	f.attack_timer = 0.0
	for until: String in ["stunned_until", "shield_until", "haste_until", "slow_until", "power_until"]:
		f.set(until, 0)
	f.shield = 0.0
	_emit({"type": "revive", "unit": f.index, "cell": f.cell, "hp": f.hp})


## Experiencia que ganó cada unidad de un lado, en el orden de su equipo.
static func experience(result: Result, side: int) -> PackedFloat32Array:
	var b := GameData.balance
	var out := PackedFloat32Array()
	var team := result.fighters.filter(func(f: Fighter) -> bool: return f.side == side)
	var total := 0.0
	for f: Fighter in team:
		total += f.damage_dealt + f.healing_done
	for f: Fighter in team:
		var share := (f.damage_dealt + f.healing_done) / total * team.size() if total > 0.0 else 0.0
		out.append(b.xp_fight + b.xp_share * minf(share, 2.0) + minf(b.xp_kill * f.kills, b.xp_kill_max))
	return out
