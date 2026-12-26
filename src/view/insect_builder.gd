class_name InsectBuilder
## Arma cada especie con primitivas en estilo cómic. Miran hacia +Z.
## Estructura: raíz > Sway (reposo y caminata) > Body (golpes) > pivotes con nombre.

const COMIC := preload("res://shaders/comic.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")
const INK := Color(0.09, 0.06, 0.12)

static var _materials: Dictionary = {}
static var _meshes: Dictionary = {}


static func build(species: SpeciesData, team_color: Color, is_captain: bool) -> Node3D:
	var root := Node3D.new()
	var sway := Node3D.new()
	sway.name = "Sway"
	root.add_child(sway)
	var body := Node3D.new()
	body.name = "Body"
	sway.add_child(body)
	_ring(root, team_color)
	_common(body, species)
	match species.id:
		&"rhino": _rhino(body, species)
		&"stag": _stag(body, species)
		&"mantis": _mantis(body, species)
		&"ant": _ant(body, species)
		&"wasp": _wasp(body, species)
		&"bombardier": _bombardier(body, species)
		&"firefly": _firefly(body, species)
		&"cicada": _cicada(body, species)
	if is_captain:
		_captain(body, team_color)
	return root


## Material compartido por color: Godot agrupa el dibujo de piezas iguales.
static func material(color: Color, glow := 0.0, outline := 3.0, hard_edges := false, sway := 0.0) -> Material:
	var key := [color, glow, outline, hard_edges, sway]
	if _materials.has(key):
		return _materials[key]
	var made: Material
	if color.a < 1.0:
		made = glass(color, glow)
	else:
		var comic := ShaderMaterial.new()
		comic.shader = COMIC
		comic.set_shader_parameter("base", color)
		comic.set_shader_parameter("glow", glow)
		comic.set_shader_parameter("sway", sway)
		if outline > 0.0:
			var ink := ShaderMaterial.new()
			ink.shader = OUTLINE
			ink.set_shader_parameter("width", outline)
			ink.set_shader_parameter("from_center", hard_edges)
			ink.set_shader_parameter("sway", sway)
			comic.next_pass = ink
		made = comic
	_materials[key] = made
	return made


static func glass(color: Color, glow := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	return mat


static func sphere() -> Mesh:
	if not _meshes.has("sphere"):
		var mesh := SphereMesh.new()
		mesh.radius = 0.5
		mesh.height = 1.0
		mesh.radial_segments = 20
		mesh.rings = 10
		_meshes["sphere"] = mesh
	return _meshes["sphere"]


static func ball(parent: Node3D, color: Color, at: Vector3, size: Vector3, degrees := Vector3.ZERO,
		glow := 0.0, outline := 3.0) -> MeshInstance3D:
	return _part(parent, sphere(), material(color, glow, outline), at, size, degrees)


## Cono o cilindro entre dos puntos.
static func limb(parent: Node3D, color: Color, from: Vector3, to: Vector3, start: float, end: float,
		sway := 0.0, outline := 3.0) -> MeshInstance3D:
	var key := [start, end, snappedf(from.distance_to(to), 0.01)]
	if not _meshes.has(key):
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = start
		mesh.top_radius = end
		mesh.height = key[2]
		mesh.radial_segments = 10
		mesh.rings = 3 if sway > 0.0 else 1
		_meshes[key] = mesh
	var node := _part(parent, _meshes[key], material(color, 0.0, outline, false, sway), (from + to) * 0.5)
	node.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
	return node


## Punto de giro. Sus hijos usan las mismas coordenadas que el cuerpo.
static func _pivot(parent: Node3D, pivot_name: String, at: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = pivot_name
	pivot.position = at
	parent.add_child(pivot)
	var inner := Node3D.new()
	inner.position = -at
	pivot.add_child(inner)
	return inner


static func _part(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3, size := Vector3.ONE,
		degrees := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	node.scale = size
	node.rotation_degrees = degrees
	parent.add_child(node)
	return node


static func _ring(root: Node3D, color: Color) -> void:
	if not _meshes.has("ring"):
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.54
		mesh.outer_radius = 0.72
		mesh.rings = 32
		mesh.ring_segments = 8
		_meshes["ring"] = mesh
	var ring := _part(root, _meshes["ring"], material(color, 0.45, 2.5), Vector3(0, 0.05, 0), Vector3(1, 0.4, 1))
	ring.name = "Ring"


## Cuerpo de pie, piernas gruesas y ojos grandes: la base de todos los guerreros.
static func _common(body: Node3D, s: SpeciesData) -> void:
	var slim := 0.75 if s.id in [&"mantis", &"ant", &"wasp"] else 1.0
	ball(body, s.color, Vector3(0, 0.72, 0), Vector3(0.72 * slim, 0.85, 0.62 * slim))
	ball(body, s.accent, Vector3(0, 0.70, 0.12), Vector3(0.5 * slim, 0.62, 0.45 * slim), Vector3.ZERO, 0.0, 0.0)
	ball(body, s.color.lightened(0.08), Vector3(0, 1.28, 0.08), Vector3(0.62, 0.54, 0.56))
	var eyes := _pivot(body, "Eyes", Vector3(0, 1.36, 0.28))
	for side: float in [-1.0, 1.0]:
		var suffix := "L" if side < 0.0 else "R"
		var leg := _pivot(body, "Leg" + suffix, Vector3(0.17 * side, 0.45, 0))
		limb(leg, s.color.darkened(0.25), Vector3(0.17 * side, 0.45, 0), Vector3(0.2 * side, 0.1, 0.02), 0.11, 0.13)
		ball(leg, s.color.darkened(0.35), Vector3(0.2 * side, 0.1, 0.08), Vector3(0.28, 0.2, 0.38))
		if s.id != &"mantis":
			var arm := _pivot(body, "Arm" + suffix, Vector3(0.3 * slim * side, 0.88, 0.02))
			limb(arm, s.color.darkened(0.2), Vector3(0.3 * slim * side, 0.88, 0.02), Vector3(0.46 * side, 0.62, 0.2), 0.08, 0.1)
			ball(arm, s.color.darkened(0.3), Vector3(0.46 * side, 0.6, 0.22), Vector3(0.24, 0.24, 0.24))
		if s.id != &"cicada":
			ball(eyes, Color.WHITE, Vector3(0.16 * side, 1.36, 0.28), Vector3(0.26, 0.30, 0.18), Vector3.ZERO, 0.25, 2.0)
			ball(eyes, INK, Vector3(0.15 * side, 1.35, 0.36), Vector3(0.12, 0.17, 0.08), Vector3.ZERO, 0.0, 0.0)
		if s.id not in [&"rhino", &"stag"]:
			var antenna := _pivot(body, "Antenna" + suffix, Vector3(0.12 * side, 1.5, 0.1))
			limb(antenna, s.color.darkened(0.4), Vector3(0.12 * side, 1.5, 0.1), Vector3(0.28 * side, 1.82, 0.22), 0.03, 0.025, 0.0, 2.0)
			ball(antenna, s.accent, Vector3(0.28 * side, 1.83, 0.22), Vector3.ONE * 0.13, Vector3.ZERO, 0.0, 2.0)


static func _shell(body: Node3D, color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		ball(body, color, Vector3(0.17 * side, 0.78, -0.2), Vector3(0.46, 0.95, 0.42), Vector3(8, 0, 6 * side))


static func _wings(body: Node3D, color: Color, size: Vector3, spread: float) -> void:
	for side: float in [-1.0, 1.0]:
		var at := Vector3(0.12 * side, 0.95, -0.24)
		var wing := _pivot(body, "Wing" + ("L" if side < 0.0 else "R"), at)
		ball(wing, color, Vector3(0.36 * side, 1.05, -0.3), size, Vector3(15, -20 * side, -spread * side))


static func _rhino(body: Node3D, s: SpeciesData) -> void:
	_shell(body, s.color.darkened(0.15))
	limb(body, s.accent, Vector3(0, 1.42, 0.3), Vector3(0, 1.72, 0.66), 0.13, 0.09)
	limb(body, s.accent, Vector3(0, 1.72, 0.66), Vector3(0, 2.08, 0.68), 0.09, 0.01)
	limb(body, s.accent, Vector3(0, 1.5, 0.05), Vector3(0, 1.78, 0.12), 0.09, 0.01)


static func _stag(body: Node3D, s: SpeciesData) -> void:
	_shell(body, s.color.darkened(0.15))
	var horn := s.accent.lightened(0.28)
	for side: float in [-1.0, 1.0]:
		var base := Vector3(0.16 * side, 1.45, 0.25)
		var elbow := Vector3(0.44 * side, 1.78, 0.48)
		var pincer := _pivot(body, "Pincer" + ("L" if side < 0.0 else "R"), base)
		limb(pincer, horn, base, elbow, 0.09, 0.08)
		limb(pincer, horn, elbow, Vector3(0.12 * side, 2.1, 0.66), 0.08, 0.02)
		limb(pincer, horn, elbow, Vector3(0.2 * side, 1.82, 0.6), 0.05, 0.01)


static func _mantis(body: Node3D, s: SpeciesData) -> void:
	ball(body, s.color.darkened(0.15), Vector3(0, 0.6, -0.32), Vector3(0.4, 0.45, 0.85), Vector3(-25, 0, 0))
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(0.22 * side, 0.95, 0.08)
		var elbow := Vector3(0.52 * side, 1.25, 0.3)
		var arm := _pivot(body, "Arm" + ("L" if side < 0.0 else "R"), shoulder)
		limb(arm, s.color.darkened(0.1), shoulder, elbow, 0.08, 0.09)
		limb(arm, s.accent, elbow, Vector3(0.42 * side, 0.55, 0.62), 0.12, 0.01)


static func _ant(body: Node3D, s: SpeciesData) -> void:
	ball(body, s.accent, Vector3(0, 0.55, -0.42), Vector3(0.55, 0.5, 0.65))
	var spear := _pivot(body, "Weapon", Vector3(0.48, 0.62, 0.24))
	limb(spear, Color(0.62, 0.42, 0.22), Vector3(0.48, 0.1, 0.24), Vector3(0.48, 1.75, 0.24), 0.04, 0.04)
	limb(spear, Color(0.75, 0.95, 0.55), Vector3(0.48, 1.72, 0.24), Vector3(0.48, 2.12, 0.24), 0.13, 0.0)
	for side: float in [-1.0, 1.0]:
		limb(body, s.accent, Vector3(0.12 * side, 1.12, 0.32), Vector3(0.03 * side, 1.05, 0.5), 0.05, 0.01)


static func _wasp(body: Node3D, s: SpeciesData) -> void:
	var tail := _pivot(body, "Tail", Vector3(0, 0.65, -0.2))
	for i in 3:
		var width := 0.5 - 0.1 * i
		var tone := s.accent if i % 2 == 0 else s.color
		ball(tail, tone, Vector3(0, 0.62 - 0.13 * i, -0.3 - 0.17 * i), Vector3(width, width, 0.3))
	limb(tail, s.accent, Vector3(0, 0.34, -0.72), Vector3(0, 0.2, -0.98), 0.07, 0.0)
	_wings(body, Color(0.85, 0.95, 1.0, 0.6), Vector3(0.36, 0.95, 0.06), 55)


static func _bombardier(body: Node3D, s: SpeciesData) -> void:
	_shell(body, s.color)
	ball(body, s.accent, Vector3(0, 1.45, -0.02), Vector3(0.56, 0.36, 0.5))
	var cannon := _pivot(body, "Weapon", Vector3(0.46, 0.62, 0.1))
	limb(cannon, s.color.darkened(0.4), Vector3(0.46, 0.62, 0.1), Vector3(0.46, 0.75, 0.66), 0.14, 0.18)
	ball(cannon, s.accent, Vector3(0.46, 0.75, 0.66), Vector3(0.24, 0.24, 0.12), Vector3.ZERO, 0.8, 0.0)


static func _firefly(body: Node3D, s: SpeciesData) -> void:
	var tail := _pivot(body, "Tail", Vector3(0, 0.6, -0.15))
	ball(tail, s.accent, Vector3(0, 0.55, -0.4), Vector3(0.62, 0.62, 0.72), Vector3.ZERO, 1.1)
	_wings(body, Color(0.9, 0.9, 1.0, 0.55), Vector3(0.34, 0.8, 0.06), 45)


static func _cicada(body: Node3D, s: SpeciesData) -> void:
	var eyes: Node3D = body.get_node("Eyes").get_child(0)
	for side: float in [-1.0, 1.0]:
		ball(eyes, s.accent, Vector3(0.32 * side, 1.38, 0.18), Vector3(0.3, 0.32, 0.3))
		ball(eyes, INK, Vector3(0.33 * side, 1.4, 0.31), Vector3(0.11, 0.13, 0.07), Vector3.ZERO, 0.0, 0.0)
	_wings(body, Color(0.75, 1.0, 0.9, 0.6), Vector3(0.5, 1.35, 0.06), 28)


static func _captain(body: Node3D, team_color: Color) -> void:
	var gold := Color(1.0, 0.78, 0.16)
	limb(body, gold, Vector3(0, 1.51, 0), Vector3(0, 1.66, 0), 0.22, 0.25)
	for i in 5:
		var angle := TAU * i / 5.0
		var at := Vector3(cos(angle) * 0.2, 1.64, sin(angle) * 0.2)
		limb(body, gold, at, at * Vector3(1.2, 1, 1.2) + Vector3(0, 0.24, 0), 0.07, 0.0)
	var cape := _pivot(body, "Cape", Vector3(0, 1.12, -0.42))
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.74, 0.95, 0.06)
	_part(cape, mesh, material(team_color, 0.1, 3.0, true), Vector3(0, 0.68, -0.52), Vector3.ONE, Vector3(16, 0, 0))
