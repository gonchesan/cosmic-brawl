class_name UnitView
extends Node3D
## Representación animada de una unidad. No decide nada: refleja estado y eventos.

enum Emphasis { NONE, HIGHLIGHTED, DIMMED, BLOCKED }

const HEIGHT := 2.3
const CAPTAIN_SCALE := 1.18

## Ritmo de reproducción común: x1, x2 o cámara lenta.
static var playback := 1.0

var unit: UnitState
var side: int
var hp: float
var max_hp: float
var shield := 0.0
var alive := true
## Una entrada por habilidad: {data, ready_tick, cooldown}.
var ability_timers: Array[Dictionary] = []
var _model: Node3D
var _sway: Node3D
var _body: Node3D
var _ring: MeshInstance3D
var _parts: Dictionary = {}
var _meshes: Array[MeshInstance3D] = []
var _base_scale := 1.0
var _from: Vector3
var _to: Vector3
var _move_start := 0.0
var _move_end := 0.0
var _arc := 0.0
var _facing := 0.0
var _busy: Tween
var _time := 0.0
var _next_blink := 1.0
var _flash := 0.0
var _squash := 0.0
var _squash_speed := 0.0
var _recoil := Vector3.ZERO
var _lifted := false
var _emphasis := Emphasis.NONE
## Capitán en manos del jugador: su posición llega ya calculada en cada cuadro.
var _gliding := false
var _last_position: Vector3
## Nombre del estado -> {until, node}. `until` en pasos del simulador.
var _statuses: Dictionary = {}


func setup(state: UnitState, board_side: int, team_color: Color) -> void:
	unit = state
	side = board_side
	max_hp = state.max_hp()
	hp = max_hp
	_base_scale = CAPTAIN_SCALE if state.is_captain else 1.0
	_model = InsectBuilder.build(state.species, team_color, state.is_captain)
	_sway = _model.get_node("Sway")
	_body = _sway.get_node("Body")
	_ring = _model.get_node("Ring")
	add_child(_model)
	for child in _body.get_children():
		if not child is MeshInstance3D:
			_parts[String(child.name)] = child
	for mesh: MeshInstance3D in _sway.find_children("*", "MeshInstance3D", true, false):
		if mesh.material_override is ShaderMaterial:
			_meshes.append(mesh)
	_facing = PI if side == 0 else 0.0
	_model.rotation.y = _facing
	_time = randf() * 10.0
	_next_blink = _time + randf_range(0.5, 3.0)


## Dibuja la pieza rayada: es información vieja del rival, no su posición actual.
func set_ghostly() -> void:
	_set_shader("ghost", 1.0)
	_ring.set_instance_shader_parameter("ghost", 1.0)


func place(at: Vector3) -> void:
	position = at
	_from = at
	_to = at
	_last_position = at
	_move_end = 0.0


func turn_to(angle: float) -> void:
	_facing = angle
	_model.rotation.y = angle


func start_move(to: Vector3, start_tick: float, ticks: float, arc := 0.0) -> void:
	_from = position
	_to = to
	_arc = arc
	_move_start = start_tick
	_move_end = start_tick + ticks
	face(to)


func face(point: Vector3) -> void:
	var direction := point - position
	if Vector2(direction.x, direction.z).length() > 0.05:
		_facing = atan2(direction.x, direction.z)


func is_moving() -> bool:
	return _move_end > _move_start


## Posición libre del capitán controlado.
func glide(at: Vector3, direction: Vector3, walking: bool) -> void:
	position = at
	_gliding = walking
	_facing = atan2(direction.x, direction.z)


## Flecha delante del capitán que controla el jugador.
func set_controlled() -> void:
	var arrow := InsectBuilder.limb(_model, Color(1.0, 0.85, 0.2), Vector3(0, 0.08, 0.95), Vector3(0, 0.08, 1.6), 0.36, 0.0)
	arrow.name = "Arrow"
	arrow.scale = Vector3(1, 1, 0.25)
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.scale = Vector3(1.18, 0.5, 1.18)


func set_emphasis(value: Emphasis) -> void:
	if _emphasis == value:
		return
	_emphasis = value
	if value != Emphasis.HIGHLIGHTED:
		_ring.scale = Vector3(1, 0.4, 1)
	else:
		_squash = 0.2
	_refresh_tint()


func update_motion(tick: float) -> void:
	for status: String in _statuses.keys():
		if tick >= _statuses[status].until:
			clear_status(status)
	if not alive or _move_end <= _move_start:
		return
	var t := clampf((tick - _move_start) / (_move_end - _move_start), 0.0, 1.0)
	position = _from.lerp(_to, t) + Vector3(0, sin(t * PI) * _arc, 0)
	if t >= 1.0:
		_move_end = 0.0
		if _arc > 0.0:
			_squash = 0.35
		_arc = 0.0


func _process(delta: float) -> void:
	var step := delta * playback
	_time += step * (1.8 if _statuses.has("frenzy") else 1.0)
	_model.rotation.y = lerp_angle(_model.rotation.y, _facing, 1.0 - exp(-14.0 * step))
	_animate_springs(minf(step, 0.04))
	if alive:
		_animate_idle()
	if _emphasis == Emphasis.HIGHLIGHTED:
		var pulse := 1.25 + 0.12 * sin(_time * 7.0)
		_ring.scale = Vector3(pulse, 0.6, pulse)
	if _flash > 0.0:
		_flash = maxf(_flash - step * 7.0, 0.0)
		_set_shader("flash", Color(1, 1, 1, _flash))
	for status: String in _statuses:
		_animate_status(status)


func _animate_springs(step: float) -> void:
	_squash_speed += (-_squash * 320.0 - _squash_speed * 16.0) * step
	_squash += _squash_speed * step
	_recoil = _recoil.lerp(Vector3.ZERO, 1.0 - exp(-12.0 * step))


func _animate_idle() -> void:
	var walking := is_moving() or _gliding
	var stunned := _statuses.has("stun")
	var breath := sin(_time * 2.6) * 0.025
	_sway.scale = Vector3(1.0 + _squash * 0.5 - breath * 0.5, 1.0 - _squash + breath, 1.0 + _squash * 0.5 - breath * 0.5) * _base_scale
	_sway.position = _model.global_basis.inverse() * _recoil
	_sway.rotation = Vector3.ZERO
	var stride := sin(_time * 15.0) if walking else 0.0
	if walking:
		_sway.position.y += absf(stride) * 0.14
		_sway.rotation = Vector3(0.12, 0, stride * 0.1)
	if stunned:
		_sway.rotation.z = sin(_time * 5.0) * 0.18
	if _lifted:
		var drag := position - _last_position
		_sway.rotation.z = clampf(-drag.x * 3.0, -0.5, 0.5) + sin(_time * 9.0) * 0.06
		_sway.rotation.x = clampf(-drag.z * 3.0, -0.5, 0.5)
		_last_position = _last_position.lerp(position, 0.25)
		stride = sin(_time * 18.0)
	_turn("LegL", Vector3(stride * 0.8, 0, 0))
	_turn("LegR", Vector3(-stride * 0.8, 0, 0))
	_turn("AntennaL", Vector3(sin(_time * 2.1) * 0.12, 0, sin(_time * 1.7) * 0.12))
	_turn("AntennaR", Vector3(sin(_time * 2.3 + 1.0) * 0.12, 0, sin(_time * 1.9 + 2.0) * 0.12))
	var flap := sin(_time * (34.0 if walking or _lifted else 7.0)) * (0.35 if walking or _lifted else 0.12)
	_turn("WingL", Vector3(0, flap, 0))
	_turn("WingR", Vector3(0, -flap, 0))
	_turn("Cape", Vector3((0.35 if walking else 0.08) + sin(_time * 3.0) * 0.07, 0, 0))
	if _time > _next_blink + 0.12:
		_next_blink = _time + randf_range(1.2, 4.0)
	var open := 0.45 if stunned else (0.1 if _time > _next_blink else 1.0)
	_parts["Eyes"].scale.y = open


func _turn(part: String, angle: Vector3) -> void:
	if _parts.has(part):
		_parts[part].rotation = angle


## Anticipación, golpe y recuperación. Cada especie mueve su propia arma.
func play_attack() -> void:
	var tween := _restart()
	match unit.species.id:
		&"rhino":
			_lunge(tween, 0.5, -0.45, 0.5)
			tween.parallel().tween_property(_body, "rotation:x", -0.35, 0.09)
		&"stag":
			_lunge(tween, 0.42, -0.2, 0.35)
			_part_tween("PincerL", "rotation:z", 0.45, -0.35)
			_part_tween("PincerR", "rotation:z", -0.45, 0.35)
		&"mantis":
			_lunge(tween, 0.4, -0.15, 0.3)
			_part_tween("ArmL", "rotation:x", -1.3, 0.9)
			_part_tween("ArmR", "rotation:x", -0.9, 1.3)
		&"ant":
			_lunge(tween, 0.32, -0.15, 0.2)
			_part_tween("Weapon", "rotation:x", 0.5, 1.45)
		&"wasp":
			_lunge(tween, 0.12, 0.35, -0.5)
			_part_tween("Tail", "rotation:x", 0.5, -1.6)
		&"bombardier":
			_lunge(tween, -0.28, 0.1, -0.25)
			_part_tween("Weapon", "scale", Vector3.ONE * 0.8, Vector3.ONE * 1.35)
		&"firefly":
			_lunge(tween, 0.05, 0.2, -0.3)
			_part_tween("Tail", "scale", Vector3.ONE * 0.8, Vector3.ONE * 1.5)
		_:
			_lunge(tween, 0.1, -0.25, 0.25)
			_part_tween("WingL", "scale", Vector3.ONE * 0.8, Vector3.ONE * 1.35)
			_part_tween("WingR", "scale", Vector3.ONE * 0.8, Vector3.ONE * 1.35)


func play_ability() -> void:
	var tween := _restart()
	tween.tween_property(_body, "scale", Vector3(1.25, 0.75, 1.25), 0.07)
	tween.tween_property(_body, "scale", Vector3(0.85, 1.3, 0.85), 0.09)
	tween.tween_property(_body, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## `strength` es la fracción de vida perdida en el golpe.
func take_hit(strength: float, source: Vector3) -> void:
	if not Settings.reduced_motion:
		_flash = 1.0
	_squash = clampf(0.08 + strength * 1.2, 0.0, 0.32)
	var away := position - source
	away.y = 0.0
	if away.length() > 0.05:
		_recoil = away.normalized() * clampf(0.08 + strength, 0.08, 0.35)


func play_death() -> void:
	alive = false
	for status: String in _statuses.keys():
		clear_status(status)
	var tween := _restart().set_parallel()
	_ring.hide()
	if _model.has_node("Arrow"):
		_model.get_node("Arrow").hide()
	tween.tween_property(_body, "rotation:x", -PI / 2.0, 0.28).set_trans(Tween.TRANS_BACK)
	tween.tween_property(_body, "rotation:z", TAU * 0.6, 0.4)
	tween.tween_property(_body, "position:y", 0.9, 0.18).set_ease(Tween.EASE_OUT)
	tween.tween_property(_body, "position:y", 0.2, 0.2).set_delay(0.18)
	tween.tween_method(func(value: float) -> void: _set_shader("dissolve", value), 0.0, 1.01, 0.4).set_delay(0.3)
	tween.chain().tween_callback(hide)


## Salto de alegría al recibir una mejora o ganar.
func celebrate() -> void:
	var tween := _restart()
	tween.tween_property(_body, "scale", Vector3(1.2, 0.75, 1.2), 0.1)
	tween.tween_property(_body, "position:y", 0.9, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_body, "scale", Vector3(0.9, 1.15, 0.9), 0.2)
	tween.parallel().tween_property(_body, "rotation:y", TAU, 0.42)
	tween.tween_property(_body, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_body.rotation.y = 0.0
		_squash = 0.3)
	tween.parallel().tween_property(_body, "scale", Vector3.ONE, 0.1)


## Se encoge y tiembla al pagar una desventaja.
func suffer() -> void:
	var tween := _restart()
	_set_shader("tint", Color(0.55, 0.25, 0.65, 0.55))
	for i in 5:
		tween.tween_property(_body, "position:x", 0.09 * (1 if i % 2 == 0 else -1), 0.05)
	tween.parallel().tween_property(_body, "scale", Vector3(1.12, 0.78, 1.12), 0.15)
	tween.tween_property(_body, "position:x", 0.0, 0.05)
	tween.tween_property(_body, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_callback(_refresh_tint)


func slump() -> void:
	var tween := _restart()
	tween.tween_property(_body, "rotation:x", 0.42, 0.6)
	tween.parallel().tween_property(_body, "scale", Vector3(1.08, 0.86, 1.08), 0.6)


func set_lifted(lifted: bool) -> void:
	_lifted = lifted
	_last_position = position
	if not lifted:
		_squash = 0.34


func pop_in(delay: float) -> void:
	var goal := scale
	scale = Vector3.ONE * 0.01
	var tween := create_tween()
	tween.tween_property(self, "scale", goal, 0.35).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Estados: stun, taunt, frenzy, shell, sleep, parasites, scent.
func set_status(status: String, until: float) -> void:
	if not alive:
		return
	if _statuses.has(status):
		_statuses[status].until = maxf(until, _statuses[status].until)
		return
	var node := Node3D.new()
	add_child(node)
	_statuses[status] = {"until": until, "node": node}
	match status:
		"stun":
			for i in 3:
				var star := MeshInstance3D.new()
				star.mesh = Effects.star_mesh()
				star.material_override = Effects.particle_material(Color(1.0, 0.85, 0.15), true)
				star.scale = Vector3.ONE * 0.2
				star.position = Vector3(cos(TAU * i / 3.0), 0, sin(TAU * i / 3.0)) * 0.5
				node.add_child(star)
			node.position.y = 1.9 * _base_scale
		"taunt":
			_add_sign(node, "!", Color(1.0, 0.25, 0.2))
		"sleep":
			_add_sign(node, "Zzz", Color(0.65, 0.8, 1.0))
		"shell":
			var dome := MeshInstance3D.new()
			var mesh := SphereMesh.new()
			mesh.radius = 0.95
			mesh.height = 2.2
			mesh.radial_segments = 6
			mesh.rings = 3
			dome.mesh = mesh
			dome.material_override = InsectBuilder.glass(Color(0.5, 0.8, 1.0, 0.38))
			dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dome.position.y = 0.95
			node.add_child(dome)
		"frenzy":
			_add_aura(node, Color(0.85, 0.25, 0.95), "ball", 0.3, 16, 2.6)
		"parasites":
			_add_aura(node, Color(0.35, 0.6, 0.12), "ball", 0.13, 9, 0.7)
		"scent":
			_add_aura(node, Color(0.75, 0.45, 0.85, 0.6), "ball", 0.26, 6, 1.1)
	_refresh_tint()


func clear_status(status: String) -> void:
	if _statuses.has(status):
		_statuses[status].node.queue_free()
		_statuses.erase(status)
		_refresh_tint()


func has_status(status: String) -> bool:
	return _statuses.has(status)


func _animate_status(status: String) -> void:
	var node: Node3D = _statuses[status].node
	match status:
		"stun", "shell":
			node.rotation.y = _time * (4.0 if status == "stun" else 0.8)
		"taunt", "sleep":
			node.position.y = sin(_time * 6.0) * 0.08


func _add_sign(node: Node3D, text: String, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = 0.0075
	label.outline_size = 34
	label.modulate = color
	label.outline_modulate = InsectBuilder.INK
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = Vector3(0.6, 1.75 * _base_scale, 0.2)
	node.add_child(label)


func _add_aura(node: Node3D, color: Color, shape: String, size: float, amount: int, rise: float) -> void:
	var aura := Effects.emitter(color, shape, size, amount)
	aura.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	aura.emission_sphere_radius = 0.5
	aura.gravity = Vector3(0, rise, 0)
	aura.lifetime = 0.8
	aura.position.y = 0.6
	node.add_child(aura)


func _refresh_tint() -> void:
	var color := Color(1, 1, 1, 0)
	if _statuses.has("frenzy"):
		color = Color(0.9, 0.15, 0.75, 0.32)
	elif _statuses.has("taunt"):
		color = Color(1.0, 0.15, 0.1, 0.3)
	elif _statuses.has("sleep"):
		color = Color(0.4, 0.5, 0.75, 0.4)
	elif _emphasis == Emphasis.HIGHLIGHTED:
		color = Color(1.0, 0.97, 0.7, 0.25)
	elif _emphasis == Emphasis.DIMMED:
		color = Color(0.16, 0.2, 0.3, 0.38)
	elif _emphasis == Emphasis.BLOCKED:
		color = Color(0.45, 0.43, 0.48, 0.85)
	_set_shader("tint", color)


func _set_shader(parameter: String, value: Variant) -> void:
	for mesh in _meshes:
		mesh.set_instance_shader_parameter(parameter, value)


func _lunge(tween: Tween, reach: float, lean_back: float, lean_forward: float) -> void:
	tween.tween_property(_body, "position:z", -0.14 * signf(reach), 0.06)
	tween.parallel().tween_property(_body, "rotation:x", lean_back, 0.06)
	tween.tween_property(_body, "position:z", reach, 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_body, "rotation:x", lean_forward, 0.07)
	tween.tween_property(_body, "position:z", 0.0, 0.17)
	tween.parallel().tween_property(_body, "rotation:x", 0.0, 0.17)


func _part_tween(part: String, property: String, windup: Variant, strike: Variant) -> void:
	var node: Node3D = _parts[part]
	var rest: Variant = Vector3.ONE if property == "scale" else 0.0
	var tween := node.create_tween().set_speed_scale(playback)
	tween.tween_property(node, property, windup, 0.06)
	tween.tween_property(node, property, strike, 0.07)
	tween.tween_property(node, property, rest, 0.18)


func _restart() -> Tween:
	if _busy != null and _busy.is_valid():
		_busy.kill()
	_body.position = Vector3.ZERO
	_body.rotation = Vector3.ZERO
	_body.scale = Vector3.ONE
	_busy = create_tween().set_speed_scale(playback)
	return _busy
