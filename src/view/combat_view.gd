class_name CombatView
extends Control
## Reproduce los eventos de CombatSim. La velocidad y la cámara lenta solo cambian el ritmo.
## Con play_live() además hace avanzar el simulador con las órdenes del jugador.

signal finished
signal unit_hurt(unit: UnitState, hp: float, max_hp: float)
signal fury_started
signal knocked_out
signal captain_fell

## Cuadros lentos: el combate en vivo se atrasa antes que saltear órdenes.
const MAX_CATCH_UP := 4
const BAR_SIZE := Vector2(62, 9)
const SLOW_SECONDS := 0.75
const SLOW_FACTOR := 0.22
const PROJECTILES := {&"wasp": "sting", &"bombardier": "drop", &"firefly": "spark", &"cicada": "wave"}
const IMPACT_WORDS := {&"charge": "¡PUM!", &"leap": "¡PLAF!", &"acid": "¡SPLASH!", &"volley": "¡ZAS!"}
const DEATH_WORDS: Array[String] = ["¡CRAC!", "¡PUF!", "¡CRUNCH!"]

var speed := 1.0
var control := CaptainControl.new()
var _sim: CombatSim
var _captain: UnitView
var _previous := Vector2.ZERO
var _board: BoardView
var _result: CombatSim.Result
var _tick := 0.0
var _next_event := 0
var _playing := false
var _fury := false
var _slow_left := 0.0
var _last_source: Dictionary = {}
var _floaters: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _exit_tree() -> void:
	UnitView.playback = 1.0


func play(board: BoardView, result: CombatSim.Result) -> void:
	_sim = null
	_captain = null
	_board = board
	_result = result
	_tick = 0.0
	_next_event = 0
	_fury = false
	_slow_left = 0.0
	_floaters.clear()
	_last_source.clear()
	for i in result.fighters.size():
		var view := board.views[i]
		view.ability_timers.clear()
		for ability in result.fighters[i].abilities:
			var ready := ability.cooldown * GameData.balance.initial_cooldown_fraction
			view.ability_timers.append({"data": ability.data, "cooldown": ability.cooldown, "ready_tick": ready})
		if result.fighters[i].wake_tick > 0:
			view.set_status("sleep", result.fighters[i].wake_tick)
		for status in ["parasites", "scent"]:
			if view.unit.drawbacks.has(StringName(status)):
				view.set_status(status, INF)
	_playing = true


## Combate en vivo: el jugador controla a su capitán.
func play_live(board: BoardView, sim: CombatSim) -> void:
	play(board, sim.result())
	_sim = sim
	_captain = board.views[sim.captain.index]
	_captain.set_controlled()
	_previous = sim.captain_position
	control = CaptainControl.new()


## El jugador tiene a su capitán en pie.
func is_controlled() -> bool:
	return _playing and _captain != null and _captain.alive


func _unhandled_input(event: InputEvent) -> void:
	if is_controlled() and control.handle(event):
		get_viewport().set_input_as_handled()


func seconds() -> float:
	return _tick / CombatSim.TICKS_PER_SECOND


func _process(delta: float) -> void:
	_slow_left = maxf(_slow_left - delta, 0.0)
	var rate := 1.0 if is_controlled() else speed
	UnitView.playback = rate * (SLOW_FACTOR if _slow_left > 0.0 else 1.0) if _playing else 1.0
	if _playing:
		_advance(delta)
	for floater in _floaters:
		floater.age += delta * UnitView.playback
	_floaters = _floaters.filter(func(f: Dictionary) -> bool: return f.age < f.life)
	queue_redraw()


func _advance(delta: float) -> void:
	_tick += delta * UnitView.playback * CombatSim.TICKS_PER_SECOND
	if _sim != null:
		_advance_live()
	while _next_event < _result.events.size() and _result.events[_next_event].tick <= _tick:
		_apply(_result.events[_next_event])
		_next_event += 1
	for view in _board.views:
		view.update_motion(_tick)
	_place_captain()
	if not _fury and seconds() >= GameData.balance.overtime_start and (_is_running() or _tick < _result.ticks):
		_fury = true
		fury_started.emit()
	# Un momento extra para ver la última caída.
	if not _is_running() and _tick >= _result.ticks + CombatSim.TICKS_PER_SECOND * 0.8:
		_playing = false
		UnitView.playback = 1.0
		finished.emit()


func _is_running() -> bool:
	return _sim != null and not _sim.is_over()


func _advance_live() -> void:
	if _is_running():
		_tick = minf(_tick, _sim.tick + MAX_CATCH_UP)
	while _is_running() and _sim.tick < int(_tick):
		_previous = _sim.captain_position
		_sim.advance(control.read())
		if _sim.is_over():
			_sim.finish()


## Suaviza la posición entre dos pasos. Al embestir o saltar manda la animación del salto.
func _place_captain() -> void:
	if _captain == null or not _captain.alive or _captain.is_moving():
		return
	var at := _previous.lerp(_sim.captain_position, clampf(_tick - _sim.tick, 0.0, 1.0))
	_captain.glide(BoardView.to_world(at), BoardView.to_world(_sim.captain_facing), _is_running() and _previous != _sim.captain_position)


func _apply(event: Dictionary) -> void:
	var view := _board.views[event.unit]
	match event.type:
		"move":
			view.start_move(BoardView.cell_position(event.cell), event.tick, event.ticks)
			AudioDirector.play("step", -6.0, 1.0, 0.2)
		"attack":
			_apply_attack(view, _board.views[event.target], event.get("at", Vector2.INF))
		"swing":
			_apply_swing(view, event)
		"windup":
			view.face(_captain.position)
			_board.effects.warning(BoardView.to_world(event.at), event.radius,
				float(event.until - event.tick) / CombatSim.TICKS_PER_SECOND, Color(1.0, 0.25, 0.2))
		"miss":
			_float_text(view, "¡Fallo!", Color(0.6, 0.95, 1.0), 24)
			AudioDirector.play("whoosh", -4.0, 1.3)
		"denied":
			AudioDirector.play("drop", -2.0, 0.6)
			if event.ready:
				_float_text(view, "Sin objetivo", Color(0.85, 0.85, 0.9), 17)
		"ability":
			_apply_ability(view, event)
		"damage":
			_apply_damage(view, event)
		"heal":
			view.hp = event.hp
			_float_text(view, "+%d" % roundi(event.amount), Color(0.55, 1, 0.5), 20)
			unit_hurt.emit(view.unit, view.hp, view.max_hp)
		"bleed":
			view.hp = event.hp
			unit_hurt.emit(view.unit, view.hp, view.max_hp)
		"death":
			_apply_death(view, event)


## Golpe del capitán controlado: arco, o disparo en la dirección elegida.
func _apply_swing(view: UnitView, event: Dictionary) -> void:
	var species := view.unit.species
	var direction := BoardView.to_world(event.aim)
	view.face(view.position + direction)
	view.play_attack()
	var targets: Array = event.targets.map(func(index: int) -> UnitView: return _board.views[index])
	if species.is_ranged():
		var end: Vector3 = targets[0].position if not targets.is_empty() else view.position + direction * event.reach
		_board.effects.projectile(view.position + Vector3(0, 0.9, 0), end + Vector3(0, 0.8, 0), PROJECTILES[species.id], species.accent)
	else:
		_board.effects.slash(view.position, direction, event.reach, GameData.balance.captain_arc_degrees, species.accent.lightened(0.5))
	if targets.is_empty():
		AudioDirector.play("whoosh", -7.0, 1.2)
		return
	AudioDirector.play("hit_%s" % species.id, 0.0, 1.0, 0.1)
	_board.camera.shake(0.22)
	for target: UnitView in targets:
		_last_source[target] = view.position
		_board.effects.burst(target.position + Vector3(0, 0.9, 0), Color(1, 0.95, 0.6), 7, "star", 4.0, 0.24)


## `at` es el punto al que se apuntó cuando el objetivo puede esquivar.
func _apply_attack(view: UnitView, target: UnitView, at: Vector2) -> void:
	var species := view.unit.species
	view.face(target.position)
	view.play_attack()
	_last_source[target] = view.position
	AudioDirector.play("hit_%s" % species.id, -5.0, 1.0, 0.1)
	if species.is_ranged():
		var to := (target.position if at == Vector2.INF else BoardView.to_world(at)) + Vector3(0, 0.8, 0)
		_board.effects.projectile(view.position + Vector3(0, 0.9, 0), to, PROJECTILES[species.id], species.accent,
			_board.effects.burst.bind(to, species.accent, 5, "ball", 2.5, 0.14))
	elif target != _captain:
		_board.effects.burst(target.position.lerp(view.position, 0.3) + Vector3(0, 0.9, 0), Color(1, 0.95, 0.6), 5, "star", 3.0, 0.2)


func _apply_damage(view: UnitView, event: Dictionary) -> void:
	var strength: float = event.amount / view.max_hp
	view.hp = event.hp
	view.shield = event.shield
	if view.shield <= 0.0:
		view.clear_status("shell")
	view.take_hit(strength, _last_source.get(view, view.position))
	if view == _captain:
		_board.camera.shake(0.3)
	_float_text(view, str(roundi(event.amount)), Color(1, 0.95, 0.4) if strength > 0.12 else Color.WHITE,
		roundi(clampf(17.0 + strength * 90.0, 17.0, 34.0)))
	unit_hurt.emit(view.unit, maxf(view.hp, 0.0), view.max_hp)


func _apply_death(view: UnitView, event: Dictionary) -> void:
	view.hp = 0.0
	var is_final: bool = event.tick == _result.ticks and not _result.timed_out
	if is_final and _slow_left <= 0.0:
		if not Settings.reduced_motion:
			_slow_left = SLOW_SECONDS
			UnitView.playback = speed * SLOW_FACTOR
		_board.camera.focus(view.position)
		AudioDirector.play("ko")
		knocked_out.emit()
	else:
		AudioDirector.play("death")
		_word(view, DEATH_WORDS[event.unit % DEATH_WORDS.size()], Color(1, 0.85, 0.3))
	unit_hurt.emit(view.unit, 0.0, view.max_hp)
	view.play_death()
	if view == _captain:
		captain_fell.emit()
	_board.camera.shake(0.55)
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
	_floaters[-1].merge({"owner": view, "shift": 0.0, "lift": 30.0 + stacked * 22.0}, true)
	AudioDirector.play("ability_%s" % data.id, -2.0)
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
			var landing := BoardView.to_world(event.at) if event.has("at") else BoardView.cell_position(event.cell)
			var is_leap: bool = data.id == &"leap"
			effects.dust(view.position, 8)
			effects.trail(view, data.color.lightened(0.3), 0.3)
			view.start_move(landing, event.tick, 7 if is_leap else 4, 2.6 if is_leap else 0.0)
			effects.burst(targets[0].position + Vector3(0, 0.9, 0), Color(1, 0.88, 0.25), 9, "star", 4.5, 0.3)
			effects.ring(landing, 1.5, data.color)
			_board.camera.shake(0.45)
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
				_board.camera.shake(0.4))
		&"volley":
			for target in targets:
				var to := target.position + Vector3(0, 0.8, 0)
				effects.projectile(view.position + Vector3(0, 1.0, 0), to, "sting", data.color,
					effects.burst.bind(to, data.color, 7, "star", 3.5, 0.2))
			_board.camera.shake(0.25)
		&"jelly":
			effects.ring(view.position, data.radius * 1.7, data.color, 0.5)
			for target in targets:
				effects.burst(target.position + Vector3(0, 0.3, 0), Color(1, 0.82, 0.3), 10, "ball", 2.6, 0.18, -2.0)
		&"frenzy":
			view.set_status("frenzy", event.until)
			effects.burst(view.position + Vector3(0, 0.8, 0), data.color, 14, "ball", 3.5, 0.26, -4.0)


func _float_text(view: UnitView, text: String, color: Color, font_size: int, life := 0.8) -> void:
	_floaters.append({"at": view.global_position + Vector3(0, UnitView.HEIGHT, 0), "text": text, "color": color,
		"size": font_size, "age": 0.0, "life": life, "shift": randf_range(-20, 20), "burst": false})


## Onomatopeya dentro de un estallido de cómic.
func _word(view: UnitView, text: String, color: Color) -> void:
	# Dos estallidos juntos no se leen: queda el primero.
	for floater in _floaters:
		if floater.burst and floater.at.distance_to(view.global_position) < 4.0:
			return
	_floaters.append({"at": view.global_position + Vector3(0, 1.3, 0), "text": text, "color": color, "size": 22,
		"age": 0.0, "life": 0.6, "shift": randf_range(-26, 26), "burst": true})


func _draw() -> void:
	if _board == null:
		return
	for view in _board.views:
		if view.alive:
			_draw_status(view)
	for floater in _floaters:
		_draw_floater(floater)
	if _playing:
		_draw_clock()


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
	var fill := Color(0.45, 0.88, 0.32) if view.side == 0 else Color(0.96, 0.32, 0.28)
	var ratio := clampf(view.hp / view.max_hp, 0, 1)
	draw_rect(Rect2(origin, Vector2(BAR_SIZE.x * ratio, BAR_SIZE.y)), fill)
	draw_rect(Rect2(origin, Vector2(BAR_SIZE.x * ratio, 3)), fill.lightened(0.4))
	if view.has_status("shell"):
		var width := BAR_SIZE.x * clampf(view.shield / view.max_hp, 0, 1)
		draw_rect(Rect2(origin + Vector2(0, BAR_SIZE.y - 4), Vector2(width, 4)), Color(0.65, 0.88, 1.0))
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
	var now := seconds() if _is_running() else minf(seconds(), _result.seconds())
	var text := "%d s" % int(now)
	var color := Color.WHITE
	if _fury:
		text += "  ·  daño +%d%%" % roundi((now - GameData.balance.overtime_start) * GameData.balance.overtime_per_second * 100.0)
		color = Color(1.0, 0.55, 0.35)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var at := Vector2((size.x - width) / 2.0, 84)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 9, UITheme.INK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, color)
