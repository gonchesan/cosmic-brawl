class_name IconView
extends Control
## Íconos vectoriales de stats, habilidades y desventajas, dibujados en un cuadro de 0 a 1.

const STAT_KEYS: Array[StringName] = [&"hp", &"attack", &"defense", &"speed", &"energy"]
const STAT_COLORS: Array[Color] = [
	Color(0.92, 0.27, 0.32), Color(0.96, 0.55, 0.15), Color(0.28, 0.55, 0.88), Color(0.95, 0.76, 0.10),
	Color(0.62, 0.36, 0.90)]

var key: StringName
var color := Color.WHITE
var background := Color.TRANSPARENT


static func create(icon: StringName, size_px: float, tone: Color, back := Color.TRANSPARENT) -> IconView:
	var node := IconView.new()
	node.key = icon
	node.color = tone
	node.background = back
	node.custom_minimum_size = Vector2.ONE * size_px
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## Chapa circular para habilidades y desventajas.
static func badge(id: StringName, size_px: float, is_drawback: bool) -> IconView:
	return create(id, size_px, Color.WHITE, UITheme.BAD if is_drawback else UITheme.GOOD)


func _draw() -> void:
	var side := minf(size.x, size.y)
	var box := Rect2((size - Vector2.ONE * side) / 2.0, Vector2.ONE * side)
	if background.a > 0.0:
		draw_circle(box.get_center(), side / 2.0, UITheme.INK, true, -1.0, true)
		draw_circle(box.get_center(), side / 2.0 - maxf(side * 0.06, 1.5), background, true, -1.0, true)
		box = box.grow(-side * 0.2)
	draw_icon(self, key, box, color)


static func draw_icon(canvas: CanvasItem, icon: StringName, box: Rect2, tone: Color) -> void:
	var dark := UITheme.INK
	match icon:
		&"hp":
			_dot(canvas, box, Vector2(0.29, 0.34), 0.25, tone)
			_dot(canvas, box, Vector2(0.71, 0.34), 0.25, tone)
			_shape(canvas, box, [0.07, 0.46, 0.5, 0.3, 0.93, 0.46, 0.5, 0.95], tone)
		&"attack":
			_shape(canvas, box, [0.98, 0.02, 0.92, 0.3, 0.45, 0.72, 0.28, 0.55, 0.7, 0.08], tone)
			_stroke(canvas, box, [0.16, 0.48, 0.52, 0.84], tone, 0.11)
			_stroke(canvas, box, [0.33, 0.67, 0.08, 0.92], tone, 0.13)
		&"defense":
			_shape(canvas, box, [0.5, 0.02, 0.92, 0.16, 0.88, 0.58, 0.5, 0.98, 0.12, 0.58, 0.08, 0.16], tone)
		&"energy":
			_shape(canvas, box, [0.5, 0.0, 0.64, 0.36, 1.0, 0.5, 0.64, 0.64, 0.5, 1.0, 0.36, 0.64, 0.0, 0.5, 0.36, 0.36], tone)
		&"wrath", &"bastion", &"haste", &"life":
			_stroke(canvas, box, [0.2, 0.0, 0.2, 1.0], tone, 0.1)
			_shape(canvas, box, [0.26, 0.06, 0.96, 0.06, 0.78, 0.33, 0.96, 0.6, 0.26, 0.6], tone)
		&"team_heal", &"solo_heal":
			draw_icon(canvas, &"jelly", box, tone)
		&"team_power":
			draw_icon(canvas, &"attack", box, tone)
		&"team_shield":
			draw_icon(canvas, &"defense", box, tone)
		&"solo_rage":
			draw_icon(canvas, &"frenzy", box, tone)
		&"solo_reset":
			draw_icon(canvas, &"energy", box, tone)
		&"regroup":
			for corner: Array in [[0.0, 0.0, 0.4, 0.08, 0.08, 0.4], [1.0, 0.0, 0.92, 0.4, 0.6, 0.08], [0.0, 1.0, 0.08, 0.6, 0.4, 0.92], [1.0, 1.0, 0.6, 0.92, 0.92, 0.6]]:
				var tip := Vector2(lerpf(corner[0], 0.5, 0.75), lerpf(corner[1], 0.5, 0.75))
				var side := Vector2(corner[1] - 0.5, 0.5 - corner[0]) * (1.0 if corner[0] == corner[1] else -1.0) * 0.36
				var base := Vector2(lerpf(corner[0], 0.5, 0.2), lerpf(corner[1], 0.5, 0.2))
				_shape(canvas, box, [tip.x, tip.y, base.x + side.x, base.y + side.y, base.x - side.x, base.y - side.y], tone)
		&"advance":
			_shape(canvas, box, [0.5, 0.0, 0.95, 0.5, 0.68, 0.5, 0.68, 1.0, 0.32, 1.0, 0.32, 0.5, 0.05, 0.5], tone)
		&"defend":
			draw_icon(canvas, &"defense", box, tone)
		&"clone":
			_shape(canvas, box, [0.5, 0.0, 0.82, 0.5, 0.18, 0.5], tone)
			_dot(canvas, box, Vector2(0.5, 0.65), 0.34, tone)
		&"speed":
			_shape(canvas, box, [0.62, 0.0, 0.14, 0.56, 0.46, 0.56], tone)
			_shape(canvas, box, [0.38, 1.0, 0.86, 0.42, 0.54, 0.42], tone)
		&"charge":
			for x: float in [0.0, 0.42]:
				_shape(canvas, box, [x + 0.05, 0.1, x + 0.55, 0.5, x + 0.05, 0.9, x + 0.22, 0.5], tone)
		&"leap":
			canvas.draw_arc(_at(box, 0.45, 0.8), box.size.x * 0.4, PI, TAU - 0.25, 16, tone, box.size.x * 0.13, true)
			_shape(canvas, box, [0.62, 0.62, 1.0, 0.58, 0.86, 0.96], tone)
		&"shell":
			canvas.draw_arc(_at(box, 0.5, 0.5), box.size.x * 0.43, 0, TAU, 24, tone, box.size.x * 0.11, true)
			_shape(canvas, box, [0.5, 0.22, 0.74, 0.36, 0.74, 0.64, 0.5, 0.78, 0.26, 0.64, 0.26, 0.36], tone)
		&"taunt":
			_shape(canvas, box, [0.36, 0.0, 0.64, 0.0, 0.57, 0.64, 0.43, 0.64], tone)
			_dot(canvas, box, Vector2(0.5, 0.86), 0.12, tone)
		&"acid":
			_shape(canvas, box, [0.45, 0.0, 0.74, 0.5, 0.16, 0.5], tone)
			_dot(canvas, box, Vector2(0.45, 0.62), 0.31, tone)
			_dot(canvas, box, Vector2(0.88, 0.3), 0.1, tone)
			_dot(canvas, box, Vector2(0.92, 0.72), 0.07, tone)
		&"volley":
			_shape(canvas, box, [0.02, 0.18, 0.2, 0.02, 0.44, 0.62], tone)
			_shape(canvas, box, [0.38, 0.0, 0.62, 0.0, 0.5, 0.68], tone)
			_shape(canvas, box, [0.98, 0.18, 0.8, 0.02, 0.56, 0.62], tone)
			_dot(canvas, box, Vector2(0.5, 0.86), 0.12, tone)
		&"jelly":
			_shape(canvas, box, [0.36, 0.06, 0.64, 0.06, 0.64, 0.94, 0.36, 0.94], tone)
			_shape(canvas, box, [0.06, 0.36, 0.94, 0.36, 0.94, 0.64, 0.06, 0.64], tone)
		&"frenzy":
			_shape(canvas, box, [0.52, 0.0, 0.8, 0.42, 0.9, 0.7, 0.68, 0.97, 0.32, 0.97, 0.1, 0.7, 0.2, 0.36, 0.36, 0.5], tone)
			_shape(canvas, box, [0.5, 0.52, 0.66, 0.8, 0.5, 0.95, 0.34, 0.8], dark)
		&"slow_start":
			_stroke(canvas, box, [0.06, 0.42, 0.52, 0.42, 0.06, 0.94, 0.52, 0.94], tone, 0.12)
			_stroke(canvas, box, [0.6, 0.06, 0.94, 0.06, 0.6, 0.42, 0.94, 0.42], tone, 0.1)
		&"cracked_shell":
			draw_icon(canvas, &"defense", box, tone)
			_stroke(canvas, box, [0.58, 0.05, 0.4, 0.34, 0.62, 0.52, 0.42, 0.92], dark, 0.09)
		&"parasites":
			_dot(canvas, box, Vector2(0.5, 0.34), 0.32, tone)
			_dot(canvas, box, Vector2(0.5, 0.34), 0.13, dark)
			for x: float in [0.24, 0.5, 0.76]:
				_stroke(canvas, box, [x, 0.55, x - 0.08, 0.7, x + 0.08, 0.84, x, 0.98], tone, 0.1)
		&"scent":
			_dot(canvas, box, Vector2(0.5, 0.5), 0.13, tone)
			for radius: float in [0.28, 0.46]:
				for middle: float in [0.0, PI]:
					canvas.draw_arc(_at(box, 0.5, 0.5), box.size.x * radius, middle - 0.8, middle + 0.8, 12, tone, box.size.x * 0.1, true)
		&"pause":
			_shape(canvas, box, [0.15, 0.05, 0.42, 0.05, 0.42, 0.95, 0.15, 0.95], tone)
			_shape(canvas, box, [0.58, 0.05, 0.85, 0.05, 0.85, 0.95, 0.58, 0.95], tone)


static func _at(box: Rect2, x: float, y: float) -> Vector2:
	return box.position + Vector2(x, y) * box.size


static func _points(box: Rect2, flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		out.append(_at(box, flat[i], flat[i + 1]))
	return out


static func _shape(canvas: CanvasItem, box: Rect2, flat: Array, tone: Color) -> void:
	canvas.draw_colored_polygon(_points(box, flat), tone)


static func _stroke(canvas: CanvasItem, box: Rect2, flat: Array, tone: Color, width: float) -> void:
	canvas.draw_polyline(_points(box, flat), tone, box.size.x * width, true)


static func _dot(canvas: CanvasItem, box: Rect2, at: Vector2, radius: float, tone: Color) -> void:
	canvas.draw_circle(_at(box, at.x, at.y), box.size.x * radius, tone, true, -1.0, true)
