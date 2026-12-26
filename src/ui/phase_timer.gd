class_name PhaseTimer
extends Control
## Reloj de las fases con tiempo límite. Se detiene solo con la pausa.

signal timeout

const SIZE := 58.0
## Desde aquí se pone rojo y suena cada segundo.
const URGENT_SECONDS := 5.0

var left := 0.0
var _total := 1.0
var _pop := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func start(seconds: float) -> void:
	_total = seconds
	left = seconds
	_pop = 0.0
	show()


func stop() -> void:
	hide()


func _process(delta: float) -> void:
	if not visible:
		return
	var before := ceili(left)
	left = maxf(left - delta, 0.0)
	_pop = maxf(_pop - delta * 4.0, 0.0)
	if ceili(left) < before and left <= URGENT_SECONDS and left > 0.0:
		_pop = 1.0
		AudioDirector.play("click", 0.0, 1.5, 0.0)
	queue_redraw()
	if left <= 0.0:
		stop()
		timeout.emit()


func _draw() -> void:
	var urgent := left <= URGENT_SECONDS
	var color := Color(1.0, 0.36, 0.32) if urgent else UITheme.ACCENT
	var center := size / 2.0
	var radius := SIZE / 2.0 - 3.0 + (0.0 if Settings.reduced_motion else 3.0 * _pop)
	draw_circle(center, radius, UITheme.INK, true, -1.0, true)
	draw_circle(center, radius - 4.0, UITheme.PAPER, true, -1.0, true)
	draw_arc(center, radius - 6.5, -PI / 2.0, -PI / 2.0 + TAU * left / _total, 48, color, 6.0, true)
	draw_string(UITheme.heading_font(), Vector2(0, center.y + 8), str(ceili(left)), HORIZONTAL_ALIGNMENT_CENTER, size.x, 22,
		UITheme.BAD if urgent else UITheme.INK)
