extends Control
## Raíz del juego: alterna entre menú, partida y resultado.

const MATCH_SCENE := preload("res://scenes/match.tscn")

var _screen: Node
var _curtain := ColorRect.new()


func _ready() -> void:
	theme = UITheme.build()
	add_child(AudioDirector.new())
	add_child(Nav.new())
	Settings.load_file()
	_curtain.color = UITheme.INK
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_curtain)
	_show_menu()


func _show_menu() -> void:
	var menu := MainMenu.new()
	menu.play_requested.connect(_start_match)
	_swap(menu)


func _start_match(match_seed: int) -> void:
	var game: MatchScreen = MATCH_SCENE.instantiate()
	game.manager = MatchManager.new(match_seed)
	game.finished.connect(_show_result.bind(game.manager))
	game.quit_requested.connect(_show_menu)
	_swap(game)


func _show_result(manager: MatchManager) -> void:
	var result := ResultScreen.new()
	result.again_requested.connect(func() -> void: _start_match(randi() % 1000000))
	result.menu_requested.connect(_show_menu)
	_swap(result)
	result.open(manager)


## Cambia de pantalla bajo un telón breve que no bloquea los clics.
func _swap(next: Node) -> void:
	if _screen != null:
		remove_child(_screen)
		_screen.queue_free()
	_screen = next
	add_child(next)
	move_child(_curtain, -1)
	_curtain.modulate.a = 1.0
	_curtain.create_tween().tween_property(_curtain, "modulate:a", 0.0, 0.35)
