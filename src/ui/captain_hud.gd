class_name CaptainHud
extends Control
## Botones del capitán: ataque y habilidades, con su cooldown y la tecla del dispositivo en uso.

const ATTACK_AT := Vector2(112, 124)
const ABILITY_AT: Array[Vector2] = [Vector2(36, 104), Vector2(92, 38)]

var _sim: CombatSim
var _glyphs: Array[Control] = []
var _was_ready: Array[bool] = [true, true]
var _pop: Array[float] = [0.0, 0.0]


func _init() -> void:
	custom_minimum_size = Vector2(160, 184)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func _ready() -> void:
	Nav.instance.device_changed.connect(_build_glyphs)


func open(sim: CombatSim) -> void:
	_sim = sim
	_was_ready = [false, false]
	_build_glyphs()
	show()


func _process(delta: float) -> void:
	if not visible or _sim == null:
		return
	for i in _sim.captain.abilities.size():
		var is_ready := _sim.captain.abilities[i].remaining <= 0.0
		if is_ready and not _was_ready[i]:
			_pop[i] = 1.0
			AudioDirector.play("card_pick_1", -10.0, 1.4)
		_was_ready[i] = is_ready
		_pop[i] = maxf(_pop[i] - delta * 3.0, 0.0)
	queue_redraw()


func _build_glyphs() -> void:
	for glyph in _glyphs:
		glyph.queue_free()
	_glyphs.clear()
	if _sim == null:
		return
	_add_glyph(&"fight_attack", ATTACK_AT + Vector2(0, 44))
	for i in _sim.captain.abilities.size():
		_add_glyph(CaptainControl.ABILITIES[i], ABILITY_AT[i] + Vector2(0, 32))


func _add_glyph(action: StringName, at: Vector2) -> void:
	var glyph := HintBar.Glyph.new(action)
	add_child(glyph)
	glyph.size = glyph.custom_minimum_size
	glyph.position = at - glyph.size / 2.0
	_glyphs.append(glyph)


func _draw() -> void:
	if _sim == null:
		return
	var f := _sim.captain
	_draw_button(ATTACK_AT, 38.0, &"attack", Color(0.96, 0.55, 0.15), 1.0 - clampf(f.attack_timer / f.attack_interval, 0.0, 1.0), "")
	for i in f.abilities.size():
		var ability := f.abilities[i]
		var seconds := ceilf(ability.remaining / CombatSim.TICKS_PER_SECOND)
		_draw_button(ABILITY_AT[i], 28.0 + 6.0 * _pop[i], ability.data.id, ability.data.color,
			1.0 - clampf(ability.remaining / ability.cooldown, 0.0, 1.0), str(int(seconds)) if seconds > 0.0 else "")


func _draw_button(center: Vector2, radius: float, icon: StringName, color: Color, progress: float, text: String) -> void:
	var is_ready := progress >= 1.0
	draw_circle(center, radius, UITheme.INK, true, -1.0, true)
	draw_circle(center, radius - 4.0, color.darkened(0.15) if is_ready else Color(0.34, 0.31, 0.38), true, -1.0, true)
	draw_arc(center, radius - 6.0, -PI / 2.0, -PI / 2.0 + TAU * progress, 40, color.lightened(0.35), 5.0, true)
	var half := radius * 0.42
	IconView.draw_icon(self, icon, Rect2(center - Vector2(half, half), Vector2(half, half) * 2.0), Color.WHITE if is_ready else Color(1, 1, 1, 0.35))
	if not text.is_empty():
		draw_string_outline(UITheme.heading_font(), center + Vector2(-radius, 8), text, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, 22, 8, UITheme.INK)
		draw_string(UITheme.heading_font(), center + Vector2(-radius, 8), text, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, 22, Color.WHITE)
