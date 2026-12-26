extends SceneTree
## godot --path . -s res://tools/autoplay_keys.gd -- <carpeta> <teclado|mando|stick> [semilla] [velocidad]
## Juega una partida completa sin mouse, con pulsaciones de teclado o de mando.

const KEYS := {"up": KEY_W, "down": KEY_DOWN, "left": KEY_A, "right": KEY_RIGHT, "accept": KEY_ENTER, "back": KEY_BACKSPACE,
	"pause": KEY_ESCAPE, "action": KEY_R, "peek": KEY_V, "next": KEY_E}
const PAD := {"up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN, "left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT,
	"accept": JOY_BUTTON_A, "back": JOY_BUTTON_B, "pause": JOY_BUTTON_START, "action": JOY_BUTTON_X, "peek": JOY_BUTTON_Y, "next": JOY_BUTTON_RIGHT_SHOULDER}

var _folder := ""
var _pad := false
var _stick := false
var _shots := {}
var _failures := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	_stick = args[1] == "stick"
	_pad = args[1] == "mando" or _stick
	Settings.persistent = false
	GameData.balance.card_seconds = 9999.0
	GameData.balance.position_seconds = 9999.0
	root.add_child((load("res://scenes/main.tscn") as PackedScene).instantiate())
	Engine.time_scale = float(args[3]) if args.size() > 3 else 4.0
	_play.call_deferred(args[2] if args.size() > 2 else "")


func _play(match_seed: String) -> void:
	await _wait(20)
	(root.find_children("*", "LineEdit", true, false)[0] as LineEdit).text = match_seed
	await _press("down")
	_check(_focused_text() == "¡A pelear!", "la primera pulsación muestra el foco: '%s'" % _focused_text())
	await _press("down")
	await _press("accept")
	_check(_focus() is HSlider, "opciones enfoca el primer control")
	var volume := Settings.music_volume
	await _press("left")
	_check(Settings.music_volume < volume, "izquierda baja el volumen")
	await _shoot("opciones")
	await _press("back")
	_check(_focused_text() == "¡A pelear!", "volver de opciones recupera el foco")
	await _shoot("menu")
	await _press("accept")
	var game: MatchScreen = null
	while root.find_children("*", "ResultScreen", true, false).is_empty():
		var found := root.find_children("*", "MatchScreen", true, false)
		if found.is_empty():
			await _wait(2)
			continue
		game = found[0]
		await _step(game)
	await _wait(60)
	_check(_focused_text() == "Jugar de nuevo", "el final enfoca Jugar de nuevo")
	await _shoot("final")
	await _press("down")
	await _press("accept")
	await _wait(20)
	_check(_focused_text() == "¡A pelear!", "el menú recupera el foco al volver")
	print("SIN MOUSE COMPLETO (%s), fallas: %d" % ["stick" if _stick else "mando" if _pad else "teclado", _failures])
	quit(1 if _failures > 0 else 0)


func _step(game: MatchScreen) -> void:
	if OS.get_cmdline_user_args().has("detalle") and Engine.get_process_frames() % 200 < 3:
		print("PASO ", _context(), " foco ", _focus(), " accion ", game._action.visible, " combate ", game._combat.visible, " pausa ", game._pause.visible)
	if game._choice.visible:
		await _press("right")
		await _shoot("eleccion")
		await _press("accept")
	elif game._cards.visible:
		await _play_card(game)
	elif game._board.can_drag and game._action.visible:
		await _position(game)
	elif game._combat.visible:
		if not game._speed.visible:
			await _wait(2)
			return
		if game._combat.speed < 2.0:
			await _press("action")
			_check(game._combat.speed == 2.0, "la acción cambia la velocidad")
			await _shoot("combate")
		await _check_combat_pause(game)
		await _wait(4)
	elif game._action.visible:
		_check(_focus() == game._action, "Continuar tiene el foco")
		await _shoot("resultado")
		await _press("accept")
	else:
		await _wait(2)


func _check_combat_pause(game: MatchScreen) -> void:
	var combat := game._combat
	if _shots.has("pausa_en_combate") or not combat._playing or combat._tick < 40.0:
		return
	_shots["pausa_en_combate"] = true
	await _press("pause")
	var tick := combat._tick
	await _wait(30)
	_check(game._pause.visible and combat._tick == tick, "la pausa detiene el combate")
	await _press("back")
	await _wait(10)
	_check(not game._pause.visible and combat._tick > tick, "el combate sigue al cerrar la pausa")


func _play_card(game: MatchScreen) -> void:
	var cards := game._cards
	_check(_focus() is PactView, "la oferta enfoca una carta")
	if not _shots.has("ver_tablero"):
		await _press("peek")
		_check(cards.is_peeking() and game._board._cursor_active, "ver tablero activa el cursor")
		await _press("up")
		await _shoot("ver_tablero")
		await _press("back")
		_check(not cards.is_peeking() and _focus() is PactView, "volver recupera las cartas")
		await _check_pause(game)
		await _check_devices(game)
	await _press("right")
	await _shoot("cartas")
	await _press("accept")
	_check(cards.pact != null and _focus() is UnitPanel, "elegir carta pasa a las unidades")
	var tile := _focus() as UnitPanel
	_check(tile != null and game._board._highlighted == game._board.view_of(tile.unit), "la ficha enfocada resalta su pieza")
	await _shoot("unidades")
	if not _shots.has("paso_atras"):
		_shots["paso_atras"] = true
		await _press("back")
		_check(cards.pact == null and _focus() is PactView, "volver deshace la carta")
		await _press("accept")
	await _press("right")
	await _press("accept")
	if cards._replace_row.visible:
		_check((_focus() as Button) != null and _focus().get_parent() == cards._replace_row, "enfoca qué reemplazar")
		await _shoot("reemplazo")
		await _press("right")
		await _press("accept")
	_check(cards.unit != null and _focus() == cards._confirm, "elegir unidad pasa a confirmar")
	await _press("accept")


func _check_pause(game: MatchScreen) -> void:
	await _press("pause")
	_check(game._pause.visible and _focused_text() == "Seguir jugando", "la pausa toma el foco")
	await _press("up")
	_check(_focused_text() == "Abandonar partida", "el foco no escapa de la pausa")
	await _shoot("pausa")
	await _press("accept")
	await _press("back")
	_check(_focused_text() == "Seguir jugando", "volver sale de la confirmación")
	await _press("back")
	_check(not game._pause.visible and _focus() is PactView, "cerrar la pausa recupera el foco")


func _position(game: MatchScreen) -> void:
	var board := game._board
	_check(board._cursor_active, "posicionar activa el cursor")
	await _press("next")
	var view := board._view_at(board._cursor)
	_check(view != null and view.side == 0, "siguiente pieza propia")
	var before := view.unit.slot
	await _press("accept")
	_check(board.is_carrying(), "levanta la pieza")
	var move := "left" if before.x > 0 else "right"
	await _press(move)
	await _shoot("mover")
	await _press("back")
	_check(not board.is_carrying() and view.unit.slot == before, "cancelar la devuelve")
	board._set_cursor(HexGrid.formation_to_cell(before, 0))
	await _press("accept")
	await _press(move)
	await _press("accept")
	_check(view.unit.slot == before + Vector2i(-1 if move == "left" else 1, 0), "la pieza se movió una celda")
	if game.manager.round_number % 2 == 0:
		await _press("action")
		return
	for i in 4:
		if board._cursor_active:
			await _press("down")
	_check(_focus() == game._action, "bajar llega a Listo")
	await _press("up")
	_check(board._cursor_active, "subir vuelve al tablero")
	await _press("down")
	if board._cursor_active:
		await _press("down")
	await _shoot("listo")
	await _press("accept")


func _focus() -> Control:
	return root.gui_get_focus_owner()


func _focused_text() -> String:
	return (_focus() as Button).text if _focus() is Button else ""


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALLA: ", message, " | foco: ", _focus(), " '", _focused_text(), "' ", _context())


func _context() -> String:
	var found := root.find_children("*", "MatchScreen", true, false)
	if found.is_empty():
		return ""
	var game: MatchScreen = found[0]
	var c := game._cards
	return "ronda %d, carta %s, unidad %s, mirando %s, reemplazo %s, cursor %s" % [game.manager.round_number,
		c.pact.title() if c.pact != null else "-", c.unit.species.id if c.unit != null else &"-", c._peeking, c._replace_row.visible, game._board._cursor_active]


## Recorre el eje de a poco, como un stick real: una inclinación debe contar una sola vez.
func _tilt(input: String) -> void:
	var direction := -1.0 if input in ["up", "left"] else 1.0
	for value: float in [0.2, 0.55, 0.8, 1.0, 0.93, 0.6, 0.3, 0.0]:
		var motion := InputEventJoypadMotion.new()
		motion.axis = JOY_AXIS_LEFT_Y if input in ["up", "down"] else JOY_AXIS_LEFT_X
		motion.axis_value = value * direction
		Input.parse_input_event(motion)
		await _wait(1)
	await _wait(2)


func _check_devices(game: MatchScreen) -> void:
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(30, 0)
	mouse.position = Vector2(5, 5)
	Input.parse_input_event(mouse)
	await _wait(3)
	_check(not Nav.uses_focus() and _focus() == null and game._hints.get_child_count() == 0, "mover el mouse oculta foco y ayudas")
	await _press("right")
	_check(_focus() == game._cards._row.get_child(0), "la primera pulsación vuelve a la primera carta")
	if _pad:
		Nav.instance._on_joy_connection(Nav.joypad, false)
		await _wait(3)
		_check(game._pause.visible, "desconectar el mando pausa")
		await _press("accept")
		_check(not game._pause.visible and _focus() is PactView, "al reconectar se sigue jugando")


func _press(input: String) -> void:
	if _stick and input in ["up", "down", "left", "right"]:
		await _tilt(input)
		return
	for pressed: bool in [true, false]:
		if _pad:
			var button := InputEventJoypadButton.new()
			button.button_index = PAD[input]
			button.pressed = pressed
			Input.parse_input_event(button)
		else:
			var key := InputEventKey.new()
			key.physical_keycode = KEYS[input]
			key.keycode = KEYS[input]
			key.pressed = pressed
			Input.parse_input_event(key)
		await _wait(3)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shoot(shot: String) -> void:
	if _shots.has(shot) or DisplayServer.get_name() == "headless":
		return
	_shots[shot] = true
	await _wait(12)
	root.get_texture().get_image().save_png(_folder.path_join("%02d_%s.png" % [_shots.size(), shot]))
