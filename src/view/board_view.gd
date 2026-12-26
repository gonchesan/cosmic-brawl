class_name BoardView
extends Node3D
## Escenario 3D: islote de los menús, arena del combate, luz, ambiente y piezas.

## El mouse pasó a otra pieza; null si salió de todas.
signal unit_hovered(unit: UnitState)

## Tonos del suelo, del centro al muro.
const FLOOR: Array[Color] = [Color(0.80, 0.74, 0.58), Color(0.52, 0.66, 0.70), Color(0.60, 0.54, 0.74)]
const STONE := Color(0.50, 0.47, 0.64)
const CRYSTALS: Array[Color] = [Color(0.35, 0.90, 0.95), Color(0.95, 0.45, 0.85), Color(0.62, 0.50, 1.0)]
const SKY := Color(0.08, 0.06, 0.19)
const FURY_SKY := Color(0.32, 0.05, 0.13)
const SUN := Color(1.0, 0.96, 0.86)
const FURY_SUN := Color(1.0, 0.62, 0.46)

var camera := CameraRig.new()
var effects := Effects.new()
var views: Array[UnitView] = []
## Lo que se ve en los menús y lo que se ve en el combate.
var _islet := Node3D.new()
var _arena: Node3D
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
	add_child(_islet)
	_build_scenery()
	AlienBuilder.limb(_marker, Color(0.35, 0.95, 1.0), Vector3(0, 0.55, 0), Vector3.ZERO, 0.3, 0.0)
	_marker.hide()
	add_child(_marker)


static func cell_position(cell: int) -> Vector3:
	return to_world(HexGrid.center(cell))


## Del plano del simulador al mundo 3D.
static func to_world(point: Vector2) -> Vector3:
	return Vector3(point.x, 0.0, point.y)


## Todos los combatientes en su lugar de salida. `colors` tiene uno por lado.
func show_fight(sim: CombatSim, colors: Array) -> void:
	clear()
	_build_arena(sim, colors)
	_islet.hide()
	for fighter in sim.fighters:
		var view := _add_view(fighter.unit, fighter.side, colors[fighter.side])
		view.place(to_world(fighter.position))
		view.turn_to(atan2(fighter.facing.x, fighter.facing.y))


## Una unidad propia a la derecha de los pactos que se le ofrecen.
func show_unit(unit: UnitState, color: Color) -> void:
	clear()
	var view := _add_view(unit, 0, color)
	view.place(Vector3(5.2, 0, 0))
	view.turn_to(-0.45)
	view.scale = Vector3.ONE * 1.15
	view.pop_in(0.0)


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
	_pointed = null
	_highlighted = null
	_marker.hide()
	if _arena != null:
		_arena.queue_free()
		_arena = null
	_islet.show()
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
	if event is InputEventMouseMotion and _arena == null:
		var over := pick(event.position)
		if over != _pointed:
			_pointed = over
			unit_hovered.emit(over.unit if over != null else null)


func _process(delta: float) -> void:
	_marker_time += delta
	if _highlighted != null:
		var above := _highlighted.position + Vector3(0, 2.5 + absf(sin(_marker_time * 4.5)) * 0.25, 0)
		_marker.position = _marker.position.lerp(above, 1.0 - exp(-22.0 * delta))


func _add_view(unit: UnitState, side: int, color: Color) -> UnitView:
	var view := UnitView.new()
	add_child(view)
	view.setup(unit, side, color)
	views.append(view)
	return view


## Suelo de hexágonos, muro, una puerta por equipo con su color y los obstáculos del simulador.
func _build_arena(sim: CombatSim, colors: Array) -> void:
	_arena = Node3D.new()
	add_child(_arena)
	var ground := CylinderMesh.new()
	ground.top_radius = HexGrid.RADIUS + 1.4
	ground.bottom_radius = HexGrid.RADIUS - 1.0
	ground.height = 2.4
	ground.radial_segments = 64
	_add_mesh(ground, STONE.darkened(0.12), Vector3(0, -1.38, 0))
	_build_floor()
	var wall := TorusMesh.new()
	wall.inner_radius = HexGrid.RADIUS - 0.15
	wall.outer_radius = HexGrid.RADIUS + 1.05
	wall.rings = 72
	wall.ring_segments = 8
	_add_mesh(wall, STONE.lightened(0.12), Vector3(0, 0.25, 0)).scale.y = 1.7
	for i in 48:
		var post := Vector2.from_angle(TAU * i / 48.0) * (HexGrid.RADIUS + 0.45)
		if sim.sides.all(func(side: CombatSim.Squad) -> bool: return side.gate.normalized().distance_to(post.normalized()) > 0.13):
			AlienBuilder.limb(_arena, STONE.lightened(0.24), to_world(post), to_world(post) + Vector3(0, 1.5, 0), 0.42, 0.3)
	for i in sim.sides.size():
		_build_gate(sim.sides[i].gate.normalized(), colors[i])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for obstacle in sim.layout.obstacles:
		_build_obstacle(obstacle, rng)


## Tres mallas repetidas, una por tono. El dibujo del piso ayuda a notar cuánto se camina.
func _build_floor() -> void:
	var tile := CylinderMesh.new()
	tile.top_radius = 0.96
	tile.bottom_radius = 0.88
	tile.height = 0.25
	tile.radial_segments = 6
	tile.rings = 1
	var bands: Array = [[], [], []]
	for cell in HexGrid.CELL_COUNT:
		var away := HexGrid.center(cell).length()
		if away < HexGrid.RADIUS:
			bands[0 if away < 4.5 or absf(away - 14.0) < 0.9 else (1 if away < 13.2 else 2)].append(cell)
	for band in bands.size():
		var tiles := MultiMesh.new()
		tiles.transform_format = MultiMesh.TRANSFORM_3D
		tiles.mesh = tile
		tiles.instance_count = bands[band].size()
		for i in tiles.instance_count:
			tiles.set_instance_transform(i, Transform3D(Basis.IDENTITY, cell_position(bands[band][i]) - Vector3(0, 0.125, 0)))
		var node := MultiMeshInstance3D.new()
		node.multimesh = tiles
		node.material_override = AlienBuilder.material(FLOOR[band], 0.0, 1.5, true)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arena.add_child(node)


func _build_gate(way: Vector2, color: Color) -> void:
	var across := way.orthogonal() * 1.7
	var at := way * (HexGrid.RADIUS + 0.3)
	for side: float in [-1.0, 1.0]:
		var foot := to_world(at + across * side)
		AlienBuilder.limb(_arena, STONE.lightened(0.35), foot, foot + Vector3(0, 3.0, 0), 0.5, 0.4)
		AlienBuilder.ball(_arena, color, foot + Vector3(0, 3.2, 0), Vector3.ONE * 0.8, Vector3.ZERO, 0.4)
	AlienBuilder.limb(_arena, color, to_world(at - across) + Vector3(0, 2.4, 0), to_world(at + across) + Vector3(0, 2.4, 0), 0.24, 0.24)
	# Alfombra del color del equipo, para reconocer de quién es la puerta.
	var mat := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.03
	mat.mesh = disc
	mat.scale = Vector3(2.6, 1.0, 2.6)
	mat.position = to_world(way * ArenaLayout.GATE_RADIUS) + Vector3(0, 0.02, 0)
	mat.material_override = AlienBuilder.glass(Color(color, 0.35))
	mat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arena.add_child(mat)


func _build_obstacle(obstacle: ArenaLayout.Obstacle, rng: RandomNumberGenerator) -> void:
	var at := to_world(obstacle.at)
	var r := obstacle.radius
	if obstacle.kind == ArenaLayout.Kind.ROCK:
		AlienBuilder.ball(_arena, STONE.darkened(0.1), at + Vector3(0, r * 0.35, 0), Vector3(r * 2.0, r * 1.7, r * 2.0), Vector3(0, rng.randf() * 360.0, 8))
		for i in 3:
			var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 3.0 + rng.randf()) * r * 0.62
			AlienBuilder.ball(_arena, STONE.lightened(0.06 * i), at + way + Vector3(0, r * 0.2, 0), Vector3.ONE * r * rng.randf_range(0.8, 1.05))
		return
	AlienBuilder.ball(_arena, STONE.darkened(0.15), at, Vector3(r * 2.1, 0.7, r * 2.1))
	var color := CRYSTALS[rng.randi_range(0, CRYSTALS.size() - 1)]
	AlienBuilder.crystal(_arena, color, at, Vector3(0.1, 2.7, 0.0), r * 0.5)
	for i in 4:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 4.0 + 0.4) * r
		AlienBuilder.crystal(_arena, color, at + way * 0.5, way * 0.5 + Vector3(0, rng.randf_range(1.1, 1.8), 0), r * 0.3)


func _add_mesh(mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = AlienBuilder.material(color, 0.0, 3.0, true)
	_arena.add_child(node)
	return node


func _build_environment() -> void:
	_sun.rotation_degrees = Vector3(-56, -28, 0)
	_sun.light_energy = 0.8
	_sun.light_color = SUN
	_sun.shadow_enabled = true
	_sun.shadow_blur = 0.4
	_sun.shadow_bias = 0.08
	_sun.shadow_normal_bias = 3.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 46.0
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


## Islote lunar con cráteres, cristales y plantas raras, flotando entre planetas y estrellas.
func _build_scenery() -> void:
	var ground := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 11.4
	disc.bottom_radius = 9.8
	disc.height = 1.4
	disc.radial_segments = 48
	ground.mesh = disc
	ground.position.y = -0.7
	ground.material_override = AlienBuilder.material(Color(0.50, 0.47, 0.64), 0.0, 3.0, true)
	_islet.add_child(ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 44:
		var angle := rng.randf_range(PI * 0.95, TAU * 1.025)
		var at := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(9.1, 11.0)
		at.y = -0.02
		if i % 4 == 0:
			_add_crater(at, rng.randf_range(0.4, 0.75))
		elif i % 4 == 1:
			var color := CRYSTALS[i % 3]
			for piece in 3:
				var lean := Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.7, 1.9), rng.randf_range(-0.4, 0.4))
				AlienBuilder.crystal(_islet, color, at + Vector3(lean.x, 0, lean.z) * 0.5, lean, rng.randf_range(0.14, 0.26))
		else:
			var tip := at + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.8, 2.2), rng.randf_range(-0.4, 0.4))
			var tone: Color = [Color(0.18, 0.55, 0.60), Color(0.42, 0.30, 0.66), Color(0.22, 0.42, 0.68)][i % 3]
			AlienBuilder.limb(_islet, tone, at, tip, 0.17, 0.02, 0.05)
	_add_planet(Vector3(9.5, 6.0, -20), 3.2, Color(0.95, 0.55, 0.35), true)
	_add_planet(Vector3(-15, 8.5, -26), 2.2, Color(0.40, 0.75, 0.85), false)
	# Más abajo que la arena: son los que se ven con la cámara del combate.
	_add_planet(Vector3(-27, -14, -22), 5.2, Color(0.62, 0.45, 0.85), true)
	_add_planet(Vector3(27, -12, -18), 3.6, Color(0.35, 0.72, 0.66), false)
	_add_stars()
	var stardust := Effects.emitter(Color(0.75, 0.90, 1.0, 0.8), "ball", 0.07, 36)
	stardust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	stardust.emission_box_extents = Vector3(16, 2.5, 14)
	stardust.position = Vector3(0, 2.5, 0)
	stardust.lifetime = 7.0
	stardust.preprocess = 7.0
	stardust.gravity = Vector3(0.05, 0.06, 0)
	stardust.initial_velocity_max = 0.25
	stardust.spread = 180.0
	add_child(stardust)


func _add_crater(at: Vector3, radius: float) -> void:
	AlienBuilder.ball(_islet, Color(0.32, 0.29, 0.45), at + Vector3(0, 0.02, 0), Vector3(radius * 1.8, 0.06, radius * 1.8), Vector3.ZERO, 0.0, 0.0)
	var rim := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius * 0.8
	mesh.outer_radius = radius * 1.15
	mesh.rings = 24
	mesh.ring_segments = 8
	rim.mesh = mesh
	rim.material_override = AlienBuilder.material(Color(0.60, 0.57, 0.74), 0.0, 2.0)
	rim.position = at + Vector3(0, 0.03, 0)
	_islet.add_child(rim)


func _add_planet(at: Vector3, radius: float, color: Color, with_ring: bool) -> void:
	var planet := AlienBuilder.ball(self, color, at, Vector3.ONE * radius * 2.0, Vector3.ZERO, 0.08)
	planet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not with_ring:
		return
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius * 1.35
	mesh.outer_radius = radius * 1.8
	mesh.rings = 48
	mesh.ring_segments = 6
	ring.mesh = mesh
	ring.material_override = AlienBuilder.material(color.lightened(0.45), 0.1, 2.0)
	ring.position = at
	ring.scale.y = 0.12
	ring.rotation_degrees = Vector3(24, 0, -18)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


## Una sola malla repetida en una esfera lejana: rodean la escena desde cualquier cámara.
func _add_stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var stars := MultiMesh.new()
	stars.transform_format = MultiMesh.TRANSFORM_3D
	stars.mesh = AlienBuilder.sphere()
	stars.instance_count = 420
	for i in stars.instance_count:
		var way := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var size := rng.randf_range(0.10, 0.34)
		stars.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), way * 60.0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = stars
	node.material_override = AlienBuilder.glass(Color(0.92, 0.94, 1.0, 0.9))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
