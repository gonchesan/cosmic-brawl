class_name PauseMenu
extends Control
## Pausa con opciones. Abandonar pide confirmación.

signal quit_confirmed
signal closed

var _center := CenterContainer.new()
var _in_submenu := false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(UITheme.INK, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_center)
	hide()


func open() -> void:
	get_tree().paused = true
	show()
	_show_main()


func close() -> void:
	hide()
	get_tree().paused = false
	closed.emit()


func nav_focus() -> bool:
	if _center.get_child(0) is OptionsPanel:
		return _center.get_child(0).nav_focus()
	Nav.focus(_center.find_children("*", "Button", true, false)[0])
	return true


func _exit_tree() -> void:
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("game_back") and _in_submenu:
		get_viewport().set_input_as_handled()
		_show_main()
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("game_pause"):
		get_viewport().set_input_as_handled()
		close()


func _show_main() -> void:
	_in_submenu = false
	_show_panel("Pausa", "", [
		UITheme.button("Seguir jugando", close), UITheme.button("Opciones", _show_options),
		UITheme.button("Abandonar partida", _show_confirm)])


func _show_confirm() -> void:
	_in_submenu = true
	_show_panel("¿Abandonar la partida?", "Se pierde el progreso de esta partida.", [
		UITheme.button("Seguir jugando", close), UITheme.button("Sí, abandonar", quit_confirmed.emit)])


func _show_options() -> void:
	_in_submenu = true
	UITheme.clear(_center)
	var options := OptionsPanel.new()
	options.closed.connect(_show_main)
	_center.add_child(options)


func _show_panel(title: String, text: String, buttons: Array) -> void:
	UITheme.clear(_center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 380
	panel.add_theme_stylebox_override("panel", UITheme.box(UITheme.PAPER, UITheme.INK, 22, 6))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	var heading := UITheme.label(title, 26, UITheme.TEXT, true)
	heading.add_theme_font_override("font", UITheme.heading_font())
	column.add_child(heading)
	if not text.is_empty():
		column.add_child(UITheme.label(text, 15, UITheme.MUTED, true))
	for button: Button in buttons:
		column.add_child(button)
	_center.add_child(panel)
	Nav.trap(buttons)
	nav_focus()
