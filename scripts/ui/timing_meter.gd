class_name TimingMeter
extends Control
## The punchline beat. A marker sweeps across once; press on the beat. The
## amber zone is good, the bright core is perfect. Emits the signed distance
## from the beat as a fraction of the sweep (or 1.0 when it runs out).

signal hit(offset: float)

const BEAT := 0.66

var window: float = 0.15
var perfect: float = 0.38
var seconds: float = 1.7
var pos: float = 0.0
var running: bool = false
var grade: String = ""


func start(p_window: float, p_perfect: float, p_seconds: float) -> void:
	window = p_window
	perfect = p_perfect
	seconds = maxf(0.4, p_seconds)
	pos = 0.0
	grade = ""
	running = true
	queue_redraw()


func press() -> void:
	if running:
		running = false
		hit.emit(pos - BEAT)


func _process(delta: float) -> void:
	if not running:
		return
	pos += delta / seconds
	if pos >= 1.0:
		pos = 1.0
		running = false
		hit.emit(1.0)
	queue_redraw()


func show_grade(g: String) -> void:
	grade = g
	queue_redraw()


func _slab(x0: float, x1: float, h: float, c: Color, r: int = 6) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(r)
	draw_style_box(sb, Rect2(x0, (size.y - h) * 0.5, maxf(2.0, x1 - x0), h))


func _draw() -> void:
	var w := size.x
	var h := size.y
	_slab(-6, w + 6, h, Color(0.05, 0.035, 0.03, 0.92), 12)
	_slab(8, w - 8, 6, Color(1, 1, 1, 0.16), 3)
	var a := clampf(BEAT - window, 0.0, 1.0) * w
	var b := clampf(BEAT + window, 0.0, 1.0) * w
	_slab(a, b, h * 0.62, Color("#8a5c14"))
	var p := window * perfect
	_slab((BEAT - p) * w, (BEAT + p) * w, h * 0.62, Color("#ffd98a"))
	var mc := Color.WHITE
	if grade != "":
		mc = {"perfect": Color("#fff3c4"), "good": UiKit.C_GOOD, "off": UiKit.C_WARN, "miss": UiKit.C_BAD}.get(grade, Color.WHITE)
	_slab(pos * w - 4, pos * w + 4, h * 0.94, mc, 4)
