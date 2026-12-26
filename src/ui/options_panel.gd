class_name OptionsPanel
extends PanelContainer

signal closed

var _focusable: Array = []


func _init() -> void:
	custom_minimum_size.x = 420
	add_theme_stylebox_override("panel", UITheme.box(UITheme.PAPER, UITheme.INK, 22, 6))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	add_child(column)
	var heading := UITheme.label("Opciones", 28, UITheme.TEXT, true)
	heading.add_theme_font_override("font", UITheme.heading_font())
	column.add_child(heading)
	_add_slider(column, "Música", Settings.music_volume, func(value: float) -> void: Settings.music_volume = value)
	_add_slider(column, "Efectos", Settings.sfx_volume, func(value: float) -> void:
		Settings.sfx_volume = value
		AudioDirector.play("click"))
	_add_toggle(column, "Reducir movimiento", "Quita sacudidas, cámara lenta y destellos.", Settings.reduced_motion,
		func(active: bool) -> void: Settings.reduced_motion = active)
	_add_toggle(column, "Vibración del mando", "", Settings.vibration, func(active: bool) -> void:
		Settings.vibration = active
		Nav.rumble(0.6))
	_add_toggle(column, "Pantalla completa", "", Settings.fullscreen,
		func(active: bool) -> void: Settings.fullscreen = active)
	var back := UITheme.button("Volver", closed.emit)
	column.add_child(back)
	_focusable.append(back)


func _ready() -> void:
	# Los controles deslizantes usan izquierda y derecha para cambiar el valor.
	Nav.trap(_focusable)
	nav_focus()


func nav_focus() -> bool:
	Nav.focus(_focusable[0])
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()


func _add_slider(column: VBoxContainer, text: String, value: float, change: Callable) -> void:
	var row := HBoxContainer.new()
	var name_label := UITheme.label(text, 16)
	name_label.custom_minimum_size.x = 110
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := UITheme.box(UITheme.PAPER_DARK, UITheme.INK, 5)
	slider.add_theme_stylebox_override("slider", track)
	for state: String in ["grabber_area", "grabber_area_highlight"]:
		slider.add_theme_stylebox_override(state, UITheme.box(UITheme.ACCENT, UITheme.INK, 5))
	var knob := _knob()
	for state: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		slider.add_theme_icon_override(state, knob)
	slider.value_changed.connect(func(new_value: float) -> void:
		change.call(new_value)
		_commit())
	row.add_child(slider)
	_focusable.append(slider)
	column.add_child(row)


func _add_toggle(column: VBoxContainer, text: String, hint: String, value: bool, change: Callable) -> void:
	var toggle := CheckButton.new()
	toggle.text = text
	toggle.button_pressed = value
	toggle.add_theme_font_size_override("font_size", 16)
	toggle.toggled.connect(func(active: bool) -> void:
		change.call(active)
		AudioDirector.play("click")
		_commit())
	column.add_child(toggle)
	_focusable.append(toggle)
	if not hint.is_empty():
		column.add_child(UITheme.label(hint, 12, UITheme.MUTED))


## Perilla redonda con borde de tinta, dibujada por código.
func _knob() -> Texture2D:
	var image := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 24:
			var distance := Vector2(x - 11.5, y - 11.5).length()
			var color := Color.WHITE if distance < 8.0 else UITheme.INK
			image.set_pixel(x, y, Color(color, clampf(11.5 - distance, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


func _commit() -> void:
	Settings.apply()
	Settings.save_file()
