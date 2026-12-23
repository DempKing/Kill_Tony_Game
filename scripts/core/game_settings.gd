extends Node
## Autoload "GameSettings". Display, audio, accessibility and key bindings,
## persisted to user://settings.cfg. Also registers the game's input actions
## (so remapping works without hand-editing project.godot).

signal changed

const PATH := "user://settings.cfg"
const BUSES: Array = ["Music", "Ambience", "SFX"]
const RESOLUTIONS: Array = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]

## Rebindable actions: id -> [label, default physical keycode, joypad button or -1]
const ACTIONS: Dictionary = {
	"move_up": ["Move up", KEY_W, JOY_BUTTON_DPAD_UP],
	"move_down": ["Move down", KEY_S, JOY_BUTTON_DPAD_DOWN],
	"move_left": ["Move left", KEY_A, JOY_BUTTON_DPAD_LEFT],
	"move_right": ["Move right", KEY_D, JOY_BUTTON_DPAD_RIGHT],
	"interact": ["Interact", KEY_E, JOY_BUTTON_A],
	"journal": ["Journal", KEY_J, JOY_BUTTON_Y],
	"phone": ["Phone / calendar", KEY_P, JOY_BUTTON_X],
	"wait": ["Wait one block", KEY_T, JOY_BUTTON_RIGHT_SHOULDER],
	"pause": ["Pause menu", KEY_ESCAPE, JOY_BUTTON_START],
	"dev_panel": ["Developer panel (dev builds)", KEY_F12, -1],
}

var values: Dictionary = {
	"window_mode": "windowed",
	"resolution": 1,
	"master": 0.8,
	"Music": 0.7,
	"Ambience": 0.7,
	"SFX": 0.8,
	"text_scale": 1.0,
	"reduced_motion": false,
	"timing": "timed",    # timed | relaxed | auto
	"subtitles": true,
	"bindings": {},
}
var theme: Theme


func _ready() -> void:
	_add_symbol_fallback()
	_ensure_buses()
	_load()
	_register_actions()
	apply()


## Browsers have no system font fallback, so symbols like ● ○ → ⚠ would show
## as boxes in the web build. Bundle DejaVu Sans (permissive license, see
## assets/fonts/DejaVu-LICENSE.txt) as a fallback behind the default font.
func _add_symbol_fallback() -> void:
	var path := "res://assets/fonts/DejaVuSans.ttf"
	if not ResourceLoader.exists(path):
		return
	var dv: Font = load(path)
	var base: Font = ThemeDB.fallback_font
	if dv != null and base != null:
		var fb: Array[Font] = [dv]
		base.fallbacks = fb
		for f in [UiKit.display_font(), UiKit.body_font(), UiKit.bold_font(), UiKit.hand_font()]:
			if f != base:
				(f as Font).fallbacks = fb


func _ensure_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, b)
			AudioServer.set_bus_send(idx, "Master")


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for k in values.keys():
		if cfg.has_section_key("settings", k):
			values[k] = cfg.get_value("settings", k)


func save() -> void:
	var cfg := ConfigFile.new()
	for k in values:
		cfg.set_value("settings", k, values[k])
	cfg.save(PATH)


func _register_actions() -> void:
	for id in ACTIONS:
		if not InputMap.has_action(id):
			InputMap.add_action(id, 0.4)
		InputMap.action_erase_events(id)
		var key_code: int = int(values["bindings"].get(id, ACTIONS[id][1]))
		var ev := InputEventKey.new()
		ev.physical_keycode = key_code as Key
		InputMap.action_add_event(id, ev)
		var jb: int = int(ACTIONS[id][2])
		if jb >= 0:
			var je := InputEventJoypadButton.new()
			je.button_index = jb as JoyButton
			InputMap.action_add_event(id, je)
	# Arrow keys and the left stick also move.
	var extra := {"move_up": [KEY_UP, JOY_AXIS_LEFT_Y, -1.0], "move_down": [KEY_DOWN, JOY_AXIS_LEFT_Y, 1.0], "move_left": [KEY_LEFT, JOY_AXIS_LEFT_X, -1.0], "move_right": [KEY_RIGHT, JOY_AXIS_LEFT_X, 1.0]}
	for id in extra:
		var k := InputEventKey.new()
		k.physical_keycode = int(extra[id][0]) as Key
		InputMap.action_add_event(id, k)
		var m := InputEventJoypadMotion.new()
		m.axis = int(extra[id][1]) as JoyAxis
		m.axis_value = float(extra[id][2])
		InputMap.action_add_event(id, m)


func rebind(action: String, keycode: int) -> void:
	var b: Dictionary = values["bindings"]
	b[action] = keycode
	values["bindings"] = b
	_register_actions()
	save()
	changed.emit()


func reset_bindings() -> void:
	values["bindings"] = {}
	_register_actions()
	save()
	changed.emit()


func key_label(action: String) -> String:
	var key_code: int = int(values["bindings"].get(action, ACTIONS.get(action, ["", KEY_NONE])[1]))
	return OS.get_keycode_string(key_code as Key)


func set_value(key: String, v: Variant) -> void:
	values[key] = v
	apply()
	save()
	changed.emit()


func apply() -> void:
	# Display (skipped in headless runs; the browser owns the window on web).
	if OS.has_feature("web"):
		var fs := str(values["window_mode"]) != "windowed"
		var cur := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if fs != cur:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED)
	elif DisplayServer.get_name() != "headless":
		match str(values["window_mode"]):
			"fullscreen":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			"exclusive":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
			_:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				var res: Vector2i = RESOLUTIONS[clampi(int(values["resolution"]), 0, RESOLUTIONS.size() - 1)]
				DisplayServer.window_set_size(res)
	# Audio.
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(values["master"]))))
	for b in BUSES:
		var idx := AudioServer.get_bus_index(b)
		if idx >= 0:
			AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.0001, float(values[b]))))
	_build_theme()


func text_scale() -> float:
	return float(values["text_scale"])


func reduced_motion() -> bool:
	return bool(values["reduced_motion"])


func font_size(base: int) -> int:
	return int(round(base * text_scale()))


static func _box(bg: Color, radius: int, mx: int, my: int, border: Color = Color.TRANSPARENT, bw: int = 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.set_corner_radius_all(radius)
	b.content_margin_left = mx
	b.content_margin_right = mx
	b.content_margin_top = my
	b.content_margin_bottom = my
	if bw > 0:
		b.border_color = border
		b.set_border_width_all(bw)
	return b


func _button_type(type: String, base: Color, hover: Color, pressed: Color, text: Color, border: Color = Color.TRANSPARENT) -> void:
	if type not in ["Button", "OptionButton"]:
		theme.set_type_variation(type, "Button")
	var bw := 1 if border.a > 0.0 else 0
	theme.set_stylebox("normal", type, _box(base, 6, 14, 9, border, bw))
	theme.set_stylebox("hover", type, _box(hover, 6, 14, 9, border.lightened(0.15), bw))
	theme.set_stylebox("pressed", type, _box(pressed, 6, 14, 9, border, bw))
	theme.set_stylebox("disabled", type, _box(Color(base, base.a * 0.45), 6, 14, 9, Color(border, border.a * 0.5), bw))
	var fo := _box(Color.TRANSPARENT, 8, 14, 9, Color("#fff3c4"), 3)
	fo.draw_center = false
	fo.set_expand_margin_all(3)
	theme.set_stylebox("focus", type, fo)
	theme.set_font("font", type, UiKit.bold_font())
	theme.set_constant("icon_max_width", type, font_size(22))
	theme.set_constant("h_separation", type, 9)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		theme.set_color(c, type, text)
	theme.set_color("font_disabled_color", type, Color(text, 0.42))
	theme.set_color("icon_disabled_color", type, Color(text, 0.35))


## Shared UI theme: late-night club colors, readable sizes, and a bright focus
## outline for keyboard/controller navigation.
func _build_theme() -> void:
	theme = Theme.new()
	theme.default_font = UiKit.body_font()
	theme.default_font_size = font_size(20)
	var panel := _box(Color(UiKit.C_SURFACE, 0.97), 10, 24, 20, UiKit.C_LINE, 1)
	panel.shadow_color = Color(0, 0, 0, 0.45)
	panel.shadow_size = 18
	theme.set_stylebox("panel", "PanelContainer", panel)
	theme.set_type_variation("InsetPanel", "PanelContainer")
	theme.set_stylebox("panel", "InsetPanel", _box(UiKit.C_RAISED, 8, 16, 12))
	theme.set_type_variation("PaperPanel", "PanelContainer")
	var paper := _box(UiKit.C_PAPER, 3, 16, 12)
	paper.shadow_color = Color(0, 0, 0, 0.35)
	paper.shadow_size = 6
	paper.shadow_offset = Vector2(0, 3)
	theme.set_stylebox("panel", "PaperPanel", paper)
	theme.set_type_variation("HudPanel", "PanelContainer")
	theme.set_stylebox("panel", "HudPanel", _box(Color(0.07, 0.05, 0.045, 0.86), 10, 16, 10))
	_button_type("Button", Color("#352a26"), Color("#4a3a34"), Color("#5c4740"), UiKit.C_TEXT)
	_button_type("PrimaryButton", UiKit.C_ACCENT, Color("#ffc65c"), Color("#e89a12"), UiKit.C_INK)
	_button_type("SelectedButton", Color("#5a3a14"), Color("#6b4719"), Color("#7a521f"), Color("#ffdc9a"), UiKit.C_ACCENT)
	_button_type("QuietButton", Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.09), Color(1, 1, 1, 0.16), UiKit.C_TEXT)
	_button_type("DangerButton", Color("#7c2019"), Color("#982a21"), Color("#a83328"), Color("#ffe3dc"))
	_button_type("TabOff", Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.14), UiKit.C_DIM)
	_button_type("TabOn", UiKit.C_TEXT, UiKit.C_TEXT, UiKit.C_TEXT, UiKit.C_INK)
	_button_type("PaperButton", Color("#e5d5b2"), Color("#dac79e"), Color("#cdb88c"), UiKit.C_INK)
	_button_type("OptionButton", Color("#352a26"), Color("#4a3a34"), Color("#5c4740"), UiKit.C_TEXT)
	var btn_focus := theme.get_stylebox("focus", "Button")
	theme.set_color("font_color", "Label", UiKit.C_TEXT)
	theme.set_color("default_color", "RichTextLabel", UiKit.C_TEXT)
	theme.set_font("normal_font", "RichTextLabel", UiKit.body_font())
	theme.set_font("bold_font", "RichTextLabel", UiKit.bold_font())
	theme.set_font_size("normal_font_size", "RichTextLabel", font_size(19))
	theme.set_font_size("bold_font_size", "RichTextLabel", font_size(19))
	for t in ["LineEdit", "TextEdit"]:
		theme.set_stylebox("normal", t, _box(Color("#120e0d"), 6, 12, 9, UiKit.C_LINE, 1))
		theme.set_stylebox("focus", t, btn_focus)
		theme.set_color("font_color", t, UiKit.C_TEXT)
		theme.set_color("font_placeholder_color", t, Color(UiKit.C_DIM, 0.8))
		theme.set_color("caret_color", t, UiKit.C_ACCENT)
	theme.set_stylebox("panel", "PopupMenu", _box(Color("#241c19"), 6, 8, 8, UiKit.C_LINE, 1))
	theme.set_stylebox("hover", "PopupMenu", _box(Color("#4a3a34"), 4, 6, 4))
	theme.set_color("font_color", "PopupMenu", UiKit.C_TEXT)
	theme.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	theme.set_font_size("font_size", "PopupMenu", font_size(17))
	theme.set_stylebox("panel", "TooltipPanel", _box(Color("#0f0b0a"), 6, 12, 8, UiKit.C_LINE, 1))
	theme.set_color("font_color", "TooltipLabel", UiKit.C_TEXT)
	theme.set_font_size("font_size", "TooltipLabel", font_size(17))
	theme.set_stylebox("slider", "HSlider", _box(Color(1, 1, 1, 0.14), 4, 0, 4))
	theme.set_stylebox("grabber_area", "HSlider", _box(UiKit.C_ACCENT, 4, 0, 4))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _box(Color("#ffc65c"), 4, 0, 4))
	for t in ["HSlider", "CheckBox", "ItemList"]:
		theme.set_stylebox("focus", t, btn_focus)
	theme.set_stylebox("scroll", "VScrollBar", _box(Color(1, 1, 1, 0.05), 5, 5, 0))
	theme.set_stylebox("grabber", "VScrollBar", _box(Color(1, 1, 1, 0.22), 5, 5, 0))
	theme.set_stylebox("grabber_highlight", "VScrollBar", _box(Color(1, 1, 1, 0.38), 5, 5, 0))
	theme.set_stylebox("grabber_pressed", "VScrollBar", _box(UiKit.C_ACCENT, 5, 5, 0))
