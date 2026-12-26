class_name FightHud
extends Control
## Mando del combate: Favor del Emperador y órdenes. El líquido está en LifeTable.

const GAUGE := Rect2(14, 14, 206, 52)
const BUTTON := 58.0
const ORDER_ICONS: Array[StringName] = [&"regroup", &"advance", &"defend"]
const ORDER_NAMES: Array[String] = ["Reagruparse", "Avanzar", "Defender"]
const FLUID := Color(0.25, 0.85, 0.72)

var _sim: CombatSim
var _control: CaptainControl
var _buttons: Array[Control] = []
var _shown_favor := 0.0


## Botón redondo con su tecla. También se puede pulsar con el mouse.
class RoundButton:
	extends Control
	var icon: StringName
	var caption := ""
	var color := Color.WHITE
	var progress := 1.0
	var active := true
	var on_press := Callable()

	func _init() -> void:
		custom_minimum_size = Vector2(BUTTON + 18, BUTTON + 44)
		size = custom_minimum_size

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			on_press.call()

	func _draw() -> void:
		var center := Vector2(size.x / 2.0, BUTTON / 2.0)
		var radius := BUTTON / 2.0
		var is_ready := progress >= 1.0 and active
		draw_circle(center, radius, UITheme.INK, true, -1.0, true)
		draw_circle(center, radius - 4.0, color if is_ready else Color(0.34, 0.31, 0.38), true, -1.0, true)
		if progress < 1.0:
			draw_arc(center, radius - 6.0, -PI / 2.0, -PI / 2.0 + TAU * progress, 40, color.lightened(0.3), 5.0, true)
		IconView.draw_icon(self, icon, Rect2(center - Vector2(13, 13), Vector2(26, 26)), Color.WHITE if is_ready else Color(1, 1, 1, 0.4))
		var at := Vector2(0, BUTTON + 14)
		draw_string_outline(UITheme.heading_font(), at, caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, 7, UITheme.INK)
		draw_string(UITheme.heading_font(), at, caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color.WHITE)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func _ready() -> void:
	Nav.instance.device_changed.connect(_build)


func open(sim: CombatSim, control: CaptainControl) -> void:
	_sim = sim
	_control = control
	_shown_favor = sim.sides[0].favor
	_build()
	show()


func _build() -> void:
	if _sim == null:
		return
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
	for i in 3:
		var button := RoundButton.new()
		button.icon = ORDER_ICONS[i]
		button.caption = ORDER_NAMES[i]
		button.color = [Color(0.25, 0.55, 0.92), Color(0.93, 0.42, 0.18), Color(0.50, 0.42, 0.85)][i]
		button.on_press = func() -> void: _control.ask(i + 1 as CaptainInput.Order)
		add_child(button)
		# A la derecha, por encima de las fichas de las unidades.
		button.position = Vector2(size.x - 248 + i * 80, size.y - 200)
		var glyph := HintBar.Glyph.new(CaptainControl.ORDERS[i])
		button.add_child(glyph)
		glyph.size = glyph.custom_minimum_size
		glyph.position = Vector2((button.size.x - glyph.size.x) / 2.0, BUTTON + 19)
		_buttons.append(button)


func _process(delta: float) -> void:
	if not visible or _sim == null:
		return
	var side := _sim.sides[0]
	_shown_favor = lerpf(_shown_favor, side.favor, 1.0 - exp(-8.0 * delta))
	var wait := float(side.order_ready - _sim.tick) / (GameData.balance.order_cooldown * CombatSim.TICKS_PER_SECOND)
	for i in _buttons.size():
		var button: RoundButton = _buttons[i]
		button.progress = clampf(1.0 - wait, 0.0, 1.0)
		button.active = side.captain.alive()
		# Si no vuelve, ese lugar es para la velocidad y para saltar.
		button.visible = side.captain.alive() or side.captain.respawn_tick > 0
		button.queue_redraw()
	queue_redraw()


func _draw() -> void:
	if _sim == null:
		return
	var b := GameData.balance
	var side := _sim.sides[0]
	draw_style_box(UITheme.box(UITheme.PAPER, UITheme.INK, 0, 4), GAUGE)
	_draw_bar(GAUGE.position.y + 9, &"energy", "Favor del Emperador", "%d%%" % int(_shown_favor), _shown_favor / b.favor_full, UITheme.ACCENT)


func _draw_bar(y: float, icon: StringName, text: String, value: String, ratio: float, color: Color) -> void:
	var x := GAUGE.position.x
	IconView.draw_icon(self, icon, Rect2(x + 10, y + 3, 20, 20), color.darkened(0.25))
	draw_string(UITheme.heading_font(), Vector2(x + 38, y + 11), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.INK)
	draw_string(UITheme.heading_font(), Vector2(x, y + 11), value, HORIZONTAL_ALIGNMENT_RIGHT, GAUGE.size.x - 12, 13, UITheme.INK)
	var bar := Rect2(x + 38, y + 17, GAUGE.size.x - 50, 9)
	draw_rect(bar.grow(1.5), UITheme.INK)
	draw_rect(bar, UITheme.PAPER_DARK)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(ratio, 0.0, 1.0), bar.size.y)), color)
