class_name ResultScreen
extends Control
## Cierre de la partida con el equipo en escena.

signal again_requested
signal menu_requested

const SCROLL_SPEED := 420.0

var _board := BoardView.new()
var _again: Button
var _scroll: ScrollContainer
var _hints := HintBar.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func open(manager: MatchManager) -> void:
	add_to_group(Nav.GROUP)
	var team := manager.player()
	var won := team.placement == 1
	add_child(_board)
	_board.camera.cut_to(&"result")
	_board.show_lineup(team.units, team.color, 0.45, 1.72)
	add_child(UITheme.vignette())
	AudioDirector.set_mood(AudioDirector.Mood.CALM)
	AudioDirector.play("final_win" if won else "final_lose", 0.0, 1.0, 0.0)

	var header := VBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 0)
	add_child(header)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 18)
	var headline := "¡CAMPEÓN!" if won else ("¡Podio! %d.º de %d" if team.placement <= 3 else "Quedaste %d.º de %d") % [team.placement, manager.teams.size()]
	var title := UITheme.title(headline, 60, UITheme.ACCENT if team.placement <= 3 else Color.WHITE)
	header.add_child(title)
	header.add_child(UITheme.title("%d rondas  ·  %d ganadas  ·  %d de líquido robado  ·  semilla %d" % [
		manager.round_number, team.wins, team.fluid_stolen, manager.seed_value], 16))
	UITheme.slam.call_deferred(title, 2.2)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for unit in team.units:
		var panel := UnitPanel.new()
		panel.show_unit(unit)
		row.add_child(panel)
	add_child(row)
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 12)

	_add_history(team)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	_again = UITheme.button("Jugar de nuevo", again_requested.emit, 170, "ready")
	var menu := UITheme.button("Menú", menu_requested.emit, 170)
	buttons.add_child(_again)
	buttons.add_child(menu)
	add_child(buttons)
	buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	buttons.grow_vertical = Control.GROW_DIRECTION_BOTH
	buttons.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	Nav.trap([_again, menu])
	_hints.attach(self)
	nav_focus()
	_perform.call_deferred(won, team.placement <= 3)


func nav_focus() -> bool:
	Nav.focus(_again)
	return true


func _process(delta: float) -> void:
	_hints.set_hints([[&"ui_accept", "Elegir"], [&"game_cycle", "Tus pactos"]])
	var direction := Input.get_axis("game_prev", "game_next")
	if _scroll != null and direction != 0.0:
		_scroll.scroll_vertical += roundi(direction * SCROLL_SPEED * delta)


func _perform(won: bool, podium: bool) -> void:
	if won:
		_board.effects.confetti()
	await get_tree().create_timer(0.7).timeout
	for view in _board.views:
		# Pudo salir de la pantalla durante la espera.
		if not is_inside_tree():
			return
		if podium:
			view.celebrate()
			await get_tree().create_timer(0.12).timeout
		else:
			view.slump()


func _add_history(team: TeamState) -> void:
	var panel := PanelContainer.new()
	add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var heading := UITheme.label("Tus pactos", 15)
	heading.add_theme_font_override("font", UITheme.heading_font())
	column.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(205, 230)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_scroll = scroll
	var history := UITheme.label("\n".join(team.card_log), 11)
	history.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	history.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(history)
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	panel.position.y -= 20
