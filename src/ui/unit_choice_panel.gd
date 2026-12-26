class_name UnitChoicePanel
extends VBoxContainer
## Elegir 1 unidad entre 3: capitán inicial y refuerzos.

signal chosen(index: int)
## El foco pasó a otro candidato.
signal highlighted(index: int)

var _buttons: Array[Button] = []


func open(options: Array[UnitState], verb: String) -> void:
	UITheme.clear(self)
	_buttons.clear()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 58)
	add_child(row)
	for i in options.size():
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 8)
		var panel := UnitPanel.new()
		panel.show_unit(options[i], null, true)
		panel.pressed.connect(func(_unit: UnitState) -> void: choose(i))
		column.add_child(panel)
		var button := UITheme.button(verb, choose.bind(i), 0, "card_pick_1")
		button.focus_entered.connect(func() -> void:
			if Nav.uses_focus():
				UITheme.bounce_to(panel, 1.05)
				highlighted.emit(i))
		button.focus_exited.connect(func() -> void: UITheme.bounce_to(panel, 1.0))
		column.add_child(button)
		_buttons.append(button)
		row.add_child(column)
	show()
	Nav.row(_buttons)
	nav_focus()


func choose(index: int) -> void:
	if not visible or index >= _buttons.size():
		return
	hide()
	chosen.emit(index)


func nav_focus() -> bool:
	Nav.focus(_buttons[0])
	return true
