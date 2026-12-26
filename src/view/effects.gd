class_name Effects
extends Node3D
## Partículas, ondas y proyectiles. Todo se libera solo y tiene un límite simultáneo.

const MAX_ACTIVE := 36

static var _star: ArrayMesh
static var _particle_materials: Dictionary = {}
static var _sectors: Dictionary = {}

## Lo que pasa a más de `reach` de `center` queda fuera de pantalla y no se dibuja.
var center := Vector3.ZERO
var reach := INF
var _active := 0


## Estrella plana de cinco puntas que siempre mira a la cámara.
static func star_mesh() -> ArrayMesh:
	if _star == null:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 10:
			for index: int in [-1, i + 1, i]:
				var radius := 0.0 if index < 0 else (1.0 if index % 2 == 0 else 0.45)
				var angle := PI / 2.0 + TAU * index / 10.0
				tool.add_vertex(Vector3(cos(angle), sin(angle), 0) * radius)
		_star = tool.commit()
	return _star


static func particle_material(color: Color, billboard: bool) -> StandardMaterial3D:
	var key := [color, billboard]
	if not _particle_materials.has(key):
		var mat := AlienBuilder.glass(color)
		mat.vertex_color_use_as_albedo = true
		if billboard:
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			mat.billboard_keep_scale = true
		_particle_materials[key] = mat
	return _particle_materials[key]


## Emisor base. `shape`: "ball" o "star".
static func emitter(color: Color, shape: String, size: float, amount: int) -> CPUParticles3D:
	var node := CPUParticles3D.new()
	node.amount = maxi(amount / 2, 1) if Settings.reduced_motion else amount
	node.mesh = star_mesh() if shape == "star" else AlienBuilder.sphere()
	node.material_override = particle_material(color, shape == "star")
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale_amount_min = size * 0.6
	node.scale_amount_max = size * 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(0.6, 0.8))
	curve.add_point(Vector2(1, 0))
	node.scale_amount_curve = curve
	return node


func is_far(at: Vector3) -> bool:
	return at.distance_to(center) > reach


func burst(at: Vector3, color: Color, amount := 12, shape := "ball", power := 4.0, size := 0.2, gravity := 9.0) -> void:
	if _active >= MAX_ACTIVE or is_far(at):
		return
	var node := emitter(color, shape, size, amount)
	node.one_shot = true
	node.explosiveness = 0.95
	node.lifetime = 0.55
	node.direction = Vector3.UP
	node.spread = 80.0
	node.initial_velocity_min = power * 0.5
	node.initial_velocity_max = power
	node.gravity = Vector3(0, -gravity, 0)
	node.angle_max = 180.0
	node.speed_scale = UnitView.playback
	_track(node, at, 0.7 / UnitView.playback)
	node.emitting = true


func dust(at: Vector3, amount := 8) -> void:
	burst(at + Vector3(0, 0.1, 0), Color(0.80, 0.78, 0.92, 0.85), amount, "ball", 2.2, 0.32, 1.5)


## Onda plana que crece hasta `radius`.
func ring(at: Vector3, radius: float, color: Color, seconds := 0.35) -> void:
	if is_far(at):
		return
	var node := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.82
	mesh.outer_radius = 1.0
	mesh.rings = 32
	mesh.ring_segments = 6
	node.mesh = mesh
	node.material_override = AlienBuilder.glass(Color(color, 0.9))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = Vector3(0.2, 0.3, 0.2)
	_track(node, at + Vector3(0, 0.12, 0), seconds / UnitView.playback + 0.05)
	var tween := node.create_tween().set_parallel().set_speed_scale(UnitView.playback)
	tween.tween_property(node, "scale", Vector3(radius, 0.3, radius), seconds).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "transparency", 1.0, seconds * 0.5).set_delay(seconds * 0.5)


## Charco de ácido con burbujas.
func puddle(at: Vector3, radius: float, color: Color) -> void:
	if is_far(at):
		return
	var node := MeshInstance3D.new()
	node.mesh = AlienBuilder.sphere()
	node.material_override = AlienBuilder.glass(Color(color, 0.7))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = Vector3(0.3, 0.12, 0.3)
	_track(node, at + Vector3(0, 0.05, 0), 1.3 / UnitView.playback)
	var bubbles := emitter(color.lightened(0.3), "ball", 0.22, 10)
	bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bubbles.emission_sphere_radius = radius * 0.6
	bubbles.gravity = Vector3(0, 1.5, 0)
	bubbles.lifetime = 0.6
	bubbles.top_level = true
	node.add_child(bubbles)
	bubbles.global_position = at
	var tween := node.create_tween().set_speed_scale(UnitView.playback)
	tween.tween_property(node, "scale", Vector3(radius * 2, 0.12, radius * 2), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.6)
	tween.tween_property(node, "transparency", 1.0, 0.4)


## Proyectil según quién dispara: laser, plasma, spark, wave o acid.
func projectile(from: Vector3, to: Vector3, kind: String, color: Color, on_hit := Callable()) -> void:
	if is_far(from) and is_far(to):
		return
	var node := MeshInstance3D.new()
	var seconds := 0.17
	var arc := 0.0
	match kind:
		"laser":
			node.mesh = AlienBuilder.sphere()
			node.scale = Vector3(0.14, 0.14, 0.6)
		"plasma":
			node.mesh = AlienBuilder.sphere()
			node.scale = Vector3.ONE * 0.38
			arc = 0.7
		"spark":
			node.mesh = star_mesh()
			node.scale = Vector3.ONE * 0.4
		"wave":
			var mesh := TorusMesh.new()
			mesh.inner_radius = 0.3
			mesh.outer_radius = 0.42
			mesh.rings = 20
			mesh.ring_segments = 6
			node.mesh = mesh
		"acid":
			node.mesh = AlienBuilder.sphere()
			node.scale = Vector3.ONE * 0.62
			arc = 2.4
			seconds = 0.3
	node.material_override = particle_material(color, true) if kind == "spark" else AlienBuilder.material(color, 0.6)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_track(node, from, seconds / UnitView.playback + 0.05)
	if kind in ["laser", "wave"] and from.distance_to(to) > 0.01:
		var size := node.scale
		node.look_at_from_position(from, to)
		if kind == "wave":
			node.rotate_object_local(Vector3.RIGHT, PI / 2.0)
		node.scale = size
	var tween := node.create_tween().set_speed_scale(UnitView.playback)
	tween.tween_method(func(t: float) -> void:
		node.global_position = from.lerp(to, t) + Vector3(0, sin(t * PI) * arc, 0), 0.0, 1.0, seconds)
	if on_hit.is_valid():
		tween.tween_callback(on_hit)


## Rastro que deja una unidad al embestir o saltar.
func trail(node: Node3D, color: Color, seconds: float) -> void:
	var puffs := emitter(color, "ball", 0.34, 14)
	puffs.lifetime = 0.35
	puffs.gravity = Vector3.ZERO
	puffs.local_coords = false
	puffs.speed_scale = UnitView.playback
	node.add_child(puffs)
	puffs.position = Vector3(0, 0.7, 0)
	var tween := puffs.create_tween()
	tween.tween_interval(seconds / UnitView.playback)
	tween.tween_property(puffs, "emitting", false, 0.0)
	tween.tween_interval(0.5)
	tween.tween_callback(puffs.queue_free)


func confetti() -> void:
	for color: Color in [Color(1, 0.8, 0.2), Color(0.95, 0.35, 0.4), Color(0.35, 0.75, 1), Color(0.5, 0.9, 0.4)]:
		var node := emitter(color, "star", 0.16, 28)
		node.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		node.emission_box_extents = Vector3(7, 0.2, 3)
		node.lifetime = 3.2
		node.gravity = Vector3(0, -2.2, 0)
		node.angular_velocity_max = 300.0
		node.angle_max = 180.0
		node.direction = Vector3.DOWN
		add_child(node)
		node.position = Vector3(0, 7.5, 0)


func _track(node: Node3D, at: Vector3, seconds: float) -> void:
	_active += 1
	add_child(node)
	node.global_position = at
	node.tree_exited.connect(func() -> void: _active -= 1)
	node.create_tween().tween_callback(node.queue_free).set_delay(maxf(seconds, 0.05))


## Tajo en arco del capitán.
func slash(at: Vector3, direction: Vector3, radius: float, arc_degrees: float, color: Color) -> void:
	if is_far(at):
		return
	var node := MeshInstance3D.new()
	node.mesh = _sector(0.5, deg_to_rad(arc_degrees) / 2.0)
	node.material_override = particle_material(Color(color, 0.75), false)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_track(node, at + Vector3(0, 0.55, 0), 0.24)
	node.rotation.y = atan2(direction.x, direction.z) + 0.5
	node.scale = Vector3.ONE * radius * 0.7
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "rotation:y", node.rotation.y - 0.6, 0.12)
	tween.tween_property(node, "scale", Vector3.ONE * radius, 0.1).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "transparency", 1.0, 0.13).set_delay(0.09)


## Zona donde va a caer un golpe contra el capitán. Se llena justo cuando cae.
func warning(at: Vector3, radius: float, seconds: float, color: Color) -> void:
	for is_edge: bool in [true, false]:
		var node := MeshInstance3D.new()
		node.mesh = _sector(0.93 if is_edge else 0.0, PI)
		node.material_override = particle_material(Color(color, 0.8 if is_edge else 0.26), false)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_track(node, at + Vector3(0, 0.05 if is_edge else 0.04, 0), seconds + 0.06)
		node.scale = Vector3.ONE * (radius if is_edge else 0.1)
		if not is_edge:
			node.create_tween().tween_property(node, "scale", Vector3.ONE * radius, seconds)


## Sector de anillo plano que apunta a +Z.
static func _sector(inner: float, half_angle: float) -> ArrayMesh:
	var key := [inner, snappedf(half_angle, 0.01)]
	if not _sectors.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var steps := 28
		for i in steps:
			var a := -half_angle + 2.0 * half_angle * i / steps
			var b := -half_angle + 2.0 * half_angle * (i + 1) / steps
			var from := Vector3(sin(a), 0, cos(a))
			var to := Vector3(sin(b), 0, cos(b))
			for point: Vector3 in [from * inner, from, to, from * inner, to, to * inner]:
				tool.add_vertex(point)
		_sectors[key] = tool.commit()
	return _sectors[key]
