class_name UiMeter
extends Control
## Rounded progress bar. `value` is 0..1; `ghost` marks a second value (what an
## action would change it to). Always shown next to a number or a word.

var value: float = 0.0:
	set(v):
		value = clampf(v, 0.0, 1.0)
		queue_redraw()
var ghost: float = -1.0:
	set(v):
		ghost = v
		queue_redraw()
var color: Color = Color.WHITE:
	set(v):
		color = v
		queue_redraw()
var track: Color = Color(1, 1, 1, 0.13)
var _tw: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func glide(to: float, seconds: float = 0.6) -> void:
	if GameSettings.reduced_motion() or not is_inside_tree():
		value = to
		return
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(self, "value", to, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var r := int(size.y * 0.5)
	_bar(size.x, track, r)
	if ghost >= 0.0:
		_bar(maxf(size.y, size.x * clampf(ghost, 0.0, 1.0)), Color(color, 0.35), r)
	if value > 0.0:
		_bar(maxf(size.y, size.x * value), color, r)


func _bar(w: float, c: Color, r: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(r)
	draw_style_box(sb, Rect2(0, 0, w, size.y))
