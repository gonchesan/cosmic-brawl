class_name LifeTable
extends PanelContainer
## Vida de los 8 equipos. Las barras bajan con rastro y las filas se reordenan.

const ROW_HEIGHT := 33.0


class Row:
	extends Control
	var team: TeamState
	## Copia tomada en refresh(): el combate ya está resuelto mientras se reproduce.
	var life := 0
	var shown_life := 0.0
	var trail_life := 0.0
	var is_rival := false

	func _process(delta: float) -> void:
		if shown_life == life and trail_life == life:
			return
		shown_life = move_toward(shown_life, life, delta * 90.0)
		trail_life = move_toward(trail_life, maxf(shown_life, life), delta * 26.0)
		queue_redraw()

	func _draw() -> void:
		var alive := life > 0
		modulate.a = 1.0 if alive or shown_life > 0.0 else 0.45
		var font := UITheme.heading_font()
		if is_rival and alive:
			draw_style_box(UITheme.box(Color(1.0, 0.72, 0.60), UITheme.BAD, 0), Rect2(-5, -2, size.x + 10, ROW_HEIGHT - 1))
		elif team.is_player:
			draw_style_box(UITheme.box(Color(0.78, 0.90, 1.0), Color.TRANSPARENT, 0), Rect2(-5, -2, size.x + 10, ROW_HEIGHT - 1))
		# Carita del equipo.
		draw_circle(Vector2(11, 14), 11, UITheme.INK, true, -1.0, true)
		draw_circle(Vector2(11, 14), 9, team.color, true, -1.0, true)
		for x: float in [7.5, 14.5]:
			draw_circle(Vector2(x, 12), 3.2, Color.WHITE, true, -1.0, true)
			draw_circle(Vector2(x, 12.6), 1.5, UITheme.INK, true, -1.0, true)
		draw_string(font, Vector2(27, 13), team.display_name, HORIZONTAL_ALIGNMENT_LEFT, size.x - 60, 13, UITheme.INK)
		var value := str(roundi(shown_life)) if alive or shown_life > 0.0 else "%d.º" % team.placement
		draw_string(font, Vector2(size.x - 40, 14), value, HORIZONTAL_ALIGNMENT_RIGHT, 40, 15, UITheme.INK)
		var bar := Rect2(28, 19, size.x - 30, 6)
		draw_rect(bar.grow(1.5), UITheme.INK)
		draw_rect(bar, UITheme.PAPER_DARK)
		var full := float(GameData.balance.team_life)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * minf(trail_life / full, 1.0), 6)), Color(1.0, 0.45, 0.35))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * minf(shown_life / full, 1.0), 6)), team.color)


var _area := Control.new()
var _rows: Dictionary = {}


func _init() -> void:
	_area.custom_minimum_size = Vector2(178, ROW_HEIGHT * 8)
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_area)
	add_theme_stylebox_override("panel", UITheme.box(UITheme.PAPER, UITheme.INK, 12, 4))


func refresh(manager: MatchManager) -> void:
	var order := manager.teams.duplicate()
	order.sort_custom(func(a: TeamState, b: TeamState) -> bool:
		if a.life != b.life:
			return a.life > b.life
		return a.placement < b.placement if a.placement != b.placement else a.id < b.id)
	var pairing := manager.pairing_of(manager.player())
	for i in order.size():
		var team: TeamState = order[i]
		var goal := Vector2(0, i * ROW_HEIGHT)
		if not _rows.has(team.id):
			var made := Row.new()
			made.team = team
			made.shown_life = team.life
			made.trail_life = team.life
			made.size = Vector2(178, ROW_HEIGHT)
			made.position = goal
			made.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_area.add_child(made)
			_rows[team.id] = made
		var row: Row = _rows[team.id]
		row.life = team.life
		row.is_rival = pairing != null and pairing.away == team
		row.queue_redraw()
		if row.position != goal and is_inside_tree():
			row.create_tween().tween_property(row, "position", goal, 0.45).set_delay(0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
