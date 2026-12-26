class_name RoundBanner
extends Control
## Presentación de la ronda, con un color por equipo que entra. Un clic la salta.

signal done

var _title := ""
var _subtitle := ""
var _colors: Array[Color] = []
var _slide := 0.0
var _tween: Tween


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	hide()


func open(title: String, subtitle: String, colors: Array[Color]) -> void:
	_title = title
	_subtitle = subtitle
	_colors = colors
	_slide = 1.0 if Settings.reduced_motion else 0.0
	show()
	AudioDirector.play("whoosh")
	_tween = create_tween()
	_tween.tween_property(self, "_slide", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(0.9)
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
	var font := UITheme.heading_font()
	var left := -(1.0 - _slide) * (size.x + 120.0)
	var top := middle.y - 70.0
	var band := PackedVector2Array([Vector2(left, top), Vector2(left + size.x + 40, top), Vector2(left + size.x - 10, top + 140), Vector2(left, top + 140)])
	draw_colored_polygon(band, UITheme.INK)
	var width := (size.x + 20.0) / _colors.size()
	for i in _colors.size():
		for y: float in [top + 8.0, top + 116.0]:
			draw_rect(Rect2(left + i * width, y, width - 4.0, 16.0), _colors[i])
	draw_string(font, Vector2(left, middle.y + 14), _title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 58, UITheme.ACCENT)
	draw_string(font, Vector2(left, middle.y + 40), _subtitle, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Color.WHITE)
