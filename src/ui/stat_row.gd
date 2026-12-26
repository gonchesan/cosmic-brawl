class_name StatRow
extends Control
## Un stat con ícono, barra y número. Anima el cambio que haría una carta.

var stat: int
var before: int
var after: int
var _shown: float


static func create(stat_index: int, value: int, new_value: int) -> StatRow:
	var row := StatRow.new()
	row.stat = stat_index
	row.before = value
	row.after = new_value
	row._shown = value
	row.custom_minimum_size = Vector2(0, 17)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


func _ready() -> void:
	set_process(after != before)
	if after != before:
		create_tween().tween_property(self, "_shown", float(after), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var color := IconView.STAT_COLORS[stat]
	IconView.draw_icon(self, IconView.STAT_KEYS[stat], Rect2(1, 2, 12, 12), color.darkened(0.1))
	var font := get_theme_default_font()
	draw_string(font, Vector2(18, 13), Stats.NAMES[stat], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.INK)
	var numbers := 48.0 if after != before else 20.0
	var bar := Rect2(78, 5, size.x - 78 - numbers - 4, 8)
	draw_rect(bar.grow(1.5), UITheme.INK)
	draw_rect(bar, UITheme.PAPER_DARK)
	var scale_x := bar.size.x / GameData.balance.stat_max
	draw_rect(Rect2(bar.position, Vector2(mini(before, after) * scale_x, bar.size.y)), color)
	var text := str(before)
	var tone := UITheme.INK
	if after != before:
		tone = UITheme.GOOD if after > before else UITheme.BAD
		var low := minf(before, _shown) if after > before else float(after)
		var high := _shown if after > before else float(before)
		var pulse := 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.008)
		draw_rect(Rect2(bar.position.x + low * scale_x, bar.position.y, maxf(high - low, 0.0) * scale_x, bar.size.y),
			Color(tone.lightened(0.25), pulse))
		text = "%d→%d" % [before, after]
	draw_string(UITheme.heading_font(), Vector2(size.x - numbers, 14), text, HORIZONTAL_ALIGNMENT_RIGHT, numbers, 13, tone)
