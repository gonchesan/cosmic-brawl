class_name MatchScreen
extends Control
## Conduce las fases de la partida del jugador sobre MatchManager.

signal finished
signal quit_requested

var manager: MatchManager
var _phase := UITheme.title("", 28, UITheme.ACCENT)
var _hint := UITheme.title("", 15)
var _life_table := LifeTable.new()
var _detail := UnitPanel.new()
var _detail_title := UITheme.title("", 14)
var _units_row := HBoxContainer.new()
var _cards := CardPanel.new()
var _choice := UnitChoicePanel.new()
var _combat := CombatView.new()
var _versus := VersusBanner.new()
var _timer := PhaseTimer.new()
var _hovered: UnitState
var _pause := PauseMenu.new()
var _vignette := UITheme.vignette()
var _action: Button
var _speed: Button
var _pause_button: Button
var _hints := HintBar.new()
var _outcome := VBoxContainer.new()
var _outcome_title := UITheme.title("", 64)
var _outcome_text := UITheme.title("", 22)

@onready var _board: BoardView = $Board


func _ready() -> void:
	_build_interface()
	_board.unit_pressed.connect(_on_unit_pressed)
	_board.formation_changed.connect(func() -> void: _detail.hide())
	add_to_group(Nav.GROUP)
	Nav.instance.device_changed.connect(_on_device_changed)
	_board.cursor_moved.connect(_on_cursor_moved)
	_board.cursor_left_board.connect(func() -> void:
		_board.stop_cursor()
		_detail.get_parent().hide()
		Nav.focus(_action))
	_cards.unit_focus_requested.connect(_focus_units)
	_cards.peek_changed.connect(func(active: bool) -> void:
		_detail.get_parent().hide()
		if active and Nav.uses_focus():
			get_viewport().gui_release_focus()
			_board.start_cursor()
		else:
			_board.stop_cursor())
	_choice.highlighted.connect(func(index: int) -> void: _board.views[index].celebrate())
	_pause.closed.connect(nav_focus)
	_cards.selection_changed.connect(_refresh_units)
	_combat.unit_hurt.connect(_on_unit_hurt)
	_combat.fury_started.connect(_on_fury)
	_timer.timeout.connect(_on_timeout)
	_board.unit_hovered.connect(func(unit: UnitState) -> void:
		_hovered = unit
		_refresh_highlight())
	_combat.knocked_out.connect(func() -> void: _shout("¡K.O.!", UITheme.ACCENT, 110))
	_run()


func _unhandled_input(event: InputEvent) -> void:
	var used := true
	if event.is_action_pressed("game_pause"):
		_pause.open()
	elif event.is_action_pressed("game_back"):
		used = _board.cancel_carry() or (_cards.visible and _cards.step_back())
	elif event.is_action_pressed("game_peek") and _cards.visible:
		_cards.toggle_peek()
	elif event.is_action_pressed("game_action"):
		used = _press_main_action()
	elif event.is_action_pressed("game_prev") or event.is_action_pressed("game_next"):
		_board.cycle_unit(1 if event.is_action("game_next") else -1)
	elif event is InputEventKey and event.pressed and not event.echo:
		used = _press_number(event.physical_keycode - KEY_1)
	else:
		used = false
	if used:
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_hints.set_hints(_current_hints())
	# Junto al título, más allá del texto más ancho de los dos.
	var text_width := maxf(_phase.get_minimum_size().x, _hint.get_minimum_size().x)
	_timer.position = Vector2(size.x / 2.0 + text_width / 2.0 + 16.0, 6.0)


func nav_focus() -> bool:
	if _pause.visible:
		return _pause.nav_focus()
	if _choice.visible:
		return _choice.nav_focus()
	if _cards.visible:
		return _board.start_cursor() if _cards.is_peeking() else _cards.nav_focus()
	if _action.visible:
		if _board.can_drag:
			return _board.start_cursor()
		Nav.focus(_action)
		return true
	return false


func nav_disconnected() -> void:
	if not _pause.visible:
		_pause.open()


## Botón principal de cada momento: listo, continuar o velocidad.
func _press_main_action() -> bool:
	if _action.visible:
		_action.pressed.emit()
	elif _speed.visible:
		_speed.pressed.emit()
	else:
		return false
	return true


## Teclas 1 a 5: primero eligen carta y después unidad.
func _press_number(index: int) -> bool:
	if index < 0 or index > 4:
		return false
	if _choice.visible:
		_choice.choose(index)
	elif _cards.visible and _cards.pact == null:
		_cards.pick_card_at(index)
	elif _cards.visible and index < manager.player().units.size():
		_cards.pick_unit(manager.player().units[index])
	else:
		return false
	return true


func _focus_units() -> void:
	for panel: UnitPanel in _units_row.get_children():
		if _cards.pact.can_apply(panel.unit):
			Nav.focus(panel)
			return


func _on_device_changed() -> void:
	if not Nav.uses_focus():
		_board.stop_cursor()


func _on_cursor_moved(unit: UnitState) -> void:
	if unit == null:
		_detail.get_parent().hide()
	else:
		_show_detail(unit)


## Del botón "¡Listo!" se vuelve al tablero con arriba o izquierda.
func _on_action_input(event: InputEvent) -> void:
	if _board.can_drag and (event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left")):
		_action.accept_event()
		_action.release_focus()
		_board.start_cursor()


func _current_hints() -> Array:
	var hints: Array = []
	if _choice.visible:
		hints = [[&"ui_accept", "Elegir"]]
	elif _cards.is_peeking():
		hints = [[&"move", "Mirar"], [&"game_back", "Volver"]]
	elif _cards.visible:
		hints = [[&"ui_accept", "Elegir" if _cards.unit == null else "Aplicar"]]
		hints.append([&"game_peek", "Ver tablero"] if _cards.pact == null else [&"game_back", "Volver"])
	elif _board.can_drag and _board.is_carrying():
		hints = [[&"ui_accept", "Soltar"], [&"game_back", "Cancelar"]]
	elif _board.can_drag:
		hints = [[&"ui_accept", "Levantar"], [&"game_cycle", "Otra pieza"], [&"game_action", "¡Listo!"]]
	elif _action.visible:
		hints = [[&"ui_accept", "Continuar"]]
	elif _speed.visible:
		hints = [[&"game_action", "Velocidad"]]
	hints.append([&"game_pause", "Pausa"])
	return hints


func _run() -> void:
	await _choose_captain()
	while manager.player().is_alive() and not manager.is_over():
		manager.begin_round()
		_life_table.refresh(manager)
		var newcomer: UnitState = null
		if manager.has_reinforcement():
			newcomer = await _choose_reinforcement()
		_show_known_formation(newcomer)
		await _play_card()
		await _position_units()
		await _fight()
	finished.emit()


func _choose_captain() -> void:
	_set_phase("Elige a tu capitán", "Tiene 15 puntos más que un esbirro y te acompaña toda la partida.")
	_board.camera.cut_to(&"choice")
	_board.show_options(manager.captain_options, manager.player().color)
	_choice.open(manager.captain_options, "¡Este!")
	manager.choose_captain(await _choice.chosen)


func _choose_reinforcement() -> UnitState:
	var team := manager.player()
	var options := manager.reinforcement_options(team)
	_units_row.hide()
	_set_phase("Ronda %d: ¡Refuerzos!" % manager.round_number, "Se suma un esbirro a tu equipo.")
	_board.camera.go_to(&"choice")
	_board.show_options(options, team.color)
	_choice.open(options, "¡Que venga!")
	var picked := options[await _choice.chosen]
	team.add_unit(picked)
	return picked


## Elige 1 de 3 pactos y la unidad que lo recibe entero.
func _play_card() -> void:
	var team := manager.player()
	var offer := CardSystem.offer_pacts(team, manager.round_number)
	if offer.is_empty():
		return
	_set_phase("Ronda %d: Elige una carta" % manager.round_number, "Cada mejora trae un pequeño costo para la misma unidad.")
	_units_row.show()
	_cards.open(offer, team)
	_timer.start(GameData.balance.card_seconds)
	await _cards.confirmed
	_timer.stop()
	var pact := _cards.pact
	var unit := _cards.unit
	CardSystem.apply_pact(pact, unit, team, manager.round_number, _cards.replace_index)
	var from := _cards.pact_view().global_position + Vector2(PactView.PACT_SIZE.x - CardView.CARD_SIZE.x, 0) / 2.0
	_send_card(pact.boon, unit, from + Vector2(0, 36), 0.0)
	_send_card(pact.drawback, unit, from + Vector2(0, 36 + PactView.HALF), 0.4)
	_cards.hide()
	_hovered = null
	_refresh_units()


## Media carta vuela hacia su unidad mientras la partida sigue: no bloquea la próxima decisión.
func _send_card(card: Card, unit: UnitState, from: Vector2, delay: float) -> void:
	var view := CardView.new(card)
	add_child(view)
	view.global_position = from
	var piece := _board.view_of(unit)
	var is_drawback := card.is_drawback()
	var rarity := card.rarity
	var color := UITheme.RARITY[rarity]
	view.fly_to(_board.screen_position(piece.global_position + Vector3(0, 0.9, 0)), delay, func() -> void:
		AudioDirector.play("drawback" if is_drawback else "boon")
		if not is_instance_valid(piece):
			return
		var at := piece.position + Vector3(0, 0.8, 0)
		if is_drawback:
			piece.suffer()
			_board.effects.burst(at, Color(0.45, 0.2, 0.55), 8, "ball", 3.0, 0.3, -1.0)
		else:
			piece.celebrate()
			_board.effects.burst(at, color.lightened(0.3), 8 + 6 * rarity, "star", 5.0, 0.26)
			_board.effects.ring(piece.position, 1.6, color))


## Se acabó el tiempo: se sortea lo que falte de la carta, o se pelea con la formación actual.
func _on_timeout() -> void:
	if _cards.visible:
		_cards.finish_at_random(manager.player().rng)
	elif _board.can_drag:
		_action.pressed.emit()


func _position_units() -> void:
	_set_phase("Ronda %d: Posiciones" % manager.round_number, "Acomoda tus piezas. " + _rival_text())
	_board.can_drag = true
	_show_action("¡Listo!")
	get_viewport().gui_release_focus()
	_board.start_cursor()
	_timer.start(GameData.balance.position_seconds)
	await _action.pressed
	_timer.stop()
	_board.finish_carry()
	_board.stop_cursor()
	_action.hide()
	_board.can_drag = false


func _fight() -> void:
	var pairing := manager.pairing_of(manager.player())
	_detail.get_parent().hide()
	_versus.open(pairing.home, _rival_name(pairing), pairing.away.color)
	manager.resolve_round()
	_board.show_teams(pairing.home, pairing.away.units, pairing.away.color, false)
	_set_phase("Ronda %d" % manager.round_number, "Contra %s" % _rival_name(pairing))
	_refresh_units()
	for panel: UnitPanel in _units_row.get_children():
		panel.start_combat()
	await _versus.done
	AudioDirector.set_mood(AudioDirector.Mood.FIGHT)
	_board.camera.fight_intro()
	_combat.show()
	_speed.show()
	_combat.play(_board, pairing.result)
	await _combat.finished
	_combat.hide()
	_speed.hide()
	_board.camera.go_to(&"plan")
	AudioDirector.set_mood(AudioDirector.Mood.CALM)
	_set_fury(false)
	_life_table.refresh(manager)
	_show_outcome(pairing)
	# Un respiro para que una pulsación del combate no saltee el resultado.
	await get_tree().create_timer(0.5, false).timeout
	_show_action("Continuar")
	Nav.focus(_action)
	await _action.pressed
	_action.hide()
	_outcome.hide()


## La pieza señalada, o la elegida para la carta, se marca a la vez en el tablero y en su ficha.
func _refresh_highlight() -> void:
	var active := not _choice.visible and not _combat.visible and not _versus.visible
	var assigning := active and _cards.visible and _cards.pact != null
	var shown: UnitState = null
	var blocked: Array[UnitState] = []
	if active:
		shown = _hovered
		if shown == null and assigning:
			shown = _cards.unit
		if assigning:
			for unit in manager.player().units:
				if not _cards.pact.can_apply(unit):
					blocked.append(unit)
		if not manager.player().units.has(shown) or blocked.has(shown):
			shown = null
	_board.highlight(shown, blocked, assigning)
	for panel: UnitPanel in _units_row.get_children():
		panel.set_linked(shown != null and panel.unit == shown)


func _on_tile_hovered(unit: UnitState, active: bool) -> void:
	if active:
		_hovered = unit
	elif _hovered == unit:
		_hovered = null
	_refresh_highlight()


func _show_outcome(pairing: MatchManager.Pairing) -> void:
	var winner := pairing.result.winner
	_hint.text = ""
	match winner:
		0:
			_outcome_title.text = "¡VICTORIA!"
			_outcome_title.add_theme_color_override("font_color", UITheme.ACCENT)
			_outcome_text.text = "Venciste a una copia" if pairing.is_ghost else "%s pierde %d de vida" % [pairing.away.display_name, pairing.damage]
			AudioDirector.play("win", 0.0, 1.0, 0.0)
		1:
			_outcome_title.text = "Derrota"
			_outcome_title.add_theme_color_override("font_color", Color(1.0, 0.45, 0.42))
			_outcome_text.text = "Pierdes %d de vida" % pairing.damage
			AudioDirector.play("lose", 0.0, 1.0, 0.0)
			AudioDirector.play("life_loss")
			_board.camera.shake(0.5)
		_:
			_outcome_title.text = "Empate"
			_outcome_title.add_theme_color_override("font_color", Color.WHITE)
			_outcome_text.text = "Nadie pierde vida"
			AudioDirector.play("draw")
	_outcome.show()
	UITheme.slam.call_deferred(_outcome_title, 2.4)
	for view in _board.views:
		if view.alive and view.side == winner:
			view.celebrate()
			if winner == 0:
				_board.effects.burst(view.position + Vector3(0, 1.4, 0), UITheme.ACCENT, 10, "star", 5.0, 0.24)


func _show_known_formation(newcomer: UnitState) -> void:
	var pairing := manager.pairing_of(manager.player())
	_board.camera.go_to(&"plan")
	_board.show_teams(manager.player(), pairing.away.last_formation, pairing.away.color, true)
	if newcomer != null:
		var view := _board.view_of(newcomer)
		view.pop_in(0.15)
		_board.effects.ring(view.position, 1.6, manager.player().color, 0.6)
	_refresh_units()


func _rival_name(pairing: MatchManager.Pairing) -> String:
	return pairing.away.display_name + (" (copia)" if pairing.is_ghost else "")


func _rival_text() -> String:
	var pairing := manager.pairing_of(manager.player())
	if pairing.away.last_formation.is_empty():
		return "Rival: %s, sin datos de su formación." % _rival_name(pairing)
	return "Rival: %s, con su formación de la ronda %d." % [_rival_name(pairing), pairing.away.last_formation_round]


func _set_phase(title: String, hint: String) -> void:
	_phase.text = title
	_hint.text = hint
	UITheme.slam.call_deferred(_phase, 1.35)


func _show_action(text: String) -> void:
	_action.text = text
	_action.show()
	UITheme.slam.call_deferred(_action, 0.6)


func _on_fury() -> void:
	_set_fury(true)
	AudioDirector.set_mood(AudioDirector.Mood.FURY)
	AudioDirector.play("fury")
	_board.camera.shake(0.6)
	_shout("¡FURIA!", Color(1.0, 0.42, 0.25), 96)


func _set_fury(active: bool) -> void:
	_board.set_fury(active)
	var mat: ShaderMaterial = _vignette.material
	mat.set_shader_parameter("edge", Color(0.65, 0.05, 0.05, 0.75) if active else Color(0.06, 0.04, 0.14, 0.55))
	mat.set_shader_parameter("pulse", 1.0 if active and not Settings.reduced_motion else 0.0)


## Palabra enorme que entra de golpe y se va sola.
func _shout(text: String, color: Color, font_size: int) -> void:
	var label := UITheme.title(text, font_size, color)
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 100)
	UITheme.slam(label, 2.6)
	label.rotation = -0.06
	var tween := label.create_tween()
	tween.tween_interval(0.95)
	tween.tween_property(label, "modulate:a", 0.0, 0.25)
	tween.tween_callback(label.queue_free)


## Reutiliza las fichas mientras el equipo no cambie, para no perder el foco.
func _refresh_units() -> void:
	var units := manager.player().units
	var same := _units_row.get_child_count() == units.size()
	if not same:
		UITheme.clear(_units_row)
	var pact := _cards.pact if _cards.visible else null
	for i in units.size():
		var unit := units[i]
		var panel: UnitPanel = _units_row.get_child(i) if same else UnitPanel.new()
		if not same:
			_units_row.add_child(panel)
			panel.pressed.connect(_on_unit_pressed)
			panel.hovered.connect(_on_tile_hovered)
		panel.focus_mode = Control.FOCUS_ALL if pact != null and pact.can_apply(unit) else Control.FOCUS_NONE
		panel.show_unit(unit, pact, _cards.visible and unit == _cards.unit, false,
			_cards.replace_index if unit == _cards.unit else -1)
	Nav.row(_units_row.get_children().filter(func(p: UnitPanel) -> bool: return p.focus_mode == Control.FOCUS_ALL))
	_refresh_highlight()


func _on_unit_hurt(unit: UnitState, hp: float, max_hp: float) -> void:
	for panel: UnitPanel in _units_row.get_children():
		if panel.unit == unit:
			panel.set_life(hp / max_hp)


func _on_unit_pressed(unit: UnitState) -> void:
	_cards.pick_unit(unit)
	var is_own := manager.player().units.has(unit)
	if _choice.visible or _combat.visible or (_cards.visible and (is_own or _cards.pact != null)):
		return
	_show_detail(unit)


func _show_detail(unit: UnitState) -> void:
	var is_own := manager.player().units.has(unit)
	_detail.show_unit(unit, null, false, true)
	_detail.show()
	_detail_title.text = "Tu unidad" if is_own else "Rival, ronda %d" % manager.pairing_of(manager.player()).away.last_formation_round
	_detail.get_parent().show()


func _build_interface() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vignette)
	_add_anchored(_combat, Control.PRESET_FULL_RECT)
	_combat.hide()

	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", -4)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_phase)
	header.add_child(_hint)
	_add_anchored(header, Control.PRESET_TOP_WIDE, 4)

	_life_table.refresh(manager)
	_add_anchored(_life_table, Control.PRESET_CENTER_LEFT, 12)

	var side := VBoxContainer.new()
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(_detail_title)
	side.add_child(_detail)
	side.hide()
	_add_anchored(side, Control.PRESET_CENTER_RIGHT, 14)

	_units_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_units_row.add_theme_constant_override("separation", 7)
	_units_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_anchored(_units_row, Control.PRESET_BOTTOM_WIDE, 10)
	_choice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_anchored(_choice, Control.PRESET_BOTTOM_WIDE, 14)
	_choice.hide()

	_add_anchored(_cards, Control.PRESET_FULL_RECT)
	_cards.hide()

	_outcome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outcome.add_child(_outcome_title)
	_outcome.add_child(_outcome_text)
	_add_anchored(_outcome, Control.PRESET_TOP_WIDE, 110)
	_outcome.hide()

	_action = UITheme.button("", func() -> void: pass, 146, "ready")
	_action.custom_minimum_size.y = 66
	_action.add_theme_font_size_override("font_size", 22)
	_action.gui_input.connect(_on_action_input)
	_speed = UITheme.button("Velocidad x1", _toggle_speed, 146)
	_speed.focus_mode = Control.FOCUS_NONE
	var corner := VBoxContainer.new()
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.alignment = BoxContainer.ALIGNMENT_END
	corner.add_child(_speed)
	corner.add_child(_action)
	_add_anchored(corner, Control.PRESET_BOTTOM_RIGHT, 16)
	_action.hide()
	_speed.hide()

	_pause_button = UITheme.button("", _pause.open, 46)
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.tooltip_text = "Pausa (Esc)"
	var icon := IconView.create(&"pause", 20, UITheme.INK)
	_pause_button.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	_add_anchored(_pause_button, Control.PRESET_TOP_RIGHT, 14)

	add_child(_timer)
	_hints.attach(self)
	add_child(_versus)
	add_child(_pause)
	_pause.quit_confirmed.connect(quit_requested.emit)


func _add_anchored(node: Control, preset: Control.LayoutPreset, margin := 0) -> void:
	add_child(node)
	node.grow_horizontal = Control.GROW_DIRECTION_BOTH
	node.grow_vertical = Control.GROW_DIRECTION_BOTH
	match preset:
		Control.PRESET_CENTER_LEFT:
			node.grow_horizontal = Control.GROW_DIRECTION_END
		Control.PRESET_CENTER_RIGHT, Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT:
			node.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if preset in [Control.PRESET_TOP_WIDE, Control.PRESET_CENTER_TOP, Control.PRESET_TOP_RIGHT]:
		node.grow_vertical = Control.GROW_DIRECTION_END
	elif preset in [Control.PRESET_BOTTOM_WIDE, Control.PRESET_BOTTOM_RIGHT]:
		node.grow_vertical = Control.GROW_DIRECTION_BEGIN
	node.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, margin)


func _toggle_speed() -> void:
	_combat.speed = 1.0 if _combat.speed > 1.0 else 2.0
	_speed.text = "Velocidad x%d" % int(_combat.speed)
