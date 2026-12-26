class_name MainMenu
extends Control
## Portada: el título sobre una escena viva del juego.

signal play_requested(match_seed: int)

var _seed_input := LineEdit.new()
var _board := BoardView.new()
var _column := VBoxContainer.new()
var _options: OptionsPanel
var _title: Label
var _play_button: Button
var _hints := HintBar.new()
var _next_show := 1.6
var _time := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	add_to_group(Nav.GROUP)
	add_child(_board)
	add_child(UITheme.vignette())
	_board.camera.cut_to(&"menu")
	_show_lineup()
	_column.add_theme_constant_override("separation", 14)
	_column.custom_minimum_size.x = 400
	_column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 70)
	_column.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_column)
	_title = UITheme.title("Cosmic Brawl", 78, UITheme.ACCENT)
	_column.add_child(_title)
	_column.add_child(UITheme.title("Ningún equipo crece gratis", 20))
	_column.add_child(UITheme.title("Ocho equipos en la misma arena: gana el último en pie.\nMatar te da líquido y clonar lo gasta. Si se acaba, quedas fuera.", 15))
	var play := UITheme.button("¡A pelear!", _on_play, 0, "ready")
	play.custom_minimum_size.y = 62
	play.add_theme_font_size_override("font_size", 28)
	_play_button = play
	var options := UITheme.button("Opciones", _open_options)
	var quit := UITheme.button("Salir", func() -> void: get_tree().quit())
	for button: Button in [play, options, quit]:
		_column.add_child(button)
	_seed_input.placeholder_text = "Semilla (opcional, para repetir una partida)"
	_seed_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(_seed_input)
	_column.add_child(UITheme.title("Se juega con mouse, teclado o mando", 13))
	Nav.trap([play, options, quit, _seed_input])
	_hints.attach(self)
	nav_focus()
	AudioDirector.set_mood(AudioDirector.Mood.CALM)


func _show_lineup() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ids := GameData.SPECIES_IDS.duplicate()
	ids.shuffle()
	var units: Array[UnitState] = []
	for i in 4:
		var unit := UnitGenerator.generate(rng, GameData.balance.minion_points, i, i == 1)
		unit.species = GameData.species(ids[i])
		units.append(unit)
	_board.show_lineup(units, Color(0.25, 0.62, 0.98), 0.7, 1.7)


func _process(delta: float) -> void:
	_time += delta
	_hints.set_hints([[&"move", "Moverse"], [&"ui_accept", "Elegir"]] + ([[&"game_back", "Volver"]] if _options != null else []))
	_title.pivot_offset = _title.size / 2.0
	_title.rotation = sin(_time * 1.6) * 0.025 - 0.03
	if _time > _next_show:
		_next_show = _time + randf_range(0.9, 1.8)
		var view: UnitView = _board.views.pick_random()
		if randf() < 0.5:
			view.celebrate()
		else:
			view.play_attack()


func _open_options() -> void:
	_column.hide()
	_options = OptionsPanel.new()
	_options.closed.connect(func() -> void:
		_options.queue_free()
		_options = null
		_column.show()
		nav_focus())
	add_child(_options)
	_options.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 70)
	_options.grow_vertical = Control.GROW_DIRECTION_BOTH


func nav_focus() -> bool:
	if _options != null:
		return _options.nav_focus()
	Nav.focus(_play_button)
	return true


func _on_play() -> void:
	var text := _seed_input.text.strip_edges()
	if text.is_empty():
		play_requested.emit(randi() % 1000000)
	else:
		play_requested.emit(int(text) if text.is_valid_int() else absi(hash(text)))
