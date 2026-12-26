class_name CameraRig
extends Camera3D
## Planos con transición suave, sacudida y acercamiento final.

## Posición, punto de mira y campo visual.
const SHOTS := {
	&"menu": [Vector3(-2.6, 3.0, 9.4), Vector3(-2.2, 1.7, 0.0), 40.0],
	&"choice": [Vector3(0.0, 5.0, 10.6), Vector3(0.0, 0.05, 0.6), 42.0],
	&"plan": [Vector3(0.0, 12.6, 11.2), Vector3(0.0, 0.0, 1.1), 42.0],
	&"fight": [Vector3(0.0, 11.4, 11.4), Vector3(0.0, 0.0, 1.0), 42.0],
	&"result": [Vector3(0.0, 3.6, 10.8), Vector3(0.0, 2.1, 0.0), 42.0],
}
const MAX_SHAKE := 0.22

var _shot: Array = SHOTS[&"plan"]
var _position: Vector3
var _target: Vector3
var _trauma := 0.0
var _time := 0.0
var _focus := Vector3.ZERO
var _focus_amount := 0.0
var _focus_goal := 0.0


func _ready() -> void:
	cut_to(&"plan")


func cut_to(shot: StringName) -> void:
	go_to(shot)
	_position = _shot[0]
	_target = _shot[1]
	fov = _shot[2]


func go_to(shot: StringName) -> void:
	_shot = SHOTS[shot]
	_focus_goal = 0.0
	if Settings.reduced_motion:
		_position = _shot[0]
		_target = _shot[1]


## Entrada al combate: arranca más cerca y se abre hasta ver todo el tablero.
func fight_intro() -> void:
	go_to(&"fight")
	if not Settings.reduced_motion:
		_position = Vector3(0, 7.0, 9.0)
		_target = Vector3(0, 0.3, -0.5)


func shake(amount: float) -> void:
	Nav.rumble(amount)
	if not Settings.reduced_motion:
		_trauma = minf(_trauma + amount, 1.0)


func focus(point: Vector3) -> void:
	if not Settings.reduced_motion:
		_focus = point
		_focus_goal = 0.42


func _process(delta: float) -> void:
	_time += delta
	var blend := 1.0 - exp(-4.0 * delta)
	_position = _position.lerp(_shot[0], blend)
	_target = _target.lerp(_shot[1], blend)
	fov = lerpf(fov, _shot[2], blend)
	_focus_amount = lerpf(_focus_amount, _focus_goal, 1.0 - exp(-6.0 * delta))
	_trauma = maxf(_trauma - delta * 1.9, 0.0)
	var strength := _trauma * _trauma * MAX_SHAKE
	var jolt := Vector3(sin(_time * 71.0), sin(_time * 83.0 + 1.0), sin(_time * 59.0 + 2.0)) * strength
	var drift := Vector3.ZERO if Settings.reduced_motion else Vector3(sin(_time * 0.35) * 0.12, sin(_time * 0.27) * 0.08, 0)
	var at := _position.lerp(_focus + Vector3(0, 4.2, 5.4), _focus_amount) + drift + jolt
	var look := _target.lerp(_focus + Vector3(0, 0.6, 0), _focus_amount) + jolt * 0.6
	look_at_from_position(at, look)
