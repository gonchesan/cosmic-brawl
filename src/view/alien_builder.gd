class_name AlienBuilder
## Arma cada especie con primitivas en estilo cómic. Miran hacia +Z.
## Estructura: raíz > Sway (reposo y caminata) > Body (golpes) > pivotes con nombre.

const COMIC := preload("res://shaders/comic.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")
const INK := Color(0.09, 0.06, 0.12)

## Altura de la cabeza, donde se apoya la corona.
const CROWN_Y := {
	&"titan": 1.66, &"kraken": 1.72, &"reaper": 1.66, &"martian": 1.68,
	&"watcher": 1.62, &"gunner": 1.62, &"medusa": 1.68, &"psychic": 1.86}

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
	match species.id:
		&"titan": _titan(body, species)
		&"kraken": _kraken(body, species)
		&"reaper": _reaper(body, species)
		&"martian": _martian(body, species)
		&"watcher": _watcher(body, species)
		&"gunner": _gunner(body, species)
		&"medusa": _medusa(body, species)
		&"psychic": _psychic(body, species)
	if is_captain:
		_captain(body, team_color, CROWN_Y[species.id])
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


## Par de ojos grandes, o con `glow` alto, dos luces sin pupila.
static func _eyes(body: Node3D, center: Vector3, gap: float, size: Vector3, white := Color.WHITE, glow := 0.25, pupils := true) -> void:
	var eyes := _pivot(body, "Eyes", center)
	for side: float in [-1.0, 1.0]:
		var at := center + Vector3(gap * side, 0, 0)
		ball(eyes, white, at, size, Vector3.ZERO, glow, 2.0)
		if pupils:
			ball(eyes, INK, at + Vector3(-0.01 * side, -0.01, size.z * 0.44), size * Vector3(0.46, 0.56, 0.45), Vector3.ZERO, 0.0, 0.0)


## Piernas gruesas con botas.
static func _legs(body: Node3D, color: Color, boots: Color, spread := 0.18, width := 0.12) -> void:
	for side: float in [-1.0, 1.0]:
		var leg := _pivot(body, "Leg" + _suffix(side), Vector3(spread * side, 0.45, 0))
		limb(leg, color, Vector3(spread * side, 0.1, 0.02), Vector3(spread * side, 0.48, 0), width * 1.1, width)
		ball(leg, boots, Vector3((spread + 0.02) * side, 0.1, 0.08), Vector3(width * 2.5, 0.22, 0.4))


static func _arms(body: Node3D, color: Color, hands: Color, shoulder: Vector3, hand: Vector3, width := 0.09, fist := 0.25) -> void:
	for side: float in [-1.0, 1.0]:
		var mirror := Vector3(side, 1, 1)
		var arm := _pivot(body, "Arm" + _suffix(side), shoulder * mirror)
		limb(arm, color, shoulder * mirror, hand * mirror, width, width * 1.2)
		ball(arm, hands, hand * mirror, Vector3.ONE * fist)


static func _suffix(side: float) -> String:
	return "L" if side < 0.0 else "R"


## Tentáculo curvo de dos tramos.
static func _tentacle(parent: Node3D, color: Color, from: Vector3, middle: Vector3, to: Vector3, width: float) -> void:
	limb(parent, color, from, middle, width, width * 0.8)
	ball(parent, color, middle, Vector3.ONE * width * 1.7, Vector3.ZERO, 0.0, 0.0)
	limb(parent, color, middle, to, width * 0.8, width * 0.25)


## Mole de roca con puños y espalda de cristal.
static func _titan(body: Node3D, s: SpeciesData) -> void:
	var dark := s.color.darkened(0.22)
	ball(body, s.color, Vector3(0, 0.86, 0), Vector3(1.12, 0.95, 0.82))
	ball(body, dark, Vector3(0, 0.62, 0.1), Vector3(0.72, 0.5, 0.66), Vector3.ZERO, 0.0, 0.0)
	ball(body, s.color.lightened(0.1), Vector3(0, 1.4, 0.16), Vector3(0.58, 0.5, 0.52))
	ball(body, dark, Vector3(0, 1.54, 0.34), Vector3(0.5, 0.14, 0.22), Vector3(12, 0, 0))
	_eyes(body, Vector3(0, 1.4, 0.38), 0.13, Vector3(0.2, 0.2, 0.14))
	_legs(body, dark, dark.darkened(0.15), 0.27, 0.17)
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(0.55 * side, 1.12, 0)
		var arm := _pivot(body, "Arm" + _suffix(side), shoulder)
		ball(arm, s.color, shoulder, Vector3(0.44, 0.42, 0.44))
		limb(arm, dark, shoulder, Vector3(0.7 * side, 0.68, 0.22), 0.13, 0.16)
		ball(arm, s.accent, Vector3(0.7 * side, 0.58, 0.28), Vector3(0.44, 0.42, 0.44), Vector3(0, 30, 20), 0.25)
		for spike: float in [-0.1, 0.1]:
			crystal(arm, s.accent, Vector3(0.7 * side + spike, 0.6, 0.4), Vector3(spike, 0.05, 0.3), 0.09)
		crystal(body, s.accent, Vector3(0.42 * side, 1.22, -0.12), Vector3(0.24 * side, 0.52, -0.1), 0.14)
		crystal(body, s.accent, Vector3(0.2 * side, 1.15, -0.3), Vector3(0.1 * side, 0.6, -0.3), 0.15)


static func crystal(parent: Node3D, color: Color, base: Vector3, reach: Vector3, width: float) -> void:
	var knee := base + reach * 0.45
	for piece: Array in [[base, knee, width * 0.75, width], [knee, base + reach, width, 0.0]]:
		var key := ["crystal", piece[2], piece[3], snappedf(piece[0].distance_to(piece[1]), 0.01)]
		if not _meshes.has(key):
			var mesh := CylinderMesh.new()
			mesh.bottom_radius = piece[2]
			mesh.top_radius = piece[3]
			mesh.height = key[3]
			mesh.radial_segments = 5
			mesh.rings = 0
			_meshes[key] = mesh
		var node := _part(parent, _meshes[key], material(color, 0.35, 2.5, true), (piece[0] + piece[1]) * 0.5)
		node.quaternion = Quaternion(Vector3.UP, reach.normalized())


## Cabeza alta de pulpo sobre un ramo de tentáculos.
static func _kraken(body: Node3D, s: SpeciesData) -> void:
	var dark := s.color.darkened(0.2)
	ball(body, s.color, Vector3(0, 1.2, -0.08), Vector3(0.9, 1.05, 0.86), Vector3(-14, 0, 0))
	ball(body, s.color, Vector3(0, 0.78, 0.04), Vector3(0.74, 0.55, 0.68))
	for spot: Array in [[Vector3(0.24, 1.56, 0.12), 0.16], [Vector3(-0.28, 1.5, 0.08), 0.13], [Vector3(0.02, 1.68, 0.02), 0.12]]:
		ball(body, s.accent, spot[0], Vector3.ONE * spot[1], Vector3.ZERO, 0.0, 0.0)
	_eyes(body, Vector3(0, 1.12, 0.35), 0.2, Vector3(0.3, 0.34, 0.2))
	for side: float in [-1.0, 1.0]:
		var leg := _pivot(body, "Leg" + _suffix(side), Vector3(0.18 * side, 0.6, 0))
		for turn: float in [-55.0, 0.0, 55.0]:
			var way := Vector3(side, 0, 0).rotated(Vector3.UP, deg_to_rad(turn))
			_tentacle(leg, dark, way * 0.2 + Vector3(0, 0.6, 0), way * 0.42 + Vector3(0, 0.16, 0), way * 0.72 + Vector3(0, 0.12, 0), 0.13)
		var shoulder := Vector3(0.32 * side, 0.85, 0.12)
		var whip := _pivot(body, "Tentacle" + _suffix(side), shoulder)
		_tentacle(whip, s.color.lightened(0.08), shoulder, Vector3(0.68 * side, 0.82, 0.36), Vector3(0.6 * side, 1.25, 0.68), 0.12)
		for sucker: float in [0.25, 0.6]:
			ball(whip, s.accent, Vector3(0.68 * side, 0.82, 0.36).lerp(Vector3(0.6 * side, 1.25, 0.68), sucker) + Vector3(-0.07 * side, 0, 0),
				Vector3.ONE * 0.09, Vector3.ZERO, 0.0, 0.0)


## Encapuchado delgado con dos cuchillas de luz.
static func _reaper(body: Node3D, s: SpeciesData) -> void:
	var dark := s.color.darkened(0.3)
	limb(body, s.color, Vector3(0, 0.34, 0), Vector3(0, 1.08, 0), 0.42, 0.2)
	ball(body, s.accent, Vector3(0, 0.86, 0.22), Vector3(0.16, 0.22, 0.1), Vector3.ZERO, 0.9, 2.0)
	ball(body, s.color, Vector3(0, 1.34, -0.02), Vector3(0.68, 0.7, 0.66))
	limb(body, s.color, Vector3(0, 1.52, -0.16), Vector3(0, 1.72, -0.62), 0.24, 0.0)
	ball(body, INK, Vector3(0, 1.3, 0.14), Vector3(0.5, 0.5, 0.44), Vector3.ZERO, 0.0, 0.0)
	_eyes(body, Vector3(0, 1.32, 0.34), 0.12, Vector3(0.17, 0.2, 0.1), s.accent, 1.0, false)
	_legs(body, dark, dark, 0.15, 0.1)
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(0.24 * side, 1.0, 0.04)
		var elbow := Vector3(0.54 * side, 1.12, 0.26)
		var arm := _pivot(body, "Arm" + _suffix(side), shoulder)
		ball(arm, dark, shoulder, Vector3(0.3, 0.26, 0.3))
		limb(arm, s.color, shoulder, elbow, 0.08, 0.09)
		ball(arm, dark, elbow, Vector3.ONE * 0.22)
		crystal(arm, s.accent, elbow, Vector3(-0.08 * side, -0.62, 0.46), 0.1)


## El clásico verde cabezón, con traje plateado y lanza de fotones.
static func _martian(body: Node3D, s: SpeciesData) -> void:
	ball(body, s.accent, Vector3(0, 0.7, 0), Vector3(0.6, 0.72, 0.52))
	ball(body, Color(0.95, 0.35, 0.3), Vector3(0, 0.74, 0.25), Vector3(0.16, 0.16, 0.08), Vector3.ZERO, 0.6, 2.0)
	ball(body, s.color, Vector3(0, 1.36, 0.02), Vector3(0.92, 0.74, 0.74))
	ball(body, s.color, Vector3(0, 1.12, 0.1), Vector3(0.5, 0.36, 0.48), Vector3.ZERO, 0.0, 0.0)
	_eyes(body, Vector3(0, 1.34, 0.33), 0.2, Vector3(0.32, 0.36, 0.2))
	_legs(body, s.accent.darkened(0.15), Color(0.95, 0.35, 0.3), 0.16)
	_arms(body, s.accent.darkened(0.08), s.color, Vector3(0.26, 0.88, 0.02), Vector3(0.47, 0.62, 0.22), 0.08, 0.22)
	for side: float in [-1.0, 1.0]:
		var antenna := _pivot(body, "Antenna" + _suffix(side), Vector3(0.24 * side, 1.62, 0))
		limb(antenna, s.color.darkened(0.25), Vector3(0.24 * side, 1.62, 0), Vector3(0.42 * side, 1.98, 0.04), 0.04, 0.03, 0.0, 2.0)
		ball(antenna, Color(1.0, 0.85, 0.25), Vector3(0.42 * side, 2.0, 0.04), Vector3.ONE * 0.17, Vector3.ZERO, 0.5, 2.0)
	var spear := _pivot(body, "Weapon", Vector3(0.48, 0.62, 0.26))
	limb(spear, Color(0.36, 0.38, 0.48), Vector3(0.48, 0.1, 0.26), Vector3(0.48, 1.6, 0.26), 0.045, 0.045)
	crystal(spear, Color(0.35, 0.95, 1.0), Vector3(0.48, 1.56, 0.26), Vector3(0, 0.56, 0), 0.13)


## Un globo ocular que levita, con anillo que enfoca el rayo.
static func _watcher(body: Node3D, s: SpeciesData) -> void:
	var center := Vector3(0, 1.1, 0)
	ball(body, s.color, center + Vector3(0, 0, -0.06), Vector3(1.08, 1.06, 1.0))
	for at: Vector3 in [Vector3(0.36, 1.46, -0.2), Vector3(-0.4, 1.36, -0.22), Vector3(-0.3, 0.72, -0.16), Vector3(0.42, 0.86, -0.2)]:
		ball(body, s.color.darkened(0.18), at, Vector3.ONE * 0.24, Vector3.ZERO, 0.0, 0.0)
	var eyes := _pivot(body, "Eyes", center + Vector3(0, 0, 0.3))
	ball(eyes, Color.WHITE, center + Vector3(0, 0, 0.24), Vector3(0.8, 0.78, 0.5), Vector3.ZERO, 0.25, 2.0)
	ball(eyes, s.accent, center + Vector3(0, 0, 0.42), Vector3(0.46, 0.48, 0.22), Vector3.ZERO, 0.3, 0.0)
	ball(eyes, INK, center + Vector3(0, 0, 0.5), Vector3(0.22, 0.28, 0.12), Vector3.ZERO, 0.0, 0.0)
	ball(eyes, Color.WHITE, center + Vector3(0.09, 0.11, 0.54), Vector3(0.1, 0.1, 0.06), Vector3.ZERO, 0.6, 0.0)
	var lens := _pivot(body, "Weapon", center + Vector3(0, 0, 0.5))
	_torus(lens, s.accent, center + Vector3(0, 0, 0.44), 0.3, 0.36, Vector3(90, 0, 0), 0.6)
	for side: float in [-1.0, 1.0]:
		var stalk := _pivot(body, "Antenna" + _suffix(side), Vector3(0.36 * side, 1.5, -0.05))
		limb(stalk, s.color.darkened(0.2), Vector3(0.34 * side, 1.46, -0.05), Vector3(0.58 * side, 1.84, 0), 0.06, 0.045, 0.0, 2.0)
		ball(stalk, Color.WHITE, Vector3(0.58 * side, 1.88, 0), Vector3.ONE * 0.22, Vector3.ZERO, 0.25, 2.0)
		ball(stalk, INK, Vector3(0.58 * side, 1.88, 0.09), Vector3.ONE * 0.1, Vector3.ZERO, 0.0, 0.0)
		var leg := _pivot(body, "Leg" + _suffix(side), Vector3(0.18 * side, 0.68, 0))
		for depth: float in [-0.16, 0.14]:
			_tentacle(leg, s.color.darkened(0.25), Vector3(0.2 * side, 0.7, depth), Vector3(0.3 * side, 0.42, depth * 1.4), Vector3(0.18 * side, 0.16, depth * 1.2), 0.08)


static func _torus(parent: Node3D, color: Color, at: Vector3, inner: float, outer: float, degrees: Vector3, glow := 0.0) -> void:
	var key := ["torus", inner, outer]
	if not _meshes.has(key):
		var mesh := TorusMesh.new()
		mesh.inner_radius = inner
		mesh.outer_radius = outer
		mesh.rings = 28
		mesh.ring_segments = 8
		_meshes[key] = mesh
	_part(parent, _meshes[key], material(color, glow, 2.0), at, Vector3.ONE, degrees)


## Soldado con armadura, casco de visor y cañón al hombro.
static func _gunner(body: Node3D, s: SpeciesData) -> void:
	var metal := Color(0.36, 0.38, 0.48)
	ball(body, s.color, Vector3(0, 0.8, 0), Vector3(0.86, 0.84, 0.68))
	_torus(body, s.accent, Vector3(0, 0.52, 0), 0.3, 0.42, Vector3.ZERO)
	ball(body, s.color.lightened(0.08), Vector3(0, 1.34, 0.02), Vector3(0.74, 0.68, 0.68))
	ball(body, INK, Vector3(0, 1.34, 0.18), Vector3(0.62, 0.38, 0.44), Vector3.ZERO, 0.0, 0.0)
	_eyes(body, Vector3(0, 1.34, 0.38), 0.13, Vector3(0.19, 0.22, 0.1), s.accent.lightened(0.25), 0.9, false)
	_legs(body, metal, s.color.darkened(0.25), 0.2, 0.14)
	_arms(body, metal, s.color.darkened(0.2), Vector3(0.4, 1.0, 0), Vector3(0.52, 0.66, 0.24), 0.1, 0.27)
	for side: float in [-1.0, 1.0]:
		ball(body, s.accent, Vector3(0.44 * side, 1.08, 0), Vector3(0.36, 0.28, 0.4))
		limb(body, metal, Vector3(0.18 * side, 0.7, -0.4), Vector3(0.18 * side, 1.2, -0.4), 0.13, 0.13)
	var cannon := _pivot(body, "Weapon", Vector3(0.52, 0.72, 0.2))
	limb(cannon, metal, Vector3(0.52, 0.72, -0.1), Vector3(0.52, 0.78, 0.62), 0.16, 0.16)
	limb(cannon, s.color.darkened(0.2), Vector3(0.52, 0.78, 0.6), Vector3(0.52, 0.8, 0.78), 0.17, 0.23)
	ball(cannon, s.accent, Vector3(0.52, 0.8, 0.78), Vector3(0.34, 0.34, 0.12), Vector3.ZERO, 1.0, 0.0)


## Campana luminosa con flecos que flotan.
static func _medusa(body: Node3D, s: SpeciesData) -> void:
	var bell := _pivot(body, "Bell", Vector3(0, 1.3, 0))
	ball(bell, s.color, Vector3(0, 1.32, 0), Vector3(1.2, 0.82, 1.1), Vector3.ZERO, 0.15)
	_torus(bell, s.color.lightened(0.3), Vector3(0, 1.14, 0), 0.44, 0.62, Vector3.ZERO, 0.2)
	for i in 7:
		var angle := TAU * i / 7.0 + 0.45
		ball(bell, s.accent, Vector3(cos(angle) * 0.58, 1.14, sin(angle) * 0.56), Vector3.ONE * 0.17, Vector3.ZERO, 0.9, 2.0)
	ball(body, s.color.darkened(0.12), Vector3(0, 0.96, 0.04), Vector3(0.66, 0.6, 0.6))
	_eyes(body, Vector3(0, 0.96, 0.28), 0.15, Vector3(0.25, 0.29, 0.18))
	for side: float in [-1.0, 1.0]:
		var leg := _pivot(body, "Leg" + _suffix(side), Vector3(0.16 * side, 0.85, 0))
		for depth: float in [-0.22, 0.0, 0.2]:
			var tone := s.accent if depth == 0.0 else s.color.lightened(0.2)
			_tentacle(leg, tone, Vector3(0.18 * side, 0.82, depth), Vector3((0.34 + absf(depth) * 0.3) * side, 0.5, depth * 1.4),
				Vector3(0.2 * side, 0.14, depth * 1.5), 0.075)


## Gris de cráneo enorme y ojos negros, con túnica y un halo de poder.
static func _psychic(body: Node3D, s: SpeciesData) -> void:
	limb(body, s.accent.darkened(0.25), Vector3(0, 0.22, 0), Vector3(0, 1.0, 0), 0.4, 0.17)
	_torus(body, Color(1.0, 0.82, 0.3), Vector3(0, 0.96, 0), 0.14, 0.24, Vector3.ZERO)
	ball(body, s.color, Vector3(0, 1.52, -0.05), Vector3(0.94, 0.8, 0.86))
	ball(body, s.color, Vector3(0, 1.22, 0.1), Vector3(0.5, 0.46, 0.46), Vector3.ZERO, 0.0, 0.0)
	var center := Vector3(0, 1.36, 0.32)
	var eyes := _pivot(body, "Eyes", center)
	for side: float in [-1.0, 1.0]:
		ball(eyes, INK, center + Vector3(0.19 * side, 0, 0), Vector3(0.3, 0.42, 0.18), Vector3(0, 20 * side, -24 * side), 0.0, 0.0)
		ball(eyes, Color.WHITE, center + Vector3(0.2 * side + 0.05, 0.09, 0.09), Vector3(0.08, 0.1, 0.05), Vector3.ZERO, 0.6, 0.0)
	_arms(body, s.accent.darkened(0.15), s.color, Vector3(0.2, 0.86, 0.04), Vector3(0.5, 0.92, 0.3), 0.09, 0.2)
	var halo := _pivot(body, "Halo", Vector3(0, 1.5, -0.05))
	_torus(halo, s.accent, Vector3(0, 1.5, -0.05), 0.6, 0.67, Vector3(18, 0, 12), 0.8)


static func _captain(body: Node3D, team_color: Color, crown_y: float) -> void:
	var gold := Color(1.0, 0.78, 0.16)
	limb(body, gold, Vector3(0, crown_y, 0), Vector3(0, crown_y + 0.17, 0), 0.24, 0.27)
	for i in 5:
		var angle := TAU * i / 5.0
		var at := Vector3(cos(angle) * 0.22, crown_y + 0.14, sin(angle) * 0.22)
		limb(body, gold, at, at + Vector3(cos(angle) * 0.04, 0.24, sin(angle) * 0.04), 0.07, 0.0)
	var cape := _pivot(body, "Cape", Vector3(0, 1.12, -0.46))
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.8, 0.95, 0.06)
	_part(cape, mesh, material(team_color, 0.1, 3.0, true), Vector3(0, 0.68, -0.58), Vector3.ONE, Vector3(16, 0, 0))
