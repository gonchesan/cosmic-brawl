extends SceneTree
## godot --path . -s res://tools/autoplay.gd -- <carpeta de capturas> [semilla] [velocidad] [largo|gana|espera] [reducido]
## Con "espera", no elige nada en las rondas 1 y 2: comprueba que el tiempo agotado hace avanzar la partida.
## Con "quieto", nadie maneja al capitán.
## Con "gana", el jugador es muy fuerte y se ve la pantalla de victoria.
## Con "largo", el jugador tiene vida de sobra para llegar a la última ronda.
## Juega una partida completa con clics reales y guarda una captura de cada fase.

var _folder := ""
var _shots := {}
var _frame := 0
var _long := false
var _ended := false
var _rng := RandomNumberGenerator.new()
var _expired := {}
var _waiting := ""
var _watched := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	Settings.persistent = false
	Settings.reduced_motion = args.has("reducido")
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
	if _wait_for_timeout(screen):
		return false
	if screen._banner.visible and screen._banner._slide < 0.97:
		return false
	if screen._banner.visible:
		_shoot("ronda")
	elif screen._choice.visible:
		_shoot("eleccion_%s" % screen._phase.text)
		_click_button(_buttons(screen._choice)[_rng.randi_range(0, 2)])
	elif screen._cards.visible:
		_drive_cards(screen)
	elif screen._combat.visible:
		if screen._combat.seconds() > 6.0:
			_shoot("combate_%d" % screen.manager.round_number)
		if screen._combat.seconds() > 16.0:
			_shoot("combate_avanzado_%d" % screen.manager.round_number)
		if screen._combat.seconds() > 32.0:
			_shoot("combate_medio_%d" % screen.manager.round_number)
		if screen._skip.visible:
			_shoot("fuera")
			# Una ronda se mira entera y las demás se saltean.
			if screen.manager.round_number != 2:
				_click_button(screen._skip)
		_shoot_moments(screen)
		screen._combat.autopilot = not OS.get_cmdline_user_args().has("quieto")
		if screen._combat.seconds() > 9.0 and not _shots.has("orden"):
			var before: int = screen._combat._sim.sides[0].order_ready
			if before == 0:
				screen._combat.autopilot = false
				_click(screen._hud._buttons[0].global_position + Vector2(38, 28))
			_shoot("orden")
	elif screen._action.visible:
		_shoot("resultado_%d" % screen.manager.round_number)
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
		if OS.get_cmdline_user_args().has("espera"):
			print("Tiempos agotados: ", _expired.keys())
			if _expired.is_empty():
				printerr("Se esperaba al menos una fase con el tiempo agotado")
		print("AUTOPLAY COMPLETO")
		return true
	_shoot("menu")
	_click_button(_buttons(root)[0])
	return false


func _drive_cards(screen: MatchScreen) -> void:
	var panel := screen._cards
	if panel.pact == null:
		_shoot("cartas_%d" % screen.manager.round_number)
		var cards := _buttons(panel._row)
		_click_button(cards[_rng.randi_range(0, cards.size() - 1)])
	elif panel._replace_row.visible:
		_shoot("reemplazo")
		_click_button(_buttons(panel._replace_row)[0])
	else:
		_shoot("confirmar_%d" % screen.manager.round_number)
		_click_button(panel._confirm)


## En las dos primeras rondas deja correr el reloj. Prueba también con una carta ya elegida y mirando el tablero.
func _wait_for_timeout(screen: MatchScreen) -> bool:
	if not OS.get_cmdline_user_args().has("espera") or screen.manager.round_number > 2 or not screen._timer.visible:
		return false
	var phase := screen._phase.text
	_waiting = phase
	if not _watched:
		_watched = true
		screen._timer.timeout.connect(_on_timeout)
	if screen._timer.left < 4.0:
		_shoot("reloj_%s" % phase)
	if screen.manager.round_number == 2 and screen._cards.visible and screen._timer.left < 12.0:
		if screen._cards.pact == null:
			_click_button(_buttons(screen._cards._row)[0])
	return true


func _on_timeout() -> void:
	if not _waiting.is_empty():
		_expired[_waiting] = true
		_waiting = ""


## Una captura por cada habilidad, estado y momento especial que aparezca.
func _shoot_moments(screen: MatchScreen) -> void:
	for view in screen._board.views:
		for status: String in view._statuses:
			_shoot("estado_" + status)
	for crate: CrateView in screen._combat._crates.values():
		_shoot("caja_en_suelo" if crate.landed else "caja_avisada")
	for f in screen._combat._sim.fighters:
		if f.respawn_tick > 0:
			_shoot("clon_en_camino")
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
