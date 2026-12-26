class_name CardPanel
extends Control
## Una unidad subió de nivel: elige 1 de 3 pactos para ella, y qué habilidad reemplazar si hace falta.

signal confirmed
signal selection_changed

const TOP := 76.0
const GAP := 22.0

var unit: UnitState
var pact: Pact
var replace_index := 0
var _row := Control.new()
var _bar := VBoxContainer.new()
var _replace_row := HBoxContainer.new()
var _confirm: Button
## El jugador ya decidió qué habilidad reemplazar.
var _replace_chosen := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_row)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	add_child(_bar)
	var actions := HBoxContainer.new()
	for row: HBoxContainer in [_replace_row, actions]:
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 18)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_child(row)
	_confirm = UITheme.button("", confirmed.emit, 290, "")
	actions.add_child(_confirm)
	resized.connect(_arrange)


func open(offer: Array[Pact], target: UnitState) -> void:
	unit = target
	UITheme.clear(_row)
	for i in offer.size():
		var view := PactView.new(offer[i])
		view.pressed.connect(_pick.bind(offer[i]))
		_row.add_child(view)
		view.deal(i * 0.09)
	_clear_choice()
	show()
	Nav.row(_row.get_children())
	_arrange()
	_refresh()
	nav_focus()


## La vista del pacto elegido, para animar sus cartas desde ahí.
func pact_view() -> PactView:
	for view: PactView in _row.get_children():
		if view.pact == pact:
			return view
	return null


## Falta decidir qué habilidad se pierde.
func is_replacing() -> bool:
	return pact != null and pact.boon.needs_replacement(unit) and not _replace_chosen


## Habilidad que se perdería con el pacto elegido; -1 si ninguna o todavía no se decidió.
func replaced() -> int:
	return replace_index if _replace_chosen else -1


## Elige el pacto por posición, para las teclas 1 a 3.
func pick_card_at(index: int) -> void:
	if index < _row.get_child_count():
		var view: PactView = _row.get_child(index)
		view.pressed.emit()


## Suelta el pacto elegido. Devuelve false si no había nada que deshacer.
func step_back() -> bool:
	if pact == null:
		return false
	var previous := pact_view()
	_clear_choice()
	_refresh()
	Nav.focus(previous)
	AudioDirector.play("click", -4.0, 0.8)
	return true


## Lleva el foco al siguiente paso: pacto, habilidad a reemplazar y confirmar.
func nav_focus() -> bool:
	if pact == null:
		Nav.focus(_row.get_child(0))
	elif is_replacing():
		Nav.focus(_replace_row.get_child(1))
	else:
		Nav.focus(_confirm)
	return true


## Se acabó el tiempo: respeta lo ya elegido y sortea lo que falta.
func finish_at_random(rng: RandomNumberGenerator) -> void:
	if pact == null:
		var view: PactView = _row.get_child(rng.randi_range(0, _row.get_child_count() - 1))
		pact = view.pact
	if is_replacing():
		replace_index = rng.randi_range(0, unit.abilities.size() - 1)
		_replace_chosen = true
	_refresh()
	confirmed.emit()


func _pick(choice: Pact) -> void:
	_clear_choice()
	pact = choice
	_refresh()
	nav_focus()


func _clear_choice() -> void:
	pact = null
	replace_index = 0
	_replace_chosen = false


func _refresh() -> void:
	for view: PactView in _row.get_children():
		view.selected = view.pact == pact
		view.modulate.a = 1.0 if pact == null or view.pact == pact else 0.6
	UITheme.clear(_replace_row)
	_replace_row.visible = is_replacing()
	if is_replacing():
		_replace_row.add_child(UITheme.title("Reemplaza a:", 16))
		for i in unit.abilities.size():
			_replace_row.add_child(UITheme.button(GameData.ability(unit.abilities[i]).display_name, func() -> void:
				replace_index = i
				_replace_chosen = true
				_refresh()
				nav_focus()))
		Nav.row(_replace_row.get_children().slice(1))
	_confirm.disabled = pact == null or is_replacing()
	_confirm.focus_mode = Control.FOCUS_NONE if _confirm.disabled else Control.FOCUS_ALL
	_confirm.text = "Elige un pacto" if pact == null else ("Elige qué reemplazar" if is_replacing() else "¡Trato hecho!")
	selection_changed.emit()


func _arrange() -> void:
	var count := _row.get_child_count()
	var left := (size.x - count * PactView.PACT_SIZE.x - (count - 1) * GAP) / 2.0
	for i in count:
		_row.get_child(i).position = Vector2(left + i * (PactView.PACT_SIZE.x + GAP), TOP)
	_bar.position.y = TOP + PactView.PACT_SIZE.y + 12.0
