class_name UnitPanel
extends PanelContainer
## Ficha de una unidad: stats, cartas, vista previa de un pacto y vida en combate.

signal pressed(unit: UnitState)
## El puntero o el foco entró o salió de la ficha.
signal hovered(unit: UnitState, active: bool)

const WIDTH := 184.0

var unit: UnitState
var _content := VBoxContainer.new()
var _life_bar: ProgressBar
var _border := UITheme.INK
var _paper := UITheme.PAPER
## Su pieza está resaltada en el tablero.
var _linked := false
var _life := 1.0


func _init() -> void:
	custom_minimum_size = Vector2(WIDTH, 162)
	_content.add_theme_constant_override("separation", 1)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	mouse_entered.connect(func() -> void: _set_hover(true))
	mouse_exited.connect(func() -> void: _set_hover(false))
	focus_entered.connect(func() -> void:
		if Nav.uses_focus():
			AudioDirector.play("hover")
			_set_hover(true))
	focus_exited.connect(func() -> void: _set_hover(false))


## `detailed` escribe el nombre y el efecto de cada habilidad y desventaja.
## Con `pact` muestra los valores de antes y después de aplicarlo.
func show_unit(state: UnitState, pact: Pact = null, selected := false, detailed := false, replace_index := -1) -> void:
	unit = state
	var reason := pact.block_reason(unit) if pact != null else ""
	var blocked := not reason.is_empty()
	var previews := pact != null and not blocked
	UITheme.clear(_content)
	_life_bar = null
	var heading := UITheme.label(unit.species.display_name, 14, UITheme.CAPTAIN if unit.is_captain else UITheme.TEXT)
	heading.add_theme_font_override("font", UITheme.heading_font())
	heading.clip_text = true
	_content.add_child(heading)
	var reach := "a distancia" if unit.species.is_ranged() else "cuerpo a cuerpo"
	_content.add_child(UITheme.label(("Capitán, " if unit.is_captain else "Esbirro, ") + reach, 11, UITheme.MUTED))
	var after := unit.clone()
	if previews:
		pact.apply(after, maxi(replace_index, 0))
	for stat in Stats.COUNT:
		_content.add_child(StatRow.create(stat, unit.stats[stat], after.stats[stat]))
	if blocked:
		_content.add_child(UITheme.label(reason, 12, UITheme.BAD))
	elif previews:
		_add_preview(pact, after, replace_index)
	elif detailed:
		_add_details()
	else:
		_add_badges()
	modulate = Color(1, 1, 1, 0.55 if blocked else 1.0)
	_border = UITheme.ACCENT if selected else UITheme.INK
	_refresh_style(UITheme.PAPER.lightened(0.5) if selected else UITheme.PAPER)


## Cambia la ficha a modo combate, con barra de vida.
func start_combat() -> void:
	_life = 1.0
	_life_bar = ProgressBar.new()
	_life_bar.custom_minimum_size.y = 11
	_life_bar.show_percentage = false
	_life_bar.max_value = 1.0
	_life_bar.step = 0.001
	_life_bar.value = 1.0
	_life_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_life_bar.add_theme_stylebox_override("background", _bar_box(UITheme.PAPER_DARK))
	_life_bar.add_theme_stylebox_override("fill", _bar_box(Color(0.45, 0.82, 0.30)))
	_content.add_child(_life_bar)
	_content.move_child(_life_bar, 2)


func set_life(ratio: float) -> void:
	if _life_bar == null or is_equal_approx(ratio, _life):
		return
	var lost := _life - ratio
	_life = ratio
	_life_bar.create_tween().tween_property(_life_bar, "value", ratio, 0.18)
	_life_bar.add_theme_stylebox_override("fill", _bar_box(
		Color(0.45, 0.82, 0.30) if ratio > 0.5 else (Color(0.98, 0.72, 0.15) if ratio > 0.25 else Color(0.92, 0.27, 0.24))))
	if lost > 0.06 and not Settings.reduced_motion:
		pivot_offset = size / 2.0
		var tween := create_tween()
		tween.tween_property(self, "rotation", 0.035, 0.04)
		tween.tween_property(self, "rotation", -0.03, 0.05)
		tween.tween_property(self, "rotation", 0.0, 0.06)
	if ratio <= 0.0:
		create_tween().tween_property(self, "modulate", Color(0.6, 0.55, 0.65, 0.75), 0.4)
		_refresh_style(UITheme.PAPER_DARK)


func _bar_box(color: Color) -> StyleBoxFlat:
	var style := UITheme.box(color, UITheme.INK, 0)
	style.set_corner_radius_all(3)
	style.set_border_width_all(2)
	return style


func _effect_text(stat: int, after: UnitState) -> String:
	match stat:
		Stats.HP:
			return "Vida total: %d → %d" % [unit.max_hp(), after.max_hp()]
		Stats.ATTACK:
			return "Daño: %d → %d" % [roundi(unit.attack_damage()), roundi(after.attack_damage())]
		Stats.DEFENSE:
			return "Bloqueo: %d%% → %d%%" % [roundi(unit.damage_reduction() * 100), roundi(after.damage_reduction() * 100)]
		Stats.SPEED:
			return "Ataques/s: %.2f → %.2f" % [unit.attacks_per_second(), after.attacks_per_second()]
	return ""


## Qué cambia con cada mitad del pacto.
func _add_preview(pact: Pact, after: UnitState, replace_index: int) -> void:
	for card: Card in [pact.boon, pact.drawback]:
		var tone := CardView.tone(card)
		if card.kind == Card.Kind.ABILITY:
			_add_new_ability(card, after, replace_index)
		elif card.kind == Card.Kind.SPECIAL:
			_content.add_child(UITheme.label("+ " + card.title(), 12, tone))
		elif card.stat != Stats.ENERGY:
			_content.add_child(UITheme.label(_effect_text(card.stat, after), 12, tone))
		elif after.abilities.is_empty():
			_content.add_child(UITheme.label("Energía: sin habilidades, no cambia", 11, UITheme.MUTED))
		else:
			_content.add_child(UITheme.label("Cooldowns: −%d%% → −%d%%" % [roundi(unit.cooldown_reduction() * 100),
				roundi(after.cooldown_reduction() * 100)], 12, tone))


func _add_new_ability(card: Card, after: UnitState, replace_index: int) -> void:
	_add_cooldown_row(card.ref_id, "+ ", _seconds(after.ability_cooldown(card.ref_id)), UITheme.GOOD)
	if card.needs_replacement(unit):
		if replace_index < 0:
			_content.add_child(UITheme.label("Reemplaza una de las dos", 11, UITheme.MUTED))
		else:
			var lost := unit.abilities[replace_index]
			_add_cooldown_row(lost, "− ", _seconds(unit.ability_cooldown(lost)), UITheme.BAD)


func _add_cooldown_row(id: StringName, prefix: String, value: String, tone: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(IconView.badge(id, 17, false))
	var name_label := UITheme.label(prefix + GameData.ability(id).display_name, 11)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var number := UITheme.label(value, 12, tone)
	number.add_theme_font_override("font", UITheme.heading_font())
	row.add_child(number)
	_content.add_child(row)


static func _seconds(value: float) -> String:
	return ("%.1f" % value).replace(".", ",") + " s"


## Marca la ficha cuando se señala su pieza en el tablero.
func set_linked(active: bool) -> void:
	if _linked == active:
		return
	_linked = active
	_refresh_style(_paper)
	if _life_bar == null:
		UITheme.bounce_to(self, 1.03 if active else 1.0)


func _traits() -> Array:
	var out := []
	for id in unit.abilities:
		out.append([GameData.ability(id), false])
	for id in unit.drawbacks:
		out.append([GameData.drawback(id), true])
	return out


## Chapas con ayuda al pasar el puntero.
func _add_badges() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(row)
	var traits := _traits()
	var badge_size := 24.0 if traits.size() <= 5 else 19.0
	for entry: Array in traits:
		var badge := IconView.badge(entry[0].id, badge_size, entry[1])
		badge.tooltip_text = "%s\n%s" % [entry[0].display_name, entry[0].description]
		badge.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(badge)


func _add_details() -> void:
	for entry: Array in _traits():
		var color := UITheme.BAD if entry[1] else UITheme.GOOD
		_content.add_child(UITheme.label(entry[0].display_name, 12, color))
		var body := UITheme.label(entry[0].description, 11, UITheme.MUTED)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size.x = WIDTH - 20
		_content.add_child(body)


func _set_hover(active: bool) -> void:
	hovered.emit(unit, active)
	if _life_bar == null:
		UITheme.bounce_to(self, 1.03 if active or _linked else 1.0)


func _refresh_style(color: Color) -> void:
	_paper = color
	add_theme_stylebox_override("panel", UITheme.box(color, Nav.FOCUS_COLOR if _linked and _border == UITheme.INK else _border, 8, 4))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit(unit)
	elif event.is_action_pressed("ui_accept"):
		accept_event()
		pressed.emit(unit)
