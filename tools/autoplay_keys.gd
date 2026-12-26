extends SceneTree
## godot --path . -s res://tools/autoplay_keys.gd -- <carpeta> <teclado|mando|stick> [semilla] [velocidad]
## Juega una partida completa sin mouse, con pulsaciones de teclado o de mando.

const KEYS := {"up": KEY_W, "down": KEY_DOWN, "left": KEY_A, "right": KEY_RIGHT, "accept": KEY_ENTER, "back": KEY_BACKSPACE,
	"pause": KEY_ESCAPE, "action": KEY_R, "next": KEY_E,
	"regroup": KEY_1, "advance": KEY_2, "defend": KEY_3}
const PAD := {"up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN, "left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT,
	"accept": JOY_BUTTON_A, "back": JOY_BUTTON_B, "pause": JOY_BUTTON_START, "action": JOY_BUTTON_X, "next": JOY_BUTTON_RIGHT_SHOULDER,
	"regroup": JOY_BUTTON_X, "advance": JOY_BUTTON_Y, "defend": JOY_BUTTON_B}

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
	# El juego acelerado agotaría el tiempo antes que las pulsaciones.
	GameData.balance.card_seconds = 600.0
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
	elif game._combat.visible:
		await _fight(game)
	elif game._action.visible:
		_check(_focus() == game._action, "Continuar tiene el foco")
		await _shoot("resultado")
		await _press("accept")
	else:
		await _wait(2)


func _fight(game: MatchScreen) -> void:
	var combat := game._combat
	if _shots.has("combate") or not combat.is_controlled() or combat.seconds() < 0.3:
		combat.autopilot = _shots.has("combate")
		await _wait(4)
		return
	_shots["combate"] = true
	var scale := Engine.time_scale
	Engine.time_scale = 1.0
	var me := combat._sim.sides[0].captain
	var before := me.position
	await _hold("right", 30)
	_check(me.position.x > before.x + 0.5, "derecha mueve al capitán")
	before = me.position
	await _wait(12)
	_check(me.position.distance_to(before) < 0.4, "al soltar se detiene")
	await _press("regroup")
	await _wait(8)
	_check(combat._sim.sides[0].order == CaptainInput.Order.REGROUP, "la orden llega a la unidad")
	await _shoot("control")
	await _press("pause")
	var paused_at := combat.seconds()
	await _wait(30)
	_check(game._pause.visible and combat.seconds() == paused_at, "la pausa detiene el combate")
	await _press("back")
	await _wait(10)
	_check(not game._pause.visible and combat.seconds() > paused_at, "el combate sigue al cerrar la pausa")
	Engine.time_scale = scale


## Mantiene una dirección.
func _hold(input: String, frames: int) -> void:
	var event: InputEvent
	if _stick:
		event = InputEventJoypadMotion.new()
		event.axis = JOY_AXIS_LEFT_X
		event.axis_value = 1.0
	elif _pad:
		event = InputEventJoypadButton.new()
		event.button_index = PAD[input]
		event.pressed = true
	else:
		event = InputEventKey.new()
		event.physical_keycode = KEYS[input]
		event.keycode = KEYS[input]
		event.pressed = true
	Input.parse_input_event(event)
	await _wait(frames)
	var release := event.duplicate()
	if _stick:
		release.axis_value = 0.0
	else:
		release.pressed = false
	Input.parse_input_event(release)
	await _wait(3)


func _play_card(game: MatchScreen) -> void:
	var cards := game._cards
	_check(_focus() is PactView, "la oferta enfoca una carta")
	if not _shots.has("revisado"):
		_shots["revisado"] = true
		await _check_pause(game)
		await _check_devices(game)
	await _press("right")
	await _shoot("cartas")
	await _press("accept")
	_check(cards.pact != null, "aceptar elige el pacto")
	_check(game._board._highlighted == game._board.view_of(cards.unit), "se resalta la unidad que lo recibe")
	if not _shots.has("paso_atras"):
		_shots["paso_atras"] = true
		await _press("back")
		_check(cards.pact == null and _focus() is PactView, "volver suelta el pacto")
		await _press("accept")
	if cards.is_replacing():
		_check(_focus() != null and _focus().get_parent() == cards._replace_row, "enfoca qué reemplazar")
		await _shoot("reemplazo")
		await _press("right")
		await _press("accept")
	_check(_focus() == cards._confirm, "pasa a confirmar")
	await _shoot("confirmar")
	await _press("accept")


func _check_pause(game: MatchScreen) -> void:
	await _press("pause")
	_check(game._pause.visible and _focused_text() == "Seguir jugando", "la pausa toma el foco")
	var left := game._timer.left
	await _wait(20)
	_check(game._timer.visible and game._timer.left == left, "la pausa detiene el reloj")
	await _press("up")
	_check(_focused_text() == "Abandonar partida", "el foco no escapa de la pausa")
	await _shoot("pausa")
	await _press("accept")
	await _press("back")
	_check(_focused_text() == "Seguir jugando", "volver sale de la confirmación")
	await _press("back")
	_check(not game._pause.visible and _focus() is PactView, "cerrar la pausa recupera el foco")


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
	return "ronda %d, pacto %s, reemplazo %s" % [game.manager.round_number,
		c.pact.title() if c.pact != null else "-", c._replace_row.visible]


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
