extends SceneTree
## godot --path . -s res://tools/autoplay.gd -- <carpeta de capturas> [semilla] [velocidad] [largo|gana] [reducido] [tiempo]
## Con "tiempo", no elige cartas ni pulsa ¡Listo!: deja vencer los relojes.
## Con "gana", el jugador es muy fuerte y se ve la pantalla de victoria.
## Con "largo", el jugador tiene vida de sobra para llegar a la última ronda.
## Juega una partida completa con clics reales y guarda una captura de cada fase.

var _folder := ""
var _shots := {}
var _frame := 0
var _drag_step := 0
var _long := false
var _ended := false
var _drag_from := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _wait_clock := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	Settings.persistent = false
	Settings.reduced_motion = args.has("reducido")
	_wait_clock = args.has("tiempo")
	if not _wait_clock:
		GameData.balance.card_seconds = 9999.0
		GameData.balance.position_seconds = 9999.0
	_rng.seed = 1
	root.add_child((load("res://scenes/main.tscn") as PackedScene).instantiate())
	Engine.time_scale = float(args[2]) if args.size() > 2 else 6.0
	_long = args.size() > 3 and args[3] == "largo"
	if args.size() > 1:
		(func() -> void: root.find_children("*", "LineEdit", true, false)[0].text = args[1]).call_deferred()


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame % 6 != 0:
		return false
	var game := root.find_children("*", "MatchScreen", true, false)
	if game.is_empty():
		return _drive_menus()
	var screen: MatchScreen = game[0]
	if screen._pause.visible:
		_drive_pause(screen)
		return false
	if _ended and screen._cards.visible:
		_click_button(screen._pause_button)
		return false
	if _long and screen.manager.round_number == 1:
		screen.manager.player().life = 1000
	if OS.get_cmdline_user_args().has("gana") and screen.manager.round_number == 1:
		for team in screen.manager.teams:
			if not team.is_player:
				team.life = mini(team.life, 25)
		for unit in screen.manager.player().units:
			unit.stats.fill(38)
	if screen._versus.visible and screen._versus._slide < 0.97:
		return false
	if screen._versus.visible:
		_shoot("versus")
	elif screen._choice.visible:
		_shoot("eleccion_%s" % screen._phase.text)
		_click_button(_buttons(screen._choice)[_rng.randi_range(0, 2)])
	elif screen._cards.visible:
		_drive_cards(screen)
	elif screen._combat.visible:
		if screen._combat.seconds() > 6.0:
			_shoot("combate_%d" % screen.manager.round_number)
		_shoot_moments(screen)
		if screen._combat.speed < 2.0:
			_click_button(screen._speed)
	elif screen._action.visible:
		if screen._action.text == "¡Listo!" and _drag_step < 3:
			_drive_drag(screen)
		elif screen._action.text == "¡Listo!" and _wait_clock:
			if screen._timer.left < 5.0:
				_shoot("reloj_posiciones")
		else:
			_shoot("accion_%s" % screen._phase.text)
			_drag_step = 0
			_click_button(screen._action)
	return false


func _drive_menus() -> bool:
	var result := root.find_children("*", "ResultScreen", true, false)
	if not result.is_empty():
		_shoot("final")
		_ended = true
		if _frame % 90 == 0:
			_click_button(_buttons(result[0])[0])
		return false
	if _ended:
		_shoot("menu_al_abandonar")
		print("AUTOPLAY COMPLETO")
		return true
	_shoot("menu")
	_click_button(_buttons(root)[0])
	return false


func _drive_cards(screen: MatchScreen) -> void:
	var panel := screen._cards
	if _wait_clock and _shots.has("ver_tablero"):
		_drive_clock(screen)
		return
	if not _shots.has("ver_tablero"):
		if panel._peeking:
			_shoot("ver_tablero")
		_click_button(panel._peek)
		if _shots.has("ver_tablero") and panel._peeking:
			printerr("Ver tablero no se cierra")
	elif panel.pact == null:
		_shoot("cartas_%s" % screen._phase.text)
		var cards := _buttons(panel._row)
		_click_button(cards[_rng.randi_range(0, cards.size() - 1)])
	elif panel.unit == null:
		var tiles := screen._units_row.get_children()
		_click(tiles[_rng.randi_range(0, tiles.size() - 1)].get_global_rect().get_center())
	else:
		_shoot("confirmar_%s%s" % [screen._phase.text, "_reemplazo" if panel._replace_row.visible else ""])
		_click_button(panel._confirm)


## Según la ronda: no elige nada, elige solo la carta, o mira el tablero hasta que vence el reloj.
func _drive_clock(screen: MatchScreen) -> void:
	var panel := screen._cards
	match screen.manager.round_number % 3:
		1:
			if panel.pact == null:
				_click_button(_buttons(panel._row)[1])
		2:
			if not panel.is_peeking():
				_click_button(panel._peek)
	if screen._timer.left < 4.0:
		_shoot("reloj_cartas_%d" % (screen.manager.round_number % 3))


## Una captura por cada habilidad, estado y momento especial que aparezca.
func _shoot_moments(screen: MatchScreen) -> void:
	for view in screen._board.views:
		for status: String in view._statuses:
			_shoot("estado_" + status)
	for floater in screen._combat._floaters:
		for id in GameData.ABILITY_IDS:
			if floater.text == GameData.ability(id).display_name and floater.age > 0.05:
				_shoot("habilidad_%s" % id)
	if screen._combat._fury:
		_shoot("furia")
	if screen._combat._slow_left > 0.0 and screen._combat._slow_left < 0.45:
		_shoot("ko")


## Pausa > Opciones > Volver > Abandonar > Sí. Cada paso con su captura.
func _drive_pause(screen: MatchScreen) -> void:
	var buttons := _buttons(screen._pause)
	var labels := buttons.map(func(b: Button) -> String: return b.text)
	if labels.has("Volver"):
		_shoot("opciones")
		_click_button(buttons[labels.find("Volver")])
	elif labels.has("Sí, abandonar"):
		_shoot("confirmar_abandono")
		_click_button(buttons[labels.find("Sí, abandonar")])
	else:
		_shoot("pausa")
		_click_button(buttons[labels.find("Abandonar partida" if _shots.has("opciones") else "Opciones")])


## Arrastra la primera pieza una celda al costado y comprueba que se movió.
func _drive_drag(screen: MatchScreen) -> void:
	var board := screen._board
	var team := screen.manager.player()
	if _drag_step == 0:
		var view := board.views[0]
		_drag_from = board.camera.unproject_position(view.position + Vector3(0, 0.8, 0))
		_mouse(_drag_from, true)
		_drag_step = 1
	elif _drag_step == 1:
		var slot := Vector2i(screen.manager.round_number % 6, 1)
		var cell := HexGrid.formation_to_cell(slot, 0)
		var to := board.camera.unproject_position(BoardView.cell_position(cell))
		var motion := InputEventMouseMotion.new()
		motion.position = to
		motion.global_position = to
		root.push_input(motion)
		_shoot("arrastre")
		_mouse(to, false)
		if team.units[0].slot != slot:
			printerr("El arrastre falló: ", team.units[0].slot, " en vez de ", slot)
		_drag_step = 2
	else:
		if not board.views.filter(func(v: UnitView) -> bool: return v.side == 1).is_empty():
			_click(board.camera.unproject_position(board.views[-1].position + Vector3(0, 0.8, 0)))
		_drag_step = 3


func _buttons(node: Node) -> Array:
	return node.find_children("*", "Button", true, false)


func _click_button(button: Button) -> void:
	if not button.disabled and button.is_visible_in_tree():
		_click(button.get_global_rect().get_center())


func _click(at: Vector2) -> void:
	_mouse(at, true)
	_mouse(at, false)


func _mouse(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	root.push_input(event)


## Una captura por nombre: la imagen es la del último cuadro dibujado.
func _shoot(shot_name: String) -> void:
	if _shots.has(shot_name):
		return
	_shots[shot_name] = true
	var file := "%02d_%s.png" % [_shots.size(), shot_name.validate_filename().replace(" ", "_").replace("·", "-")]
	root.get_texture().get_image().save_png(_folder.path_join(file))
