class_name CombatView
extends Control
## Hace avanzar CombatSim con las órdenes del jugador y muestra sus eventos. La velocidad y la
## cámara lenta solo cambian el ritmo.

signal finished
signal unit_hurt(unit: UnitState, hp: float, max_hp: float)
signal fury_started
signal knocked_out
signal captain_fell(cloning: bool)
## Un equipo se quedó sin nadie.
signal team_out(side: int)
signal favor_granted
## Índice de unidad -> cantidad, a medida que se ve.
signal damage_credited(credits: Dictionary)
signal healing_credited(credits: Dictionary)

## Cuadros lentos: el combate se atrasa antes que saltear órdenes.
const MAX_CATCH_UP := 4
const BAR_SIZE := Vector2(62, 9)
const SLOW_SECONDS := 0.75
const SLOW_FACTOR := 0.22
const PROJECTILES := {&"watcher": "laser", &"gunner": "plasma", &"medusa": "spark", &"psychic": "wave"}
const IMPACT_WORDS := {&"charge": "¡PUM!", &"leap": "¡PLAF!", &"acid": "¡SPLASH!", &"volley": "¡ZAS!"}
## Lo que pasa más lejos que esto de lo que se mira no suena ni se dibuja.
const EARSHOT := 22.0
const LOSS := Color(1.0, 0.45, 0.42)
## Tiempo por cuadro para resolver el final cuando se saltea.
const SKIP_BUDGET_MS := 24
const DEATH_WORDS: Array[String] = ["¡CRAC!", "¡PUF!", "¡CRUNCH!"]

var speed := 1.0
var control := CaptainControl.new()
## Sin jugador: lo maneja la IA. Para mediciones.
var autopilot := false
var _board: BoardView
var _sim: CombatSim
var _result: CombatSim.Result
var _tick := 0.0
var _next_event := 0
var _playing := false
var _fury := false
var _slow_left := 0.0
var _last_source: Dictionary = {}
var _floaters: Array[Dictionary] = []
## Lugar de cada capitán en el paso anterior, para suavizar su movimiento.
var _previous: Array[Vector2] = []
## Vista de un capitán -> paso hasta el que mira a quien golpeó.
var _look_until: Dictionary = {}
var _circles: Array[MeshInstance3D] = []
var _teams: Array[TeamState] = []
## Lado al que mira la cámara.
var _watched := 0
var _skipping := false
var _crates: Dictionary[int, CrateView] = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _exit_tree() -> void:
	UnitView.playback = 1.0


## `teams` son los equipos en el orden de los lados del combate.
func play(board: BoardView, sim: CombatSim, teams: Array[TeamState]) -> void:
	_teams = teams
	_watched = 0
	_skipping = false
	_board = board
	_sim = sim
	_result = sim.result()
	_tick = 0.0
	_next_event = 0
	_fury = false
	_slow_left = 0.0
	_floaters.clear()
	_last_source.clear()
	_look_until.clear()
	_crates.clear()
	control = CaptainControl.new()
	for i in _result.fighters.size():
		var view := board.views[i]
		view.ability_timers.clear()
		for ability in _result.fighters[i].abilities:
			var ready := ability.cooldown * GameData.balance.initial_cooldown_fraction
			view.ability_timers.append({"data": ability.data, "cooldown": ability.cooldown, "ready_tick": ready})
		if _result.fighters[i].wake_tick > 0:
			view.set_status("sleep", _result.fighters[i].wake_tick)
		_add_lasting_statuses(view)
	_previous.clear()
	_circles.clear()
	for side in sim.sides:
		_previous.append(side.captain.position)
		_circles.append(_build_circle(side.banner))
	board.effects.reach = EARSHOT
	board.camera.fight_intro(_captain_view(0).position)
	_captain_view(0).set_controlled()
	_playing = true


## Quita del tablero lo que solo existe durante el combate.
func clear() -> void:
	for circle in _circles:
		circle.queue_free()
	_circles.clear()
	for crate: CrateView in _crates.values():
		crate.queue_free()
	_crates.clear()
	_floaters.clear()
	_board.effects.reach = INF


## Resuelve lo que falta sin mostrarlo. Solo tiene sentido con el equipo propio fuera.
func skip() -> void:
	_skipping = true
	_sim.record = false


## El jugador tiene a su capitán en pie.
func is_controlled() -> bool:
	return _playing and _captain_view(0).alive


## El equipo del jugador quedó fuera de la ronda: solo queda mirar.
func is_out() -> bool:
	return _playing and _sim.sides[0].out_tick > 0 and not _sim.is_over()


## El capitán cayó y no vuelve, aunque queden esbirros.
func is_captain_out() -> bool:
	return _playing and not _captain_view(0).alive and _sim.sides[0].captain.respawn_tick == 0 and not _sim.sides[0].captain.alive()


func _captain_view(side: int) -> UnitView:
	return _board.views[_sim.sides[side].captain.index]


func _add_lasting_statuses(view: UnitView) -> void:
	for status: String in ["parasites", "scent"]:
		if view.unit.drawbacks.has(StringName(status)):
			view.set_status(status, INF)


## Alcance del estandarte, en el suelo.
func _build_circle(banner: BannerData) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.965
	mesh.outer_radius = 1.0
	mesh.rings = 64
	mesh.ring_segments = 6
	node.mesh = mesh
	node.scale = Vector3(1, 0.4, 1) * GameData.balance.banner_radius
	node.material_override = AlienBuilder.glass(Color(banner.color, 0.8), 0.5)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_board.add_child(node)
	return node


func _unhandled_input(event: InputEvent) -> void:
	if _playing and not is_captain_out() and control.handle(event):
		get_viewport().set_input_as_handled()


func seconds() -> float:
	return _tick / CombatSim.TICKS_PER_SECOND


func _process(delta: float) -> void:
	_slow_left = maxf(_slow_left - delta, 0.0)
	var rate := speed if autopilot or is_captain_out() else 1.0
	UnitView.playback = rate * (SLOW_FACTOR if _slow_left > 0.0 else 1.0) if _playing else 1.0
	if _playing:
		_advance(delta)
	for floater in _floaters:
		floater.age += delta * UnitView.playback
	_floaters = _floaters.filter(func(f: Dictionary) -> bool: return f.age < f.life)
	queue_redraw()


func _advance(delta: float) -> void:
	if _skipping:
		_resolve_rest()
		return
	_tick += delta * UnitView.playback * CombatSim.TICKS_PER_SECOND
	_advance_simulation()
	while _next_event < _result.events.size() and _result.events[_next_event].tick <= _tick:
		_apply(_result.events[_next_event])
		_next_event += 1
	for view in _board.views:
		view.update_motion(_tick)
		view.set_near(not _board.effects.is_far(view.position))
	for crate: CrateView in _crates.values():
		crate.update(_tick)
	for side in _sim.sides.size():
		_place_captain(side)
	_follow()
	if not _fury and seconds() >= GameData.balance.overtime_start and not _sim.is_over():
		_fury = true
		fury_started.emit()
	# Un momento extra para ver la última caída.
	if _sim.is_over() and _tick >= _result.ticks + CombatSim.TICKS_PER_SECOND * 0.8:
		_playing = false
		UnitView.playback = 1.0
		finished.emit()


func _resolve_rest() -> void:
	var deadline := Time.get_ticks_msec() + SKIP_BUDGET_MS
	while not _sim.is_over():
		_sim.advance(_sim.pilot(0))
		if Time.get_ticks_msec() >= deadline:
			return
	if _result.ranking.is_empty():
		_sim.finish()
	_playing = false
	finished.emit()


## La cámara sigue al capitán propio. Mientras espera su clon se queda en el lugar; si no vuelve,
## mira a los suyos, y con el equipo fuera, al rival con más líquido.
func _follow() -> void:
	if _watched == 0 and _sim.sides[0].out_tick > 0 and not _sim.is_over():
		_watched = _leader()
	elif _watched > 0 and _sim.sides[_watched].out_tick > 0 and not _sim.is_over():
		_watched = _leader()
	var view := _captain_view(_watched)
	if not view.alive and _sim.sides[_watched].captain.respawn_tick == 0:
		for fighter in _sim.sides[_watched].fighters:
			if _board.views[fighter.index].alive:
				view = _board.views[fighter.index]
				break
	_board.camera.follow(view.position)
	_board.effects.center = _board.camera.center()


func _leader() -> int:
	var best := -1
	for i in _sim.sides.size():
		if _sim.sides[i].out_tick == 0 and (best < 0 or _sim.sides[i].fluid > _sim.sides[best].fluid):
			best = i
	return maxi(best, 0)


func _advance_simulation() -> void:
	if not _sim.is_over():
		_tick = minf(_tick, _sim.tick + MAX_CATCH_UP)
	while not _sim.is_over() and _sim.tick < int(_tick):
		for side in _sim.sides.size():
			_previous[side] = _sim.sides[side].captain.position
		_sim.advance(CaptainPilot.play(_sim, 0) if autopilot else control.read())
		if _sim.is_over():
			_sim.finish()


## Suaviza la posición entre dos pasos. Al embestir o saltar manda la animación del salto.
func _place_captain(side: int) -> void:
	var view := _captain_view(side)
	var captain := _sim.sides[side].captain
	_circles[side].visible = view.alive
	if view.alive and not view.is_moving() and captain.alive():
		var walking := _previous[side] != captain.position and not _sim.is_over()
		var at := _previous[side].lerp(captain.position, clampf(_tick - _sim.tick, 0.0, 1.0))
		var looking: bool = _tick < _look_until.get(view, 0.0)
		view.glide(BoardView.to_world(at), Vector3.ZERO if looking or not walking else BoardView.to_world(captain.facing), walking)
	_circles[side].position = view.position * Vector3(1, 0, 1) + Vector3(0, 0.06, 0)


func _apply(event: Dictionary) -> void:
	if event.type.begins_with("crate"):
		_apply_crate(event)
		return
	if event.type == "favor":
		if event.side == 0:
			AudioDirector.play("favor")
			favor_granted.emit()
		return
	if event.type == "out":
		team_out.emit(event.side)
		return
	var view := _board.views[event.unit]
	match event.type:
		"move":
			view.start_move(BoardView.cell_position(event.cell), event.tick, event.ticks)
			_sound("step", view.position, -6.0, 1.0, 0.2)
		"attack":
			_apply_attack(view, _board.views[event.target], event.get("at", Vector2.INF))
		"swing":
			_apply_swing(view, event)
		"windup":
			view.face(_board.views[event.target].position)
			# Solo interesan los avisos contra el capitán del jugador.
			if _board.views[event.target].side == 0:
				_board.effects.warning(BoardView.to_world(event.at), event.radius,
					float(event.until - event.tick) / CombatSim.TICKS_PER_SECOND, Color(1.0, 0.25, 0.2))
		"miss":
			_float_text(view, "¡Esquiva!", Color(0.6, 0.95, 1.0), 20)
			if view.side == 0:
				AudioDirector.play("whoosh", -4.0, 1.3)
		"order":
			_apply_order(view, event.order)
		"ability":
			_apply_ability(view, event)
		"damage":
			_apply_damage(view, event)
		"heal":
			view.hp = event.hp
			# Las curas chicas de rasgos y estandartes no tapan los números importantes.
			if event.amount > view.max_hp * 0.012:
				_float_text(view, "+%d" % roundi(event.amount), Color(0.55, 1, 0.5), 20 if event.amount > view.max_hp * 0.05 else 13)
			healing_credited.emit(event.credits)
			unit_hurt.emit(view.unit, view.hp, view.max_hp)
		"status":
			view.set_status(event.status, event.until)
		"bleed":
			view.hp = event.hp
			unit_hurt.emit(view.unit, view.hp, view.max_hp)
		"death":
			_apply_death(view, event)
		"clone":
			if view.side == 0:
				_float_text(view, "Clon −%d" % event.cost, FightHud.FLUID, 18, 1.3)
		"steal":
			if event.side == 0:
				_float_text(view, "+%d líquido" % event.amount, FightHud.FLUID.lightened(0.25), 24, 1.3)
			elif view.side == 0:
				_float_text(view, "−%d líquido" % event.amount, LOSS, 20, 1.3)
		"revive":
			_apply_revive(view, event)


func _apply_revive(view: UnitView, event: Dictionary) -> void:
	view.revive(BoardView.cell_position(event.cell), event.hp)
	_add_lasting_statuses(view)
	unit_hurt.emit(view.unit, view.hp, view.max_hp)
	_sound("clone", view.position, 0.0 if view.side == 0 else -7.0)
	_board.effects.ring(view.position, 1.5, FightHud.FLUID, 0.5)
	_board.effects.burst(view.position + Vector3(0, 0.3, 0), FightHud.FLUID, 16, "ball", 4.0, 0.24, -1.0)


func _apply_order(view: UnitView, order: CaptainInput.Order) -> void:
	var color: Color = [Color.WHITE, Color(0.40, 0.70, 1.0), Color(1.0, 0.50, 0.25), Color(0.68, 0.58, 1.0)][order]
	_board.effects.ring(view.position, 6.0, color, 0.6)
	if view.side == 0:
		AudioDirector.play("order", 0.0, [1.0, 1.0, 1.2, 0.85][order])
		_float_text(view, ["", "¡A mí!", "¡Avancen!", "¡Atrás!"][order], color.lightened(0.3), 26, 1.2)


func _apply_crate(event: Dictionary) -> void:
	if event.type == "crate_warn":
		var made := CrateView.new()
		_board.add_child(made)
		made.setup(event)
		_crates[event.crate] = made
		_sound("crate_warn", made.position, -3.0)
		return
	var crate := _crates[event.crate]
	match event.type:
		"crate_land":
			crate.landed = true
			_board.effects.dust(crate.position, 12)
			if not _board.effects.is_far(crate.position):
				_board.camera.shake(0.18)
			_sound("crate_land", crate.position)
			return
		"crate_take":
			var view := _board.views[event.unit]
			var data: CrateData = event.data
			_sound("crate_take", view.position, 0.0 if view.side == 0 else -8.0)
			_board.effects.burst(crate.position + Vector3(0, 0.6, 0), data.color, 16, "star", 5.0, 0.28)
			_float_text(view, data.display_name, data.color.lightened(0.35), 20, 1.3)
			for index: int in event.targets:
				var target := _board.views[index]
				match data.id:
					&"team_shield":
						target.shield = target.max_hp * event.value
						target.set_status("shell", event.until)
					&"team_power":
						target.set_status("power", event.until)
					&"solo_rage":
						target.set_status("frenzy", event.until)
					&"solo_reset":
						for timer in target.ability_timers:
							timer.ready_tick = event.tick
		_:
			_board.effects.dust(crate.position, 6)
	_crates.erase(event.crate)
	crate.queue_free()


## Golpe en arco de un capitán cuerpo a cuerpo.
func _apply_swing(view: UnitView, event: Dictionary) -> void:
	var species := view.unit.species
	var direction := BoardView.to_world(event.aim)
	view.face(view.position + direction)
	_look_until[view] = event.tick + 6
	view.play_attack()
	_board.effects.slash(view.position, direction, event.reach, GameData.balance.captain_arc_degrees, species.accent.lightened(0.5))
	_sound("hit_%s" % species.id, view.position, -2.0, 1.0, 0.1)
	for index: int in event.targets:
		var target := _board.views[index]
		_last_source[target] = view.position
		_board.effects.burst(target.position + Vector3(0, 0.9, 0), Color(1, 0.95, 0.6), 6, "star", 3.5, 0.22)


## `at` es el punto al que se apuntó cuando el objetivo puede esquivar.
func _apply_attack(view: UnitView, target: UnitView, at: Vector2) -> void:
	var species := view.unit.species
	view.face(target.position)
	_look_until[view] = _tick + 6
	view.play_attack()
	_last_source[target] = view.position
	_sound("hit_%s" % species.id, view.position, -5.0, 1.0, 0.1)
	if species.is_ranged():
		var to := (target.position if at == Vector2.INF else BoardView.to_world(at)) + Vector3(0, 0.8, 0)
		_board.effects.projectile(view.position + Vector3(0, 0.9, 0), to, PROJECTILES[species.id], species.accent,
			_board.effects.burst.bind(to, species.accent, 5, "ball", 2.5, 0.14))
	else:
		_board.effects.burst(target.position.lerp(view.position, 0.3) + Vector3(0, 0.9, 0), Color(1, 0.95, 0.6), 5, "star", 3.0, 0.2)


func _apply_damage(view: UnitView, event: Dictionary) -> void:
	var strength: float = event.amount / view.max_hp
	view.hp = event.hp
	view.shield = event.shield
	if view.shield <= 0.0:
		view.clear_status("shell")
	view.take_hit(strength, _last_source.get(view, view.position))
	if view == _captain_view(0) and strength > 0.03:
		_board.camera.shake(0.22)
	damage_credited.emit(event.credits)
	_float_text(view, str(roundi(event.amount)), Color(1, 0.95, 0.4) if strength > 0.12 else Color.WHITE,
		roundi(clampf(17.0 + strength * 90.0, 17.0, 34.0)))
	unit_hurt.emit(view.unit, maxf(view.hp, 0.0), view.max_hp)


func _apply_death(view: UnitView, event: Dictionary) -> void:
	view.hp = 0.0
	var is_final: bool = _sim.is_over() and event.tick == _result.ticks and not _result.timed_out
	if is_final and _slow_left <= 0.0:
		if not Settings.reduced_motion:
			_slow_left = SLOW_SECONDS
			UnitView.playback = speed * SLOW_FACTOR
		_board.camera.focus(view.position)
		AudioDirector.play("ko")
		knocked_out.emit()
	else:
		_sound("death", view.position)
		_word(view, DEATH_WORDS[event.unit % DEATH_WORDS.size()], Color(1, 0.85, 0.3))
	unit_hurt.emit(view.unit, 0.0, view.max_hp)
	view.play_death()
	if view.side == 0 and _sim.fighters[event.unit].respawn_tick == 0 and not is_final:
		_float_text(view, "Sin clon", LOSS, 18, 1.3)
		if not _board.effects.is_far(view.position):
			_floaters[-1].lift = 26.0
	if view.side == 0 and view.unit.is_captain and not is_final:
		captain_fell.emit(_sim.sides[0].captain.respawn_tick > 0)
	_shake(view, 0.55)
	_board.effects.burst(view.position + Vector3(0, 0.8, 0), view.unit.species.color, 16, "ball", 5.0, 0.24)
	_board.effects.burst(view.position + Vector3(0, 0.9, 0), Color(1, 0.9, 0.4), 7, "star", 5.5, 0.3)
	_board.effects.dust(view.position, 10)


func _apply_ability(view: UnitView, event: Dictionary) -> void:
	var data := GameData.ability(event.id)
	for timer in view.ability_timers:
		if timer.data == data:
			timer.ready_tick = event.tick + event.cooldown
	view.play_ability()
	# El nombre va por encima de la vida y del daño; si ya hay otro, se apila.
	var stacked := _floaters.filter(func(f: Dictionary) -> bool: return f.get("owner") == view).size()
	_float_text(view, data.display_name, data.color.lightened(0.25), 19, 1.1)
	if not _board.effects.is_far(view.position):
		_floaters[-1].merge({"owner": view, "shift": 0.0, "lift": 30.0 + stacked * 22.0}, true)
	_sound("ability_%s" % data.id, view.position, -2.0)
	var effects := _board.effects
	var targets: Array[UnitView] = []
	for index: int in event.targets:
		var target := _board.views[index]
		targets.append(target)
		if target != view:
			_last_source[target] = view.position
	if IMPACT_WORDS.has(data.id):
		_word(targets[0], IMPACT_WORDS[data.id], data.color)
	match data.id:
		&"charge", &"leap":
			var landing := BoardView.to_world(event.at)
			var is_leap: bool = data.id == &"leap"
			effects.dust(view.position, 8)
			effects.trail(view, data.color.lightened(0.3), 0.3)
			view.start_move(landing, event.tick, 7 if is_leap else 4, 2.6 if is_leap else 0.0)
			effects.burst(targets[0].position + Vector3(0, 0.9, 0), Color(1, 0.88, 0.25), 9, "star", 4.5, 0.3)
			effects.ring(landing, 1.5, data.color)
			_shake(view, 0.45)
			if data.id == &"charge":
				targets[0].set_status("stun", event.until)
		&"shell":
			view.shield = view.max_hp * data.power
			view.set_status("shell", event.until)
			effects.ring(view.position, 1.2, data.color)
		&"taunt":
			effects.ring(view.position, data.radius * 1.8, data.color, 0.45)
			effects.ring(view.position, data.radius * 1.1, data.color, 0.3)
			for target in targets:
				target.set_status("taunt", event.until)
		&"acid":
			var at := targets[0].position
			# El evento no guarda el centro: es el enemigo golpeado con más vecinos golpeados.
			var best := -1
			for candidate in targets:
				var near := targets.filter(func(t: UnitView) -> bool: return t.position.distance_to(candidate.position) < 1.9).size()
				if near > best:
					best = near
					at = candidate.position
			effects.projectile(view.position + Vector3(0, 1.0, 0), at + Vector3(0, 0.2, 0), "acid", data.color, func() -> void:
				effects.puddle(at, data.radius * 1.7, data.color)
				effects.burst(at + Vector3(0, 0.3, 0), data.color, 14, "ball", 5.0, 0.22)
				_shake(view, 0.4))
		&"volley":
			for target in targets:
				var to := target.position + Vector3(0, 0.8, 0)
				effects.projectile(view.position + Vector3(0, 1.0, 0), to, "laser", data.color,
					effects.burst.bind(to, data.color, 7, "star", 3.5, 0.2))
			_shake(view, 0.25)
		&"jelly":
			effects.ring(view.position, data.radius * 1.7, data.color, 0.5)
			for target in targets:
				effects.burst(target.position + Vector3(0, 0.3, 0), Color(1, 0.82, 0.3), 10, "ball", 2.6, 0.18, -2.0)
		&"frenzy":
			view.set_status("frenzy", event.until)
			effects.burst(view.position + Vector3(0, 0.8, 0), data.color, 14, "ball", 3.5, 0.26, -4.0)


## Cuanto más lejos, más bajo; fuera de pantalla no suena.
func _sound(sound: String, at: Vector3, volume_db := 0.0, pitch := 1.0, variation := 0.06) -> void:
	var away := at.distance_to(_board.effects.center) / EARSHOT
	if away < 1.0:
		AudioDirector.play(sound, volume_db - 9.0 * away * away, pitch, variation)


## Las peleas ajenas sacuden menos la cámara.
func _shake(view: UnitView, amount: float) -> void:
	if not _board.effects.is_far(view.position):
		_board.camera.shake(amount * (1.0 if view.side == 0 else 0.45))


func _float_text(view: UnitView, text: String, color: Color, font_size: int, life := 0.8) -> void:
	if _board.effects.is_far(view.position):
		return
	_floaters.append({"at": view.global_position + Vector3(0, UnitView.HEIGHT, 0), "text": text, "color": color,
		"size": font_size, "age": 0.0, "life": life, "shift": randf_range(-20, 20), "burst": false})


## Onomatopeya dentro de un estallido de cómic.
func _word(view: UnitView, text: String, color: Color) -> void:
	if _board.effects.is_far(view.position):
		return
	# Dos estallidos juntos no se leen: queda el primero.
	for floater in _floaters:
		if floater.burst and floater.at.distance_to(view.global_position) < 4.0:
			return
	_floaters.append({"at": view.global_position + Vector3(0, 1.3, 0), "text": text, "color": color, "size": 22,
		"age": 0.0, "life": 0.6, "shift": randf_range(-26, 26), "burst": true})


func _draw() -> void:
	if _board == null or not _playing and _circles.is_empty():
		return
	if _skipping:
		_draw_centered(size / 2.0, "Resolviendo la ronda…", 30, Color.WHITE)
		return
	for view in _board.views:
		if view.alive and not _board.effects.is_far(view.position):
			_draw_status(view)
	for crate: CrateView in _crates.values():
		if not _board.effects.is_far(crate.position):
			_draw_crate(crate)
	for fighter in _sim.fighters:
		if fighter.respawn_tick > _tick and not _board.views[fighter.index].alive and not _board.effects.is_far(_board.views[fighter.index].position):
			_draw_clone_wait(fighter)
	for floater in _floaters:
		_draw_floater(floater)
	if _playing:
		_draw_arrows()
		_draw_clock()


## Qué trae la caja y, mientras cae, cuántos segundos faltan.
func _draw_crate(crate: CrateView) -> void:
	var center := _board.screen_position(crate.position + Vector3(0, 1.75 if crate.landed else 0.2, 0))
	draw_circle(center, 15, UITheme.INK, true, -1.0, true)
	draw_circle(center, 12.5, crate.data.color.darkened(0.15), true, -1.0, true)
	IconView.draw_icon(self, crate.data.id, Rect2(center - Vector2(8, 8), Vector2(16, 16)), Color.WHITE)
	if not crate.landed:
		_draw_centered(center + Vector2(0, -20), str(ceili(maxf(crate.lands_at - _tick, 1.0) / CombatSim.TICKS_PER_SECOND)), 24, Color.WHITE)


## Cuenta regresiva del clon en el lugar donde cayó la unidad.
func _draw_clone_wait(fighter: CombatSim.Fighter) -> void:
	var center := _board.screen_position(_board.views[fighter.index].position + Vector3(0, 0.5, 0))
	var seconds_left := ceili((fighter.respawn_tick - _tick) / CombatSim.TICKS_PER_SECOND)
	draw_circle(center, 14, UITheme.INK, true, -1.0, true)
	draw_circle(center, 11.5, FightHud.FLUID.darkened(0.25) if fighter.side == 0 else _teams[fighter.side].color.darkened(0.3), true, -1.0, true)
	_draw_centered(center + Vector2(0, 6), str(seconds_left), 16, Color.WHITE)


## Flechas en el borde hacia los capitanes que no se ven, con el color de su equipo.
func _draw_arrows() -> void:
	var middle := size / 2.0
	var limit := middle - Vector2(250, 110)
	for i in _sim.sides.size():
		var view := _captain_view(i)
		if i == _watched or not view.alive:
			continue
		var at := _board.screen_position(view.position + Vector3(0, 0.8, 0))
		if Rect2(Vector2(20, 20), size - Vector2(40, 40)).has_point(at):
			continue
		# La dirección sale del suelo: un punto detrás de la cámara se proyecta al revés.
		var offset := view.position - _board.camera.center()
		var way := Vector2(offset.x, offset.z).normalized()
		var edge := middle + way * minf(limit.x / maxf(absf(way.x), 0.001), limit.y / maxf(absf(way.y), 0.001))
		var side := way.orthogonal()
		var nearness := clampf(1.0 - (offset.length() - 12.0) / 26.0, 0.0, 1.0)
		var reach := lerpf(11.0, 19.0, nearness)
		draw_colored_polygon([edge + way * (reach + 5.0), edge + side * (reach + 1.0) - way * (reach * 0.7 + 3.0), edge - side * (reach + 1.0) - way * (reach * 0.7 + 3.0)], UITheme.INK)
		draw_colored_polygon([edge + way * (reach - 1.0), edge + side * (reach - 4.0) - way * reach * 0.6, edge - side * (reach - 4.0) - way * reach * 0.6], _teams[i].color)


func _draw_centered(at: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := UITheme.heading_font()
	draw_string_outline(font, at - Vector2(50, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 100, font_size, 8, UITheme.INK)
	draw_string(font, at - Vector2(50, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 100, font_size, color)


func _draw_floater(f: Dictionary) -> void:
	var font := UITheme.heading_font()
	var progress: float = f.age / f.life
	var pop := 1.0 + 0.7 * exp(-f.age * 16.0) if not f.burst else minf(f.age * 9.0, 1.0) * (1.0 + 0.35 * exp(-f.age * 10.0))
	var alpha := 1.0 - smoothstep(0.7, 1.0, progress)
	var rise: float = 0.0 if f.burst else 14.0 + f.age * 44.0
	var at := _board.screen_position(f.at) + Vector2(f.shift, -rise - f.get("lift", 0.0))
	var width := font.get_string_size(f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, f.size).x
	draw_set_transform(at, -0.12 if f.burst else 0.0, Vector2.ONE * maxf(pop, 0.01))
	if f.burst:
		_draw_burst(width * 0.72, Color(UITheme.INK, alpha), 5.0)
		_draw_burst(width * 0.72, Color(f.color, alpha), 0.0)
	var origin := Vector2(-width / 2.0, f.size * 0.35)
	draw_string_outline(font, origin, f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, f.size, 9, Color(UITheme.INK, alpha))
	draw_string(font, origin, f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, f.size, Color.WHITE if f.burst else Color(f.color, alpha))
	draw_set_transform(Vector2.ZERO)


func _draw_burst(radius: float, color: Color, extra: float) -> void:
	var points := PackedVector2Array()
	for i in 20:
		var reach := (radius if i % 2 == 0 else radius * 0.68) + extra
		points.append(Vector2(cos(TAU * i / 20.0) * reach, sin(TAU * i / 20.0) * reach * 0.62))
	draw_colored_polygon(points, color)


func _draw_status(view: UnitView) -> void:
	var top := _board.screen_position(view.global_position + Vector3(0, UnitView.HEIGHT, 0))
	var origin := top - Vector2(BAR_SIZE.x / 2, 4)
	draw_rect(Rect2(origin - Vector2(3, 3), BAR_SIZE + Vector2(6, 6)), UITheme.INK)
	draw_rect(Rect2(origin, BAR_SIZE), Color(0.3, 0.27, 0.33))
	var fill := Color(0.45, 0.88, 0.32) if view.side == 0 else _teams[view.side].color
	var ratio := clampf(view.hp / view.max_hp, 0, 1)
	draw_rect(Rect2(origin, Vector2(BAR_SIZE.x * ratio, BAR_SIZE.y)), fill)
	draw_rect(Rect2(origin, Vector2(BAR_SIZE.x * ratio, 3)), fill.lightened(0.4))
	if view.has_status("shell"):
		var width := BAR_SIZE.x * clampf(view.shield / view.max_hp, 0, 1)
		draw_rect(Rect2(origin + Vector2(0, BAR_SIZE.y - 4), Vector2(width, 4)), Color(0.65, 0.88, 1.0))
	# Con tantos en la arena, las habilidades solo se siguen en los propios y en los capitanes.
	if view.side != 0 and not view.unit.is_captain:
		return
	if view.side != 0:
		_draw_centered(top + Vector2(0, -38 if not view.ability_timers.is_empty() else -10), _teams[view.side].display_name, 13, _teams[view.side].color.lightened(0.45))
	var count := view.ability_timers.size()
	for i in count:
		var timer := view.ability_timers[i]
		var center := top + Vector2((i - (count - 1) / 2.0) * 27, -20)
		var progress := clampf(1.0 - (timer.ready_tick - _tick) / timer.cooldown, 0.0, 1.0)
		var data: AbilityData = timer.data
		draw_circle(center, 13, UITheme.INK, true, -1.0, true)
		draw_arc(center, 10.5, -PI / 2, -PI / 2 + TAU * progress, 24, data.color, 3.5, true)
		var tone := Color.WHITE if progress >= 1.0 else Color(0.75, 0.75, 0.8)
		IconView.draw_icon(self, data.id, Rect2(center - Vector2(6, 6), Vector2(12, 12)), tone)


## Reloj del combate. En la Furia muestra cuánto subió el daño.
func _draw_clock() -> void:
	var font := UITheme.heading_font()
	var now := minf(seconds(), float(_sim.tick) / CombatSim.TICKS_PER_SECOND)
	var text := "%d s" % int(now)
	var color := Color.WHITE
	if _fury:
		text += "  ·  daño +%d%%" % roundi((now - GameData.balance.overtime_start) * GameData.balance.overtime_per_second * 100.0)
		color = Color(1.0, 0.55, 0.35)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var at := Vector2((size.x - width) / 2.0, 84)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 9, UITheme.INK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, color)
