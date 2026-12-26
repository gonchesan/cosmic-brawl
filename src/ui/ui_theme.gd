class_name UITheme
## Estilo cómic: papel crema, bordes de tinta y sombra dura.

const INK := Color(0.11, 0.07, 0.15)
const PAPER := Color(1.0, 0.96, 0.86)
const PAPER_DARK := Color(0.91, 0.84, 0.71)
const TEXT := INK
const MUTED := Color(0.42, 0.36, 0.40)
const GOOD := Color(0.13, 0.55, 0.25)
const BAD := Color(0.80, 0.18, 0.20)
const ACCENT := Color(1.0, 0.78, 0.16)
const CAPTAIN := Color(0.68, 0.38, 0.0)
const RARITY: Array[Color] = [Color(0.47, 0.56, 0.55), Color(0.16, 0.50, 0.92), Color(0.65, 0.24, 0.90)]

static var _heading: FontVariation


static func heading_font() -> Font:
	if _heading == null:
		_heading = FontVariation.new()
		_heading.base_font = ThemeDB.fallback_font
		_heading.variation_embolden = 0.9
		_heading.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.12, 1), Vector2.ZERO)
	return _heading


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 14
	theme.set_color("font_color", "Label", TEXT)
	theme.set_stylebox("panel", "PanelContainer", box(PAPER))
	theme.set_stylebox("panel", "TooltipPanel", box(PAPER, INK, 8))
	theme.set_color("font_color", "TooltipLabel", TEXT)
	theme.set_stylebox("normal", "Button", _button_box(ACCENT))
	theme.set_stylebox("hover", "Button", _button_box(ACCENT.lightened(0.3)))
	theme.set_stylebox("pressed", "Button", _button_box(ACCENT.darkened(0.15), 0))
	theme.set_stylebox("disabled", "Button", _button_box(Color(0.72, 0.68, 0.66), 0))
	# El foco lo dibuja Nav.FocusRing.
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_stylebox("focus", "LineEdit", StyleBoxEmpty.new())
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state, "Button", INK)
		theme.set_color(state, "CheckButton", INK)
	theme.set_color("font_hover_pressed_color", "Button", INK)
	theme.set_color("font_hover_pressed_color", "CheckButton", INK)
	theme.set_color("font_disabled_color", "Button", Color(0.38, 0.34, 0.38))
	theme.set_font("font", "Button", heading_font())
	theme.set_font_size("font_size", "Button", 16)
	theme.set_stylebox("normal", "LineEdit", box(PAPER, INK, 8))
	theme.set_color("font_color", "LineEdit", INK)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	theme.set_color("caret_color", "LineEdit", INK)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		theme.set_stylebox(state, "CheckButton", StyleBoxEmpty.new())
	return theme


static func box(color: Color, border := INK, margin := 10, shadow := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(9)
	style.set_content_margin_all(margin)
	if border.a > 0.0:
		style.border_color = border
		style.set_border_width_all(3)
	if shadow > 0:
		style.shadow_color = Color(INK, 0.55)
		style.shadow_size = 1
		style.shadow_offset = Vector2(shadow, shadow)
	return style


static func _button_box(color: Color, shadow := 4) -> StyleBoxFlat:
	var style := box(color, INK, 8, shadow)
	style.content_margin_left = 14
	style.content_margin_right = 14
	return style


static func label(text: String, size := 14, color := TEXT, centered := false) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return node


## Título legible sobre el escenario 3D: relleno claro con borde de tinta.
static func title(text: String, size: int, color := Color.WHITE) -> Label:
	var node := label(text, size, color, true)
	node.add_theme_font_override("font", heading_font())
	node.add_theme_color_override("font_outline_color", INK)
	node.add_theme_constant_override("outline_size", maxi(roundi(size * 0.4), 9))
	return node


static func button(text: String, action: Callable, width := 0.0, sound := "click") -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size = Vector2(width, 42)
	add_feedback(node, sound)
	node.pressed.connect(action)
	return node


## Respuesta común: crece al pasar el puntero y rebota al pulsar.
static func add_feedback(node: BaseButton, sound: String, hover_scale := 1.04) -> void:
	var highlight := func() -> void:
		if not node.disabled:
			AudioDirector.play("hover")
			bounce_to(node, hover_scale)
	node.mouse_entered.connect(highlight)
	node.focus_entered.connect(func() -> void:
		if Nav.uses_focus():
			highlight.call())
	node.mouse_exited.connect(func() -> void: bounce_to(node, 1.0))
	node.focus_exited.connect(func() -> void: bounce_to(node, 1.0))
	node.pressed.connect(func() -> void:
		if not sound.is_empty():
			AudioDirector.play(sound)
		node.pivot_offset = node.size / 2.0
		node.scale = Vector2.ONE * 0.9
		bounce_to(node, 1.0))


static func bounce_to(node: Control, goal: float, seconds := 0.18) -> void:
	if not node.is_inside_tree():
		return
	node.pivot_offset = node.size / 2.0
	node.create_tween().tween_property(node, "scale", Vector2.ONE * goal, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Entrada de golpe para títulos y carteles.
static func slam(node: Control, from := 1.8) -> void:
	node.pivot_offset = node.size / 2.0
	node.scale = Vector2.ONE * (1.0 if Settings.reduced_motion else from)
	node.modulate.a = 0.0
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "modulate:a", 1.0, 0.1)


static func vignette() -> ColorRect:
	var node := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/vignette.gdshader")
	node.material = mat
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.set_anchors_preset(Control.PRESET_FULL_RECT)
	return node


static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
