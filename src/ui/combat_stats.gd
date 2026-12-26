class_name CombatStats
extends PanelContainer
## Daño y curación de cada unidad propia. Crece con lo que se ve del combate.

const WIDTH := 236.0
const ROW_HEIGHT := 28.0
const HEADING_HEIGHT := 24.0
const HEAL_COLUMN := 46.0
const DAMAGE_COLUMN := 48.0


class Row:
	extends Control
	var unit: UnitState
	var damage := 0.0
	var healing := 0.0
	## Mayor daño del equipo: el largo de la barra.
	var highest := 1.0
	var goal := 0.0
	var _shown := 0.0

	func _process(delta: float) -> void:
		var blend := 1.0 - exp(-10.0 * delta)
		position.y = lerpf(position.y, goal, blend)
		_shown = lerpf(_shown, damage / highest, blend)
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2(9, 12), 9, UITheme.CAPTAIN if unit.is_captain else UITheme.INK, true, -1.0, true)
		draw_circle(Vector2(9, 12), 6.5, unit.species.color, true, -1.0, true)
		var numbers := size.x - HEAL_COLUMN - DAMAGE_COLUMN
		draw_string(get_theme_default_font(), Vector2(23, 11), unit.species.display_name, HORIZONTAL_ALIGNMENT_LEFT, numbers - 23, 11,
			UITheme.CAPTAIN if unit.is_captain else UITheme.INK)
		var bar := Rect2(24, 16, numbers - 28, 6)
		draw_rect(bar.grow(1.5), UITheme.INK)
		draw_rect(bar, UITheme.PAPER_DARK)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * _shown, bar.size.y)), IconView.STAT_COLORS[Stats.ATTACK])
		var font := UITheme.heading_font()
		draw_string(font, Vector2(numbers, 18), str(roundi(damage)), HORIZONTAL_ALIGNMENT_RIGHT, DAMAGE_COLUMN, 14, UITheme.INK)
		draw_string(font, Vector2(size.x - HEAL_COLUMN, 18), str(roundi(healing)) if healing > 0.0 else "–",
			HORIZONTAL_ALIGNMENT_RIGHT, HEAL_COLUMN, 14, UITheme.GOOD if healing > 0.0 else UITheme.MUTED)


## Nombre del equipo y títulos de las columnas.
class Heading:
	extends Control
	var text := ""
	var color := Color.WHITE

	func _draw() -> void:
		draw_circle(Vector2(9, 11), 6, UITheme.INK, true, -1.0, true)
		draw_circle(Vector2(9, 11), 4, color, true, -1.0, true)
		draw_string(UITheme.heading_font(), Vector2(23, 16), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 23 - HEAL_COLUMN - DAMAGE_COLUMN, 13, UITheme.INK)
		IconView.draw_icon(self, &"attack", Rect2(size.x - HEAL_COLUMN - 16, 3, 15, 15), IconView.STAT_COLORS[Stats.ATTACK])
		IconView.draw_icon(self, &"jelly", Rect2(size.x - 16, 3, 15, 15), UITheme.GOOD)


var _area := Control.new()
## El equipo propio va primero en el simulador: la fila i es el combatiente i.
var _rows: Array[Row] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_area)
	add_theme_stylebox_override("panel", UITheme.box(UITheme.PAPER, UITheme.INK, 10, 4))
	hide()


func open(team: TeamState) -> void:
	UITheme.clear(_area)
	_rows.clear()
	var heading := Heading.new()
	heading.text = team.display_name
	heading.color = team.color
	_place(heading, 0.0, HEADING_HEIGHT)
	for unit in team.units:
		var row := Row.new()
		row.unit = unit
		row.goal = HEADING_HEIGHT + _rows.size() * ROW_HEIGHT
		_place(row, row.goal, ROW_HEIGHT)
		_rows.append(row)
	_area.custom_minimum_size = Vector2(WIDTH, HEADING_HEIGHT + _rows.size() * ROW_HEIGHT)
	show()


func add_damage(credits: Dictionary) -> void:
	for index: int in credits:
		if index < _rows.size():
			_rows[index].damage += credits[index]
	_sort()


func add_healing(credits: Dictionary) -> void:
	for index: int in credits:
		if index < _rows.size():
			_rows[index].healing += credits[index]


func _place(node: Control, y: float, height: float) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.size = Vector2(WIDTH, height)
	node.position.y = y
	_area.add_child(node)


func _sort() -> void:
	var order := _rows.duplicate()
	order.sort_custom(func(a: Row, b: Row) -> bool:
		return a.damage > b.damage if a.damage != b.damage else _rows.find(a) < _rows.find(b))
	for i in order.size():
		order[i].goal = HEADING_HEIGHT + i * ROW_HEIGHT
		order[i].highest = maxf(order[0].damage, 1.0)
