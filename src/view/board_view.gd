class_name BoardView
extends Node3D
## Escenario 3D: tablero, luz, ambiente, piezas y arrastre durante el posicionamiento.

signal unit_pressed(unit: UnitState)
signal formation_changed
## El mouse pasó a otra pieza; null si salió de todas.
signal unit_hovered(unit: UnitState)
## El cursor de teclado o mando pasó a otra celda; `unit` es null si está vacía.
signal cursor_moved(unit: UnitState)
## Se pidió bajar más allá de la última fila, hacia los botones.
signal cursor_left_board

const HEX_SIZE := 1.0
const OWN_COLOR := Color(0.48, 0.77, 0.36)
const RIVAL_COLOR := Color(0.93, 0.72, 0.42)
const SKY := Color(0.16, 0.42, 0.42)
const FURY_SKY := Color(0.42, 0.13, 0.16)
## Repetición al mantener una dirección, en segundos.
const REPEAT_FIRST := 0.30
const REPEAT_NEXT := 0.11
const SUN := Color(1.0, 0.96, 0.86)
const FURY_SUN := Color(1.0, 0.62, 0.46)

var camera := CameraRig.new()
var effects := Effects.new()
var can_drag := false
var views: Array[UnitView] = []
var _team: TeamState
var _tiles: Array[MeshInstance3D] = []
var _dragged: UnitView
var _hovered := -1
var _cursor_active := false
var _cursor := HexGrid.HALF_ROWS * HexGrid.COLS + 2
var _held_step := Vector2i.ZERO
var _repeat_left := 0.0
var _marker := Node3D.new()
var _marker_time := 0.0
var _pointed: UnitView
var _highlighted: UnitView
var _sun := DirectionalLight3D.new()
var _environment := Environment.new()


func _ready() -> void:
	add_child(camera)
	add_child(effects)
	_build_environment()
	_build_tiles()
	_build_scenery()
	InsectBuilder.limb(_marker, Color(0.35, 0.95, 1.0), Vector3(0, 0.55, 0), Vector3.ZERO, 0.3, 0.0)
	_marker.hide()
	add_child(_marker)


static func cell_position(cell: int) -> Vector3:
	return to_world(HexGrid.center(cell))


## Del plano del simulador al mundo 3D.
static func to_world(point: Vector2) -> Vector3:
	return Vector3(point.x, 0.0, point.y) * HEX_SIZE


## Muestra al equipo y, si se conoce, la última formación del rival.
func show_teams(team: TeamState, rival_units: Array[UnitState], rival_color: Color, ghostly: bool) -> void:
	clear()
	_team = team
	for unit in team.units:
		_add_view(unit, 0, team.color)
	for unit in rival_units:
		var view := _add_view(unit, 1, rival_color)
		if ghostly:
			view.set_ghostly()


## Candidatos de frente a la cámara, para elegir capitán o refuerzo.
func show_options(options: Array[UnitState], color: Color) -> void:
	clear()
	for i in options.size():
		var view := _add_view(options[i], 1, color)
		view.place(Vector3((i - 1) * 3.1, 0, 0.6))
		view.scale = Vector3.ONE * 1.35
		view.pop_in(i * 0.09)


## Equipo en fila para el menú y el resultado final.
func show_lineup(units: Array[UnitState], color: Color, center_x := 0.0, spacing := 2.0) -> void:
	clear()
	for i in units.size():
		var view := _add_view(units[i], 1, color)
		var offset := i - (units.size() - 1) / 2.0
		view.place(Vector3(center_x + offset * spacing, 0, -absf(offset) * 0.35))
		view.scale = Vector3.ONE * 1.25
		view.pop_in(0.1 + i * 0.08)


func view_of(unit: UnitState) -> UnitView:
	for view in views:
		if view.unit == unit:
			return view
	return null


func clear() -> void:
	stop_cursor()
	_dragged = null
	_pointed = null
	_highlighted = null
	_marker.hide()
	_hover(-1)
	for view in views:
		view.queue_free()
	views.clear()


## Resalta la pieza de una unidad y atenúa las demás propias. `blocked` queda en gris.
func highlight(unit: UnitState, blocked: Array[UnitState], dim_others: bool) -> void:
	_highlighted = view_of(unit) if unit != null else null
	for view in views:
		if view.side != 0:
			continue
		if view == _highlighted:
			view.set_emphasis(UnitView.Emphasis.HIGHLIGHTED)
		elif blocked.has(view.unit):
			view.set_emphasis(UnitView.Emphasis.BLOCKED)
		else:
			view.set_emphasis(UnitView.Emphasis.DIMMED if dim_others and _highlighted != null else UnitView.Emphasis.NONE)
	if _cursor_active:
		return
	if _highlighted == null:
		_marker.hide()
	elif not _marker.visible:
		_marker.position = _highlighted.position + Vector3(0, 2.9, 0)
		_marker.show()


func set_fury(active: bool) -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(_sun, "light_color", FURY_SUN if active else SUN, 0.8)
	tween.tween_property(_environment, "background_color", FURY_SKY if active else SKY, 0.8)


func screen_position(at: Vector3) -> Vector2:
	return camera.unproject_position(at)


func pick(screen: Vector2) -> UnitView:
	var best: UnitView = null
	var best_distance := 60.0
	for view in views:
		if not view.alive:
			continue
		var distance := screen_position(view.global_position + Vector3(0, 0.8, 0)).distance_to(screen)
		if distance < best_distance:
			best_distance = distance
			best = view
	return best


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var view := pick(event.position)
			if view == null:
				return
			unit_pressed.emit(view.unit)
			if can_drag and view.side == 0:
				_dragged = view
				view.set_lifted(true)
				AudioDirector.play("pick_up")
		elif _dragged != null:
			_drop(_cell_at(event.position))
	elif event.is_action_pressed("ui_accept") and _cursor_active:
		get_viewport().set_input_as_handled()
		_press_cursor()
	elif event is InputEventMouseMotion and not _cursor_active and _dragged == null:
		var over := pick(event.position)
		if over != _pointed:
			_pointed = over
			unit_hovered.emit(over.unit if over != null else null)
	elif event is InputEventMouseMotion and not _cursor_active and _dragged != null:
		_dragged.position = _ground_point(event.position) + Vector3(0, 0.55, 0)
		var cell := _cell_at(event.position)
		_hover(cell if _is_own(cell) else -1)


func _drop(cell: int) -> void:
	if _is_own(cell):
		_team.move_unit(_dragged.unit, HexGrid.cell_to_formation(cell, 0))
	_dragged.set_lifted(false)
	_hover(-1)
	for view in views:
		if view.side == 0:
			view.place(cell_position(HexGrid.formation_to_cell(view.unit.slot, 0)))
	effects.dust(_dragged.position)
	AudioDirector.play("drop")
	_dragged = null
	formation_changed.emit()


## Activa el cursor de celdas. Devuelve false si ya estaba activo.
func start_cursor() -> bool:
	if _cursor_active or not Nav.uses_focus():
		return false
	_cursor_active = true
	# La dirección ya apretada no cuenta hasta soltarla.
	_held_step = _read_step()
	_repeat_left = REPEAT_FIRST
	_set_cursor(_cursor)
	return true


func stop_cursor() -> void:
	if not _cursor_active:
		return
	cancel_carry()
	_cursor_active = false
	_marker.hide()
	_hover(-1)


func is_carrying() -> bool:
	return _dragged != null


## Devuelve la pieza levantada a su lugar.
func cancel_carry() -> bool:
	if _dragged == null:
		return false
	_drop(-1)
	if _cursor_active:
		_hover(_cursor)
	return true


## Suelta la pieza donde está el cursor, por ejemplo al terminar de posicionar.
func finish_carry() -> void:
	if _dragged != null:
		_drop(_cursor if _cursor_active else -1)


## Salta a la pieza propia anterior o siguiente.
func cycle_unit(direction: int) -> void:
	if not _cursor_active or _dragged != null:
		return
	var cells: Array = _team.units.map(func(u: UnitState) -> int: return HexGrid.formation_to_cell(u.slot, 0))
	cells.sort()
	var index := cells.find(_cursor)
	if index < 0:
		index = -1 if direction > 0 else 0
	_set_cursor(cells[posmod(index + direction, cells.size())])
	AudioDirector.play("hover")


func _process(delta: float) -> void:
	_marker_time += delta
	if not _cursor_active:
		if _highlighted != null:
			var above := _highlighted.position + Vector3(0, 2.5 + absf(sin(_marker_time * 4.5)) * 0.25, 0)
			_marker.position = _marker.position.lerp(above, 1.0 - exp(-22.0 * delta))
		return
	var step := _read_step()
	if step != _held_step:
		_held_step = step
		_repeat_left = REPEAT_FIRST
		_step_cursor(step)
	elif step != Vector2i.ZERO:
		_repeat_left -= delta
		if _repeat_left <= 0.0:
			_repeat_left = REPEAT_NEXT
			_step_cursor(step)
	if not _cursor_active:
		return
	var at := cell_position(_cursor)
	var follow := 1.0 - exp(-22.0 * delta)
	if _dragged != null:
		_dragged.position = _dragged.position.lerp(at + Vector3(0, 0.55, 0), follow)
	var occupied := _dragged != null or _view_at(_cursor) != null
	var height := (3.4 if occupied else 0.35) + absf(sin(_marker_time * 4.5)) * 0.18
	_marker.position = _marker.position.lerp(at + Vector3(0, height, 0), follow)


## Una sola dirección por vez: en un hexágono la diagonal es ambigua.
func _read_step() -> Vector2i:
	var input := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if maxf(absf(input.x), absf(input.y)) < 0.5:
		return Vector2i.ZERO
	return Vector2i(int(signf(input.x)), 0) if absf(input.x) > absf(input.y) else Vector2i(0, int(signf(input.y)))


func _step_cursor(step: Vector2i) -> void:
	if step == Vector2i.ZERO:
		return
	@warning_ignore("integer_division")
	var goal := Vector2i(_cursor % HexGrid.COLS, _cursor / HexGrid.COLS) + step
	if goal.y >= HexGrid.ROWS:
		if can_drag and _dragged == null:
			cursor_left_board.emit()
		return
	# Con una pieza en la mano no se entra al lado rival.
	var first_row := HexGrid.HALF_ROWS if _dragged != null else 0
	if goal.x < 0 or goal.x >= HexGrid.COLS or goal.y < first_row:
		return
	_set_cursor(goal.y * HexGrid.COLS + goal.x)
	AudioDirector.play("hover")


func _set_cursor(cell: int) -> void:
	_cursor = cell
	_hover(cell)
	if not _marker.visible:
		_marker.position = cell_position(cell) + Vector3(0, 3.4, 0)
		_marker.show()
	if _dragged == null:
		var view := _view_at(cell)
		cursor_moved.emit(view.unit if view != null else null)


func _press_cursor() -> void:
	if _dragged != null:
		_drop(_cursor)
		_set_cursor(_cursor)
		return
	var view := _view_at(_cursor)
	if view != null and view.side == 0 and can_drag:
		_dragged = view
		view.set_lifted(true)
		AudioDirector.play("pick_up")


func _view_at(cell: int) -> UnitView:
	for view in views:
		if HexGrid.formation_to_cell(view.unit.slot, view.side) == cell:
			return view
	return null


func _is_own(cell: int) -> bool:
	return cell >= HexGrid.HALF_ROWS * HexGrid.COLS


func _ground_point(screen: Vector2) -> Vector3:
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(
		camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	return hit if hit != null else Vector3.ZERO


func _cell_at(screen: Vector2) -> int:
	var point := _ground_point(screen)
	for cell in HexGrid.CELL_COUNT:
		if cell_position(cell).distance_to(point) < HEX_SIZE * 0.9:
			return cell
	return -1


func _hover(cell: int) -> void:
	if _hovered >= 0:
		_tiles[_hovered].set_instance_shader_parameter("tint", Color(1, 1, 1, 0))
		_tiles[_hovered].position.y = -0.125
	_hovered = cell
	if cell >= 0:
		_tiles[cell].set_instance_shader_parameter("tint", Color(1.0, 0.95, 0.4, 0.75))
		_tiles[cell].position.y = -0.04


func _add_view(unit: UnitState, side: int, color: Color) -> UnitView:
	var view := UnitView.new()
	add_child(view)
	view.setup(unit, side, color)
	view.place(cell_position(HexGrid.formation_to_cell(unit.slot, side)))
	views.append(view)
	return view


func _build_tiles() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = HEX_SIZE * 0.96
	mesh.bottom_radius = HEX_SIZE * 0.88
	mesh.height = 0.25
	mesh.radial_segments = 6
	mesh.rings = 1
	for cell in HexGrid.CELL_COUNT:
		var tile := MeshInstance3D.new()
		tile.mesh = mesh
		tile.position = cell_position(cell) - Vector3(0, 0.125, 0)
		var base := OWN_COLOR if _is_own(cell) else RIVAL_COLOR
		tile.material_override = InsectBuilder.material(base.darkened(0.07 * (cell % 2)), 0.0, 1.5, true)
		_tiles.append(tile)
		add_child(tile)


func _build_environment() -> void:
	_sun.rotation_degrees = Vector3(-56, -28, 0)
	_sun.light_energy = 0.8
	_sun.light_color = SUN
	_sun.shadow_enabled = true
	_sun.shadow_blur = 0.4
	_sun.shadow_bias = 0.08
	_sun.shadow_normal_bias = 3.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 32.0
	add_child(_sun)
	var world := WorldEnvironment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = SKY
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color(0.68, 0.70, 0.98)
	_environment.ambient_light_energy = 0.74
	_environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_environment.adjustment_enabled = true
	_environment.adjustment_saturation = 1.12
	world.environment = _environment
	add_child(world)


## Claro de tierra, pasto con vaivén, hongos y polen, a escala de insecto.
func _build_scenery() -> void:
	var ground := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 9.0
	disc.bottom_radius = 9.5
	disc.height = 0.4
	disc.radial_segments = 48
	ground.mesh = disc
	ground.position.y = -0.4
	ground.material_override = InsectBuilder.material(Color(0.55, 0.38, 0.27), 0.0, 3.0, true)
	add_child(ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 70:
		var angle := rng.randf_range(PI * 0.95, TAU * 1.025)
		var at := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(7.6, 10.5)
		at.y = -0.3
		if i % 9 == 0:
			var height := rng.randf_range(0.8, 1.8)
			InsectBuilder.limb(self, Color(0.98, 0.92, 0.78), at, at + Vector3(0, height, 0), 0.22, 0.16)
			InsectBuilder.ball(self, Color(0.95, 0.30, 0.26), at + Vector3(0, height, 0), Vector3(1.3, 0.8, 1.3))
			for spot in 4:
				var turn := TAU * spot / 4.0 + i
				InsectBuilder.ball(self, Color(1, 0.96, 0.88), at + Vector3(cos(turn) * 0.42, height + 0.27, sin(turn) * 0.42),
					Vector3(0.24, 0.12, 0.24), Vector3.ZERO, 0.0, 0.0)
		else:
			var tip := at + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(1.5, 3.6), rng.randf_range(-0.5, 0.5))
			var green: Color = [Color(0.25, 0.62, 0.32), Color(0.36, 0.72, 0.30), Color(0.18, 0.52, 0.36)][i % 3]
			InsectBuilder.limb(self, green, at, tip, 0.18, 0.0, 0.05)
	var pollen := Effects.emitter(Color(1.0, 0.95, 0.6, 0.8), "ball", 0.07, 36)
	pollen.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pollen.emission_box_extents = Vector3(9, 2.5, 7)
	pollen.position = Vector3(0, 2.5, 0)
	pollen.lifetime = 7.0
	pollen.preprocess = 7.0
	pollen.gravity = Vector3(0.05, 0.06, 0)
	pollen.initial_velocity_max = 0.25
	pollen.spread = 180.0
	add_child(pollen)
