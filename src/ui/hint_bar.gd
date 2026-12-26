class_name HintBar
extends VBoxContainer
## Ayuda de controles según el dispositivo en uso. Con mouse no se muestra.

const KEYS := {
	&"move": "WASD", &"ui_accept": "Enter", &"game_back": "Borrar", &"game_pause": "Esc",
	&"game_action": "R", &"game_peek": "V", &"game_cycle": "Q E",
	&"fight_attack": "Espacio", &"fight_ability_1": "Q", &"fight_ability_2": "E"}
const PAD := {
	&"move": "stick", &"ui_accept": "south", &"game_back": "east", &"game_pause": "menu",
	&"game_action": "west", &"game_peek": "north", &"game_cycle": "LB RB",
	&"fight_attack": "west", &"fight_ability_1": "north", &"fight_ability_2": "east"}
const COLORS := {
	"south": Color(0.40, 0.80, 0.35), "east": Color(0.95, 0.35, 0.32),
	"west": Color(0.30, 0.60, 0.98), "north": Color(1.0, 0.78, 0.20)}
const XBOX := {"south": "A", "east": "B", "west": "X", "north": "Y"}
const NINTENDO := {"south": "B", "east": "A", "west": "Y", "north": "X"}

var _shown: Array = []


## Dibujo de una tecla o de un botón de mando.
class Glyph:
	extends Control
	var action: StringName
	var _pad := false
	var _text := ""

	func _init(shown_action: StringName) -> void:
		action = shown_action
		_pad = Nav.device == Nav.Device.GAMEPAD
		_text = PAD[action] if _pad else KEYS[action]
		var round_button := _pad and not _text.contains(" ")
		custom_minimum_size = Vector2(24.0 if round_button else 14.0 + 8.6 * _text.length(), 24)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var center := size / 2.0
		if not COLORS.has(_text) or not _pad:
			draw_style_box(UITheme.box(UITheme.PAPER, UITheme.INK, 0), Rect2(Vector2.ZERO, size))
			match _text:
				"menu":
					for y: float in [-4.0, 0.0, 4.0]:
						draw_line(center + Vector2(-5, y), center + Vector2(5, y), UITheme.INK, 2.0)
				"stick":
					draw_circle(center, 7.0, UITheme.INK, false, 2.0, true)
					draw_circle(center, 3.5, UITheme.INK, true, -1.0, true)
				_:
					_write(_text, center, UITheme.INK)
			return
		draw_circle(center, 12, UITheme.INK, true, -1.0, true)
		draw_circle(center, 9.5, COLORS[_text], true, -1.0, true)
		var pad_name := Input.get_joy_name(Nav.joypad).to_lower()
		if ["playstation", "ps3", "ps4", "ps5", "dualsense", "dualshock", "sony"].any(func(n: String) -> bool: return pad_name.contains(n)):
			_draw_playstation(center)
		else:
			var names: Dictionary = NINTENDO if pad_name.contains("nintendo") or pad_name.contains("switch") else XBOX
			_write(names[_text], center, UITheme.INK)

	func _write(text: String, center: Vector2, color: Color) -> void:
		draw_string(UITheme.heading_font(), Vector2(0, center.y + 5), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, color)

	func _draw_playstation(center: Vector2) -> void:
		match _text:
			"south":
				draw_line(center - Vector2(4, 4), center + Vector2(4, 4), UITheme.INK, 2.0, true)
				draw_line(center + Vector2(-4, 4), center + Vector2(4, -4), UITheme.INK, 2.0, true)
			"east":
				draw_circle(center, 4.5, UITheme.INK, false, 2.0, true)
			"west":
				draw_rect(Rect2(center - Vector2(4, 4), Vector2(8, 8)), UITheme.INK, false, 2.0)
			"north":
				draw_polyline(PackedVector2Array([center + Vector2(0, -5), center + Vector2(5, 4), center + Vector2(-5, 4), center + Vector2(0, -5)]), UITheme.INK, 2.0, true)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 3)


## Se puede llamar en cada cuadro: solo se rehace si algo cambió. `hints`: [[acción, texto], ...].
## `with_mouse` las muestra también con mouse, donde el teclado hace falta igual.
func set_hints(hints: Array, with_mouse := false) -> void:
	var wanted := [Nav.device == Nav.Device.GAMEPAD, hints] if with_mouse or Nav.uses_focus() else []
	if wanted == _shown:
		return
	_shown = wanted
	UITheme.clear(self)
	if wanted.is_empty():
		return
	for hint: Array in hints:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(Glyph.new(hint[0]))
		var text := UITheme.title(hint[1], 13)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(text)
		add_child(row)


## Esquina inferior izquierda de cualquier pantalla.
func attach(screen: Control) -> void:
	screen.add_child(self)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 12)
