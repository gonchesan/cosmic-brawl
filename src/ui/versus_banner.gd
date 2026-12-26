class_name VersusBanner
extends Control
## Presentación "Tú vs. rival". Un clic la salta.

signal done

var _left := ""
var _right := ""
var _left_color := Color.WHITE
var _right_color := Color.WHITE
var _slide := 0.0
var _tween: Tween


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	hide()


func open(home: TeamState, rival_name: String, rival_color: Color) -> void:
	_left = home.display_name
	_left_color = home.color
	_right = rival_name
	_right_color = rival_color
	_slide = 1.0 if Settings.reduced_motion else 0.0
	show()
	AudioDirector.play("whoosh")
	_tween = create_tween()
	_tween.tween_property(self, "_slide", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(0.65)
	_tween.tween_property(self, "_slide", 0.0, 0.15)
	_tween.tween_callback(_finish)


func _finish() -> void:
	if visible:
		hide()
		done.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_skip()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_accept"):
		_skip()


func _skip() -> void:
	_tween.kill()
	get_viewport().set_input_as_handled()
	_finish()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var middle := size / 2.0
	var travel := (1.0 - _slide) * (middle.x + 120.0)
	var font := UITheme.heading_font()
	for side: float in [-1.0, 1.0]:
		var shift := Vector2(travel * side, 0)
		var y := middle.y - 60.0 * -side - 45.0
		var outer := 0.0 if side < 0.0 else size.x
		var inner := middle.x + 170.0 * -side
		var color := _left_color if side < 0.0 else _right_color
		var points := PackedVector2Array([Vector2(outer, y), Vector2(inner + 25, y), Vector2(inner - 25, y + 90), Vector2(outer, y + 90)])
		for i in points.size():
			points[i] += shift
		draw_colored_polygon(points, color.darkened(0.1))
		points.append(points[0])
		draw_polyline(points, UITheme.INK, 7.0, true)
		var text := _left if side < 0.0 else _right
		var at := Vector2(0.0 if side < 0.0 else middle.x - 150.0, y + 62) + shift
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, middle.x + 150, 46, 16, UITheme.INK)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, middle.x + 150, 46, Color.WHITE)
	draw_set_transform(middle, -0.1, Vector2.ONE * _slide * 1.15)
	draw_string_outline(font, Vector2(-100, 26), "VS", HORIZONTAL_ALIGNMENT_CENTER, 200, 76, 24, UITheme.INK)
	draw_string(font, Vector2(-100, 26), "VS", HORIZONTAL_ALIGNMENT_CENTER, 200, 76, UITheme.ACCENT)
	draw_set_transform(Vector2.ZERO)
