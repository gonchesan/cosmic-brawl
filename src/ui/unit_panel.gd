class_name UnitPanel
extends PanelContainer
## Ficha de una unidad: nivel, stats, cartas, vista previa de un pacto y vida en combate.

signal pressed(unit: UnitState)
## El puntero o el foco entró o salió de la ficha.
signal hovered(unit: UnitState, active: bool)

const WIDTH := 184.0

## Avance hacia el próximo nivel.
class XpBar:
	extends Control
	var _ratio := 0.0

	func _init(ratio: float) -> void:
		_ratio = ratio
		custom_minimum_size.y = 7
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(0, 1, size.x, 4), UITheme.PAPER_DARK)
		draw_rect(Rect2(0, 1, size.x * clampf(_ratio, 0.0, 1.0), 4), UITheme.CAPTAIN)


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
func show_unit(state: UnitState, pact: Pact = null, detailed := false, replace_index := -1) -> void:
	unit = state
	UITheme.clear(_content)
	custom_minimum_size.y = 162
	_life_bar = null
	_content.add_child(_heading())
	var reach := "a distancia" if unit.species.is_ranged() else "cuerpo a cuerpo"
	_content.add_child(UITheme.label(("Capitán, " if unit.is_captain else "Esbirro, ") + reach, 11, UITheme.MUTED))
	_content.add_child(XpBar.new(unit.xp / GameData.balance.xp_needed(unit.level)))
	var after := unit.clone()
	if pact != null:
		pact.apply(after, maxi(replace_index, 0))
	for stat in Stats.COUNT:
		_content.add_child(StatRow.create(stat, unit.stats[stat], after.stats[stat]))
	if pact != null:
		for card: Card in [pact.boon, pact.drawback]:
			if card.stat >= 0:
				_content.add_child(UITheme.label(_effect_text(card.stat, after), 12, UITheme.BAD if card.is_drawback() else UITheme.GOOD))
		if pact.boon.kind == Card.Kind.ABILITY:
			_add_new_ability(pact.boon, after, replace_index)
		elif Stats.ENERGY in [pact.boon.stat, pact.drawback.stat]:
			_add_cooldowns(after)
		if pact.drawback.kind == Card.Kind.SPECIAL:
			_content.add_child(UITheme.label("+ " + pact.drawback.title(), 12, UITheme.BAD))
	elif detailed:
		_add_details()
	else:
		_add_trait()
		_add_badges()
	_border = UITheme.ACCENT if pact != null else UITheme.INK
	_refresh_style(UITheme.PAPER.lightened(0.5) if pact != null else UITheme.PAPER)


func _heading() -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var heading := UITheme.label(unit.species.display_name, 14, UITheme.CAPTAIN if unit.is_captain else UITheme.TEXT)
	heading.add_theme_font_override("font", UITheme.heading_font())
	heading.clip_text = true
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(heading)
	var level := UITheme.label("Nv %d" % unit.level, 13, UITheme.MUTED)
	level.add_theme_font_override("font", UITheme.heading_font())
	row.add_child(level)
	return row


## Cambia la ficha a modo combate: nombre, vida y chapas.
func start_combat() -> void:
	_life = 1.0
	UITheme.clear(_content)
	custom_minimum_size.y = 0
	_content.add_child(_heading())
	_add_badges()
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
	_content.move_child(_life_bar, 1)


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
	elif lost < 0.0 and modulate != Color.WHITE:
		# Volvió un clon.
		create_tween().tween_property(self, "modulate", Color.WHITE, 0.3)
		_refresh_style(UITheme.PAPER)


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
			return "Daño evitado: %d%% → %d%%" % [roundi(unit.damage_reduction() * 100), roundi(after.damage_reduction() * 100)]
		Stats.ENERGY:
			return "Cooldowns: −%d%% → −%d%%" % [roundi(unit.cooldown_reduction() * 100), roundi(after.cooldown_reduction() * 100)]
		Stats.SPEED:
			return "Ataques/s: %.2f → %.2f" % [unit.attacks_per_second(), after.attacks_per_second()]
	return ""


func _add_new_ability(card: Card, after: UnitState, replace_index: int) -> void:
	_add_cooldown_row(card.ref_id, "+ ", _seconds(after.ability_cooldown(card.ref_id)), UITheme.GOOD)
	if card.needs_replacement(unit):
		if replace_index < 0:
			_content.add_child(UITheme.label("Reemplaza una de las dos", 11, UITheme.MUTED))
		else:
			var lost := unit.abilities[replace_index]
			_add_cooldown_row(lost, "− ", _seconds(unit.ability_cooldown(lost)), UITheme.BAD)


## Segundos reales de cada habilidad antes y después de la carta.
func _add_cooldowns(after: UnitState) -> void:
	for id in after.abilities:
		var before := unit.ability_cooldown(id)
		var now := after.ability_cooldown(id)
		_add_cooldown_row(id, "", "%s→%s" % [_seconds(before, ""), _seconds(now)], UITheme.BAD if now > before else UITheme.GOOD)


## El rasgo de la especie, en una línea o dos.
func _add_trait() -> void:
	var label := UITheme.label(unit.species.trait_text, 11, UITheme.CAPTAIN if unit.is_captain else UITheme.TEXT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = WIDTH - 20
	label.add_theme_constant_override("line_spacing", -2)
	_content.add_child(label)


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


static func _seconds(value: float, suffix := " s") -> String:
	return ("%.1f" % value).replace(".", ",") + suffix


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
	if not unit.banner.is_empty():
		out.append([GameData.banner(unit.banner), false])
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
		if entry[0] is BannerData:
			badge.background = entry[0].color.darkened(0.15)
		badge.tooltip_text = "%s\n%s" % [entry[0].display_name, entry[0].description]
		badge.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(badge)


func _add_details() -> void:
	_add_trait()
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
