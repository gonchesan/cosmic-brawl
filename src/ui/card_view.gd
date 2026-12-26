class_name CardView
extends Control
## Media carta que vuela hasta su unidad, y el emblema que comparte con PactView.

const CARD_SIZE := Vector2(120, 120)

var card: Card


func _init(shown: Card) -> void:
	card = shown
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	pivot_offset = CARD_SIZE / 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Vuela hasta la unidad elegida y se libera.
func fly_to(target: Vector2, delay: float, on_arrive: Callable) -> void:
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_property(self, "global_position", target - CARD_SIZE / 2.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(self, "scale", Vector2.ONE * 0.12, 0.32).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(self, "rotation", 0.5, 0.32)
	tween.tween_callback(on_arrive)
	tween.tween_callback(queue_free)


func _draw() -> void:
	draw_style_box(UITheme.box(UITheme.PAPER, UITheme.INK, 0, 5), Rect2(Vector2.ZERO, CARD_SIZE))
	draw_rect(Rect2(5, 5, CARD_SIZE.x - 10, CARD_SIZE.y - 10), tone(card).lightened(0.62))
	draw_emblem(self, card, CARD_SIZE / 2.0, 0.0)


static func tone(shown: Card) -> Color:
	return UITheme.BAD if shown.is_drawback() else UITheme.GOOD


## Ícono sobre un sol de rayos anchos para la mejora, o de púas finas para la desventaja.
static func draw_emblem(canvas: CanvasItem, shown: Card, center: Vector2, spin: float) -> void:
	var is_drawback := shown.is_drawback()
	var color := tone(shown)
	var spikes := 14 if is_drawback else 8
	var half := 0.12 if is_drawback else 0.2
	var tip := 0.01 if is_drawback else 0.17
	for i in spikes:
		var angle := (-spin if is_drawback else spin) + TAU * i / spikes
		canvas.draw_colored_polygon(PackedVector2Array([
			center + Vector2.from_angle(angle - half) * 28, center + Vector2.from_angle(angle - tip) * 41,
			center + Vector2.from_angle(angle + tip) * 41, center + Vector2.from_angle(angle + half) * 28,
		]), color.lightened(0.2))
	canvas.draw_circle(center, 31, UITheme.INK, true, -1.0, true)
	canvas.draw_circle(center, 28, color, true, -1.0, true)
	var icon: StringName = IconView.STAT_KEYS[shown.stat] if shown.stat >= 0 else shown.ref_id
	IconView.draw_icon(canvas, icon, Rect2(center - Vector2(17, 17), Vector2(34, 34)), Color.WHITE)
