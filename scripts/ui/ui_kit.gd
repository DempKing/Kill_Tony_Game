class_name UiKit
extends RefCounted
## Small helpers for building UI in code with consistent theme, wrapping and
## keyboard/controller focus.

const C_TEXT := Color("#f6efe2")
const C_DIM := Color("#b9ac99")
const C_GOOD := Color("#93d989")
const C_BAD := Color("#ff8573")
const C_WARN := Color("#ffcf70")
const C_ACCENT := Color("#ffb52e")    # stage light
const C_RED := Color("#d9382c")       # curtain
const C_BLUE := Color("#6cc4e8")
const C_SURFACE := Color("#1b1614")
const C_RAISED := Color("#2b2320")
const C_LINE := Color("#4a3c35")
const C_PAPER := Color("#f4e9cf")
const C_INK := Color("#2a1f19")
const C_INK_DIM := Color("#6d5a4b")
const HEX_GOOD := "#93d989"
const HEX_WARN := "#ffcf70"
const HEX_BAD := "#ff8573"


static var _fonts: Dictionary = {}


static func _font(file: String) -> Font:
	if not _fonts.has(file):
		var p := "res://assets/fonts/" + file
		_fonts[file] = load(p) if ResourceLoader.exists(p) else ThemeDB.fallback_font
	return _fonts[file]


## Condensed marquee lettering for titles and signs.
static func display_font() -> Font:
	return _font("Anton-Regular.ttf")


static func body_font() -> Font:
	return _font("Barlow-Medium.ttf")


static func bold_font() -> Font:
	return _font("Barlow-Bold.ttf")


## The comic's handwriting: jokes, notes and set lists.
static func hand_font() -> Font:
	return _font("PatrickHand-Regular.ttf")


static func label(text: String, size: int = 20, color: Color = C_TEXT, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", GameSettings.font_size(size))
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 120
	return l


static func title(text: String, size: int = 36, color: Color = C_TEXT) -> Label:
	var l := label(text, size, color, false)
	l.add_theme_font_override("font", display_font())
	return l


## Small section heading.
static func heading(text: String, color: Color = C_ACCENT) -> Label:
	var l := label(text, 18, color, false)
	l.add_theme_font_override("font", bold_font())
	return l


static func bold(text: String, size: int = 20, color: Color = C_TEXT, wrap: bool = false) -> Label:
	var l := label(text, size, color, wrap)
	l.add_theme_font_override("font", bold_font())
	return l


## The comic's handwriting.
static func hand(text: String, size: int = 24, color: Color = C_INK, wrap: bool = true) -> Label:
	var l := label(text, size, color, wrap)
	l.add_theme_font_override("font", hand_font())
	return l


static func icon(id: String) -> Texture2D:
	var key := "icon:" + id
	if not _fonts.has(key):
		var p := "res://assets/ui/icons/%s.svg" % id
		_fonts[key] = load(p) if ResourceLoader.exists(p) else null
	return _fonts[key]


static func icon_rect(id: String, size: int = 22, color: Color = C_TEXT) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon(id)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.modulate = color
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func icon_text(id: String, text: String, size: int = 18, color: Color = C_TEXT) -> HBoxContainer:
	var h := hbox(6)
	h.add_child(icon_rect(id, int(size * 1.15), color))
	h.add_child(label(text, size, color, false))
	return h


static func rich(text: String, size: int = 19) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = text
	r.add_theme_font_size_override("normal_font_size", GameSettings.font_size(size))
	r.add_theme_font_size_override("bold_font_size", GameSettings.font_size(size))
	r.custom_minimum_size.x = 200
	return r


static func button(text: String, cb: Callable, enabled: bool = true, tooltip: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.tooltip_text = tooltip
	b.focus_mode = Control.FOCUS_ALL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", GameSettings.font_size(19))
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	return b


static func with_icon(b: Button, id: String) -> Button:
	b.icon = icon(id)
	return b


## The one main action on a screen.
static func primary(text: String, cb: Callable, enabled: bool = true, tooltip: String = "", icon_id: String = "") -> Button:
	var b := button(text, cb, enabled, tooltip)
	b.theme_type_variation = "PrimaryButton"
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", GameSettings.font_size(22))
	if icon_id != "":
		b.icon = icon(icon_id)
	return b


static func quiet(text: String, cb: Callable, icon_id: String = "", tooltip: String = "") -> Button:
	var b := button(text, cb, true, tooltip)
	b.theme_type_variation = "QuietButton"
	if icon_id != "":
		b.icon = icon(icon_id)
	return b


## One option out of several. The picked one is filled and carries a check.
static func option(text: String, selected: bool, cb: Callable, enabled: bool = true, tooltip: String = "") -> Button:
	var b := button(text, cb, enabled, tooltip)
	if selected:
		b.theme_type_variation = "SelectedButton"
		b.icon = icon("check")
	return b


## Row of tabs. `items`: [[id, label, icon?], ...].
static func tabs(items: Array, current: String, cb: Callable) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	for it in items:
		var id: String = str(it[0])
		var b := button(str(it[1]), func(): cb.call(id))
		b.theme_type_variation = "TabOn" if id == current else "TabOff"
		if (it as Array).size() > 2:
			b.icon = icon(str(it[2]))
		row.add_child(b)
	return row


static func chip(text: String, color: Color = C_DIM, icon_id: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(color, 0.16)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if icon_id != "":
		p.add_child(icon_text(icon_id, text, 16, color))
	else:
		p.add_child(label(text, 16, color, false))
	return p


static func meter(value: float, color: Color, width: int = 120, height: int = 10) -> UiMeter:
	var m := UiMeter.new()
	m.value = value
	m.color = color
	m.custom_minimum_size = Vector2(width, height)
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return m


## Dark fade along the bottom (or top) edge so text stays readable over 3D.
static func scrim(height: int, alpha: float = 0.8, at_top: bool = false) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.02, 0.02, alpha if at_top else 0.0))
	g.set_color(1, Color(0.03, 0.02, 0.02, 0.0 if at_top else alpha))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 4
	gt.height = 128
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var r := TextureRect.new()
	r.texture = gt
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_TOP_WIDE if at_top else Control.PRESET_BOTTOM_WIDE)
	if at_top:
		r.offset_bottom = height
	else:
		r.offset_top = -height
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func paper() -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "PaperPanel"
	return p


## A quieter block inside a panel.
static func inset() -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "InsetPanel"
	return p


static func grow(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func outlined(l: Label, px: int = 8) -> Label:
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.03, 0.92))
	l.add_theme_constant_override("outline_size", px)
	return l


static func vbox(sep: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.theme = GameSettings.theme
	return p


static func scroll(min_h: int = 300) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.custom_minimum_size = Vector2(0, min_h)
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return s


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


static func spacer(h: int = 8) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


## Grabs focus on the first enabled button inside `root` (controller support).
static func focus_first(root: Node) -> void:
	var b := _find_tab(root)
	if b == null:
		b = _find_focusable(root)
	if b != null:
		(func():
			if is_instance_valid(b) and b.is_inside_tree():
				b.grab_focus()).call_deferred()


## The open tab, so focus stays where the player is.
static func _find_tab(n: Node) -> Control:
	for c in n.get_children():
		if c is Button and (c as Button).theme_type_variation == &"TabOn" and not c.is_queued_for_deletion():
			return c
		var f := _find_tab(c)
		if f != null:
			return f
	return null


static func _find_focusable(n: Node) -> Control:
	for c in n.get_children():
		if c is Button and not (c as Button).disabled and (c as Control).is_visible_in_tree():
			return c
		var f := _find_focusable(c)
		if f != null:
			return f
	return null


static func clock(seconds: float) -> String:
	var n := int(maxf(0.0, seconds))
	return "%d:%02d" % [n / 60, n % 60]


static func bar_text(value: int, max_v: int = 100, width: int = 10) -> String:
	## Text meter so values never rely on color alone.
	var filled := clampi(int(round(float(value) / max_v * width)), 0, width)
	return "█".repeat(filled) + "░".repeat(width - filled)


static func money(v: int) -> String:
	return ("-$%d" % absi(v)) if v < 0 else ("$%d" % v)
