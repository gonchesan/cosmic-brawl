class_name CrateView
extends Node3D
## Una caja: sombra que crece durante el aviso, caída y premio en el suelo.

const DROP_HEIGHT := 11.0
const DROP_TICKS := 9.0

var data: CrateData
var lands_at := 0
var landed := false
var _box := Node3D.new()
var _shadow := MeshInstance3D.new()
var _warned_at := 0.0


func setup(event: Dictionary) -> void:
	data = event.data
	lands_at = event.until
	_warned_at = event.tick
	var imperial: bool = event.owner >= 0
	var color := UITheme.ACCENT if imperial else data.color
	position = BoardView.to_world(event.at)
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	_shadow.mesh = disc
	_shadow.material_override = AlienBuilder.glass(Color(0.05, 0.03, 0.10, 0.6))
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.position.y = 0.05
	add_child(_shadow)
	var edge := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.95
	ring.outer_radius = 1.12
	ring.rings = 32
	ring.ring_segments = 6
	edge.mesh = ring
	edge.scale.y = 0.3
	edge.position.y = 0.07
	edge.material_override = AlienBuilder.glass(Color(color, 0.95), 0.6)
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(edge)
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * (1.0 if imperial else 0.82)
	_part(cube, color, Vector3.ZERO)
	for axis: Vector3 in [Vector3(1.06, 0.2, 1.06), Vector3(0.2, 1.06, 1.06)]:
		var band := BoxMesh.new()
		band.size = cube.size * axis
		_part(band, Color(0.96, 0.92, 0.80) if not imperial else Color(0.75, 0.2, 0.25), Vector3.ZERO)
	add_child(_box)
	_box.position.y = DROP_HEIGHT
	_box.hide()


func update(tick: float) -> void:
	var progress := clampf((tick - _warned_at) / (lands_at - _warned_at), 0.0, 1.0)
	_shadow.scale = Vector3(0.2 + 0.75 * progress, 1.0, 0.2 + 0.75 * progress)
	var fall := clampf((tick - lands_at + DROP_TICKS) / DROP_TICKS, 0.0, 1.0)
	_box.visible = fall > 0.0
	_box.position.y = lerpf(DROP_HEIGHT, 0.55, fall * fall)
	if landed:
		_box.position.y = 0.62 + sin(tick * 0.25) * 0.08
	_box.rotation.y = tick * 0.06


func _part(mesh: Mesh, color: Color, at: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = AlienBuilder.material(color, 0.2, 2.5, true)
	node.position = at
	_box.add_child(node)
