class_name PactView
extends Button
## Un pacto para elegir: arriba lo que se gana, abajo lo que se paga.

const PACT_SIZE := Vector2(262, 336)
const BAND := 24.0
const HALF := (PACT_SIZE.y - BAND) / 2.0

var pact: Pact
var selected := false:
	set(value):
		selected = value
		queue_redraw()
var _spin := 0.0


func _init(shown: Pact) -> void:
	pact = shown
	custom_minimum_size = PACT_SIZE
	size = PACT_SIZE
	pivot_offset = PACT_SIZE / 2.0
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(_raise)
	mouse_exited.connect(_lower)
	focus_entered.connect(func() -> void:
		if Nav.uses_focus():
			_raise())
	focus_exited.connect(_lower)
	pressed.connect(func() -> void: AudioDirector.play("card_pick_%d" % pact.rarity()))
	_add_text(pact.boon, BAND)
	_add_text(pact.drawback, BAND + HALF)


## Se reparte girando desde el canto. Se puede pulsar durante la animación.
func deal(delay: float) -> void:
	if Settings.reduced_motion:
		return
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func() -> void:
		modulate.a = 1.0
		scale = Vector2(0.05, 1.1)
		AudioDirector.play("card_deal"))
	tween.tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _raise() -> void:
	z_index = 1
	AudioDirector.play("hover")
	UITheme.bounce_to(self, 1.05)


func _lower() -> void:
	z_index = 0
	UITheme.bounce_to(self, 1.0)


func _process(delta: float) -> void:
	_spin += delta * (0.5 if pact.rarity() == Card.Rarity.EPIC else 0.2)
	queue_redraw()


func _add_text(card: Card, top: float) -> void:
	var column := VBoxContainer.new()
	column.position = Vector2(94, top + 6)
	column.size = Vector2(PACT_SIZE.x - 106, HALF - 12)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 1)
	add_child(column)
	var tone := CardView.tone(card)
	column.add_child(UITheme.label("Pagas" if card.is_drawback() else "Ganas", 11, UITheme.MUTED))
	var heading := UITheme.label(card.title(), 18, tone)
	heading.add_theme_font_override("font", UITheme.heading_font())
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_constant_override("line_spacing", -5)
	column.add_child(heading)
	var body := UITheme.label(card.description(), 12, UITheme.TEXT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_constant_override("line_spacing", -2)
	column.add_child(body)


func _draw() -> void:
	var rarity := UITheme.RARITY[pact.rarity()]
	var area := Rect2(Vector2.ZERO, PACT_SIZE)
	if pact.rarity() == Card.Rarity.EPIC:
		draw_style_box(UITheme.box(Color(rarity, 0.3 + 0.2 * sin(_spin * 9.0)), Color.TRANSPARENT), area.grow(6.0))
	draw_style_box(UITheme.box(UITheme.PAPER, UITheme.INK, 0, 5), area)
	draw_rect(Rect2(5, 5, PACT_SIZE.x - 10, BAND - 5), rarity)
	draw_string(UITheme.heading_font(), Vector2(0, 19), Card.RARITY_NAMES[pact.rarity()].to_upper(),
		HORIZONTAL_ALIGNMENT_CENTER, PACT_SIZE.x, 12, Color.WHITE)
	_draw_half(pact.boon, 0)
	_draw_half(pact.drawback, 1)
	draw_line(Vector2(4, BAND + HALF), Vector2(PACT_SIZE.x - 4, BAND + HALF), UITheme.INK, 3.0)
	if selected:
		draw_rect(area.grow(-3.0), UITheme.ACCENT, false, 7.0)


func _draw_half(card: Card, half: int) -> void:
	var box := Rect2(5, BAND + HALF * half + 1, PACT_SIZE.x - 10, HALF - (6 if half == 1 else 2))
	draw_rect(box, CardView.tone(card).lightened(0.78))
	CardView.draw_emblem(self, card, Vector2(50, box.get_center().y), _spin)
