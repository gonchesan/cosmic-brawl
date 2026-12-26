class_name CardPanel
extends Control
## Tres pactos y su confirmación. Al elegir uno, se aparta a la derecha para dejar ver el
## tablero, y la unidad que lo recibe se elige en las fichas o en el tablero.

signal confirmed
signal selection_changed
## Con teclado o mando, el foco debe pasar a las fichas de unidades.
signal unit_focus_requested
## Se apartaron o volvieron las cartas.
signal peek_changed(active: bool)

const TOP := 76.0
const GAP := 22.0
const MARGIN := 24.0

var pact: Pact
var unit: UnitState
var replace_index := 0
var _team: TeamState
var _row := Control.new()
var _bar := VBoxContainer.new()
var _replace_row := HBoxContainer.new()
var _actions := HBoxContainer.new()
var _confirm: Button
var _peek: Button
var _peeking := false
## El jugador ya decidió qué habilidad reemplazar.
var _replace_chosen := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_row)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_theme_constant_override("separation", 10)
	_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	add_child(_bar)
	for row: HBoxContainer in [_actions, _replace_row]:
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 18)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_child(row)
	_confirm = UITheme.button("", confirmed.emit, 290, "")
	_actions.add_child(_confirm)
	_peek = UITheme.button("Ver tablero", toggle_peek, 130)
	_actions.add_child(_peek)
	# Tiene su propia tecla: así no se cruza en el camino del foco.
	_peek.focus_mode = Control.FOCUS_NONE
	resized.connect(_arrange)


func open(offer: Array[Pact], team: TeamState) -> void:
	_team = team
	pact = null
	unit = null
	_clear_replacement()
	_peeking = false
	UITheme.clear(_row)
	for i in offer.size():
		var view := PactView.new(offer[i])
		view.pressed.connect(_pick_card.bind(offer[i]))
		_row.add_child(view)
		view.deal(i * 0.09)
	show()
	Nav.row(_row.get_children())
	Nav.row([_confirm])
	_refresh()
	nav_focus()


## La vista del pacto elegido, para animar sus mitades desde ahí.
func pact_view() -> PactView:
	for view: PactView in _row.get_children():
		if view.pact == pact:
			return view
	return null


func pick_unit(candidate: UnitState) -> void:
	if not visible or pact == null or not _team.units.has(candidate) or not pact.can_apply(candidate):
		return
	unit = candidate
	_clear_replacement()
	AudioDirector.play("click", 0.0, 1.2)
	_refresh()
	nav_focus()


## Se acabó el tiempo: respeta lo ya elegido y sortea lo que falta.
func finish_at_random(rng: RandomNumberGenerator) -> void:
	if _peeking:
		toggle_peek()
	if pact == null:
		pact = (_row.get_child(rng.randi_range(0, _row.get_child_count() - 1)) as PactView).pact
	if unit == null:
		var targets := CardSystem.valid_targets(pact, _team)
		unit = targets[rng.randi_range(0, targets.size() - 1)]
	if pact.boon.needs_replacement(unit) and not _replace_chosen:
		replace_index = rng.randi_range(0, unit.abilities.size() - 1)
		_replace_chosen = true
	_refresh()
	confirmed.emit()


func _pick_card(choice: Pact) -> void:
	pact = choice
	if unit != null and not pact.can_apply(unit):
		unit = null
	_clear_replacement()
	_refresh()
	nav_focus()


func _clear_replacement() -> void:
	replace_index = 0
	_replace_chosen = false


## Con las cartas al centro muestra el tablero; con una elegida, vuelve a las tres.
func toggle_peek() -> void:
	if pact != null:
		_return_to_offer()
		return
	_peeking = not _peeking
	_refresh()
	peek_changed.emit(_peeking)
	if not _peeking:
		nav_focus()


func is_peeking() -> bool:
	return visible and _peeking


## Elige la carta por posición, para las teclas 1 a 3.
func pick_card_at(index: int) -> void:
	if not _peeking and index < _row.get_child_count():
		var view: PactView = _row.get_child(index)
		view.pressed.emit()


## Un paso atrás: unidad, después carta. Devuelve false si no había nada que deshacer.
func step_back() -> bool:
	if _peeking:
		toggle_peek()
		return true
	if pact == null:
		return false
	if unit != null:
		unit = null
		_refresh()
		nav_focus()
	else:
		_return_to_offer()
	AudioDirector.play("click", -4.0, 0.8)
	return true


## Lleva el foco al siguiente paso: carta, unidad, habilidad a reemplazar y confirmar.
func nav_focus() -> bool:
	if _peeking:
		return false
	if pact == null:
		Nav.focus(_row.get_child(0))
	elif unit == null:
		unit_focus_requested.emit()
	elif _replace_row.visible and not _replace_chosen:
		Nav.focus(_replace_row.get_child(1))
	else:
		Nav.focus(_confirm)
	return true


func _return_to_offer() -> void:
	var previous := pact_view()
	pact = null
	unit = null
	_refresh()
	Nav.focus(previous)


func _refresh() -> void:
	UITheme.clear(_replace_row)
	if unit != null and pact.boon.needs_replacement(unit):
		_replace_row.add_child(UITheme.title("Reemplaza a:", 16))
		for i in unit.abilities.size():
			var button := UITheme.button(GameData.ability(unit.abilities[i]).display_name, func() -> void:
				replace_index = i
				_replace_chosen = true
				_refresh()
				nav_focus())
			button.modulate = Color.WHITE if i == replace_index else Color(0.72, 0.7, 0.72)
			_replace_row.add_child(button)
		Nav.row(_replace_row.get_children().slice(1))
	_row.visible = not _peeking
	_confirm.visible = not _peeking
	_replace_row.visible = _replace_row.get_child_count() > 0 and not _peeking
	_peek.text = "Volver a las cartas" if _peeking or pact != null else "Ver tablero"
	_confirm.disabled = unit == null
	_confirm.focus_mode = Control.FOCUS_NONE if unit == null else Control.FOCUS_ALL
	if pact == null:
		_confirm.text = "Elige una carta"
	elif unit == null:
		_confirm.text = "Elige una unidad"
	else:
		_confirm.text = "Aplicar a %s" % unit.species.display_name
	_arrange()
	selection_changed.emit()


## Las tres al centro para elegir; solo la elegida, a la derecha, para asignarla.
func _arrange() -> void:
	var count := _row.get_child_count()
	var picking := pact == null
	var left := (size.x - count * PactView.PACT_SIZE.x - (count - 1) * GAP) / 2.0
	for i in count:
		var view: PactView = _row.get_child(i)
		view.visible = picking or view.pact == pact
		view.selected = view.pact == pact
		view.focus_mode = Control.FOCUS_ALL if picking else Control.FOCUS_NONE
		view.position = Vector2(left + i * (PactView.PACT_SIZE.x + GAP) if picking
			else size.x - MARGIN - PactView.PACT_SIZE.x, TOP)
	_bar.position.y = TOP + PactView.PACT_SIZE.y + 12.0 if picking and not _peeking else TOP
