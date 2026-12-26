class_name LifeTable
extends PanelContainer
## Líquido de los 8 equipos: es a la vez vida, costo de los clones y puntaje. Durante el combate
## se actualiza en vivo. Las barras cambian con rastro y las filas se reordenan.

const ROW_HEIGHT := 33.0
const HEADING := 24.0
const SORT_SECONDS := 0.6


class Row:
	extends Control
	var team: TeamState
	var life := 0
	var shown_life := 0.0
	var trail_life := 0.0
	var goal := 0.0
	## Cayó en la ronda en curso.
	var is_out := false
	## Lo que llena la barra: 100, o más si alguien lo superó.
	var full := 100.0

	func _process(delta: float) -> void:
		if shown_life == life and trail_life == life:
			return
		shown_life = move_toward(shown_life, life, delta * 90.0)
		trail_life = move_toward(trail_life, maxf(shown_life, life), delta * 26.0)
		queue_redraw()

	func _draw() -> void:
		modulate.a = 0.45 if team.placement > 0 else (0.6 if is_out else 1.0)
		var font := UITheme.heading_font()
		if team.is_player:
			draw_style_box(UITheme.box(Color(0.70, 0.95, 0.90), FightHud.FLUID.darkened(0.45), 0), Rect2(-6, -3, size.x + 12, ROW_HEIGHT + 1))
		# Carita del equipo.
		draw_circle(Vector2(11, 14), 11, UITheme.INK, true, -1.0, true)
		draw_circle(Vector2(11, 14), 9, team.color, true, -1.0, true)
		for x: float in [7.5, 14.5]:
			draw_circle(Vector2(x, 12), 3.2, Color.WHITE, true, -1.0, true)
			draw_circle(Vector2(x, 12.6), 1.5, UITheme.INK, true, -1.0, true)
		if is_out:
			for x: float in [-1.0, 1.0]:
				draw_line(Vector2(11 - 9 * x, 5), Vector2(11 + 9 * x, 23), UITheme.BAD, 4.0, true)
		draw_string(font, Vector2(27, 13), team.display_name, HORIZONTAL_ALIGNMENT_LEFT, size.x - 60, 13, UITheme.INK)
		var value := "%d.º" % team.placement if team.placement > 1 else str(roundi(shown_life))
		draw_string(font, Vector2(size.x - 40, 14), value, HORIZONTAL_ALIGNMENT_RIGHT, 40, 15, UITheme.INK)
		var bar := Rect2(28, 19, size.x - 30, 6)
		draw_rect(bar.grow(1.5), UITheme.INK)
		draw_rect(bar, UITheme.PAPER_DARK)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * minf(trail_life / full, 1.0), 6)), Color(1.0, 0.45, 0.35))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * minf(shown_life / full, 1.0), 6)), team.color)


var _area := Control.new()
var _rows: Dictionary[int, Row] = {}
var _sim: CombatSim
var _sides: Array[TeamState] = []
var _until_sort := 0.0


func _init() -> void:
	_area.custom_minimum_size = Vector2(178, HEADING + ROW_HEIGHT * 8)
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.draw.connect(func() -> void:
		IconView.draw_icon(_area, &"clone", Rect2(2, 0, 18, 18), FightHud.FLUID.darkened(0.25))
		_area.draw_string(UITheme.heading_font(), Vector2(27, 14), "Líquido", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.INK))
	add_child(_area)
	add_theme_stylebox_override("panel", UITheme.box(UITheme.PAPER, UITheme.INK, 12, 4))


## Muestra el líquido guardado de cada equipo y deja de mirar el combate.
func refresh(manager: MatchManager) -> void:
	_sim = null
	for team in manager.teams:
		if not _rows.has(team.id):
			var made := Row.new()
			made.team = team
			made.shown_life = team.life
			made.trail_life = team.life
			made.size = Vector2(178, ROW_HEIGHT)
			made.position.y = -1.0
			made.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_area.add_child(made)
			_rows[team.id] = made
		_rows[team.id].life = team.life
		_rows[team.id].is_out = false
	_sort()


## Sigue en vivo el líquido del combate. `sides` son los equipos en el orden de sus lados.
func watch(sim: CombatSim, sides: Array[TeamState]) -> void:
	_sim = sim
	_sides = sides


func _process(delta: float) -> void:
	if _sim == null:
		return
	for i in _sides.size():
		var row := _rows[_sides[i].id]
		row.life = _sim.sides[i].fluid
		if row.is_out != (_sim.sides[i].out_tick > 0):
			row.is_out = not row.is_out
			row.queue_redraw()
	_until_sort -= delta
	if _until_sort <= 0.0:
		_until_sort = SORT_SECONDS
		_sort()


func _sort() -> void:
	var order := _rows.values()
	order.sort_custom(func(a: Row, b: Row) -> bool:
		if a.team.placement != b.team.placement:
			return a.team.placement < b.team.placement
		return a.life > b.life if a.life != b.life else a.team.id < b.team.id)
	var full := maxf(GameData.balance.team_life, order.map(func(row: Row) -> int: return row.life).max())
	for i in order.size():
		var row: Row = order[i]
		row.full = full
		row.queue_redraw()
		var goal := HEADING + i * ROW_HEIGHT
		if row.position.y < 0.0:
			row.position.y = goal
		elif row.goal != goal and is_inside_tree():
			row.create_tween().tween_property(row, "position:y", goal, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		row.goal = goal
