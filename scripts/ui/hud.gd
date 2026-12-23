class_name Hud
extends Control
## Street HUD: who you are and how you're doing (top left), what's next (top
## right) and quick buttons. Meters always carry their number too.

signal journal_pressed
signal phone_pressed
signal wait_pressed
signal menu_pressed
signal go_now_pressed(commitment_id: String)

var _time: Label
var _day: Label
var _cash: Label
var _level: Label
var _xp: UiMeter
var _bars: Dictionary = {}
var _next: Label
var _go_now: Button
var _objective: Label
var _perk: Button
var _me: PanelContainer
var _face_key: String = ""
var _face_box: Control
var _blocks: Array = []


func _ready() -> void:
	theme = GameSettings.theme
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_me()
	_build_next()
	_build_buttons()
	Game.state_changed.connect(refresh)
	refresh()


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "HudPanel"
	add_child(p)
	return p


func _build_me() -> void:
	_me = _panel()
	_me.position = Vector2(20, 18)
	var row := UiKit.hbox(14)
	_me.add_child(row)
	_face_box = UiKit.vbox(2)
	row.add_child(_face_box)
	var v := UiKit.vbox(5)
	row.add_child(v)
	var h := UiKit.hbox(12)
	v.add_child(h)
	_cash = UiKit.title("", 30, UiKit.C_GOOD)
	h.add_child(_cash)
	_level = UiKit.bold("", 17, UiKit.C_WARN)
	h.add_child(_level)
	_xp = UiKit.meter(0.0, UiKit.C_ACCENT, 90, 8)
	h.add_child(_xp)
	var g := UiKit.hbox(18)
	v.add_child(g)
	for e in [["energy", "bolt", "Energy", UiKit.C_BLUE], ["stress", "stress", "Stress", Color("#ff8573")], ["confidence", "flame", "Confidence", UiKit.C_ACCENT]]:
		var cell := UiKit.hbox(6)
		cell.tooltip_text = str(e[2])
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.add_child(UiKit.icon_rect(str(e[1]), 19, e[3]))
		var m := UiKit.meter(0.0, e[3], 62, 9)
		cell.add_child(m)
		var l := UiKit.bold("", 17)
		l.custom_minimum_size.x = GameSettings.font_size(28)
		cell.add_child(l)
		g.add_child(cell)
		_bars[e[0]] = [m, l]


func _build_next() -> void:
	var p := _panel()
	p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	p.offset_left = -470
	p.offset_right = -20
	p.offset_top = 18
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var v := UiKit.vbox(6)
	p.add_child(v)
	var h := UiKit.hbox(12)
	v.add_child(h)
	_time = UiKit.title("", 26)
	h.add_child(_time)
	_day = UiKit.label("", 17, UiKit.C_DIM, false)
	h.add_child(UiKit.grow(_day))
	for i in range(4):
		var d := Panel.new()
		d.custom_minimum_size = Vector2(22, 8)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(d)
		_blocks.append(d)
	_next = UiKit.label("", 18, UiKit.C_WARN)
	v.add_child(_next)
	_go_now = UiKit.primary("Go there now", func(): go_now_pressed.emit(str(_go_now.get_meta("cid", ""))))
	v.add_child(_go_now)
	_objective = UiKit.label("", 17, UiKit.C_TEXT)
	v.add_child(_objective)


func _build_buttons() -> void:
	var row := UiKit.hbox(8)
	row.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	row.offset_left = 20
	row.offset_top = -72
	row.offset_bottom = -20
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(row)
	for e in [["Journal", "book", "journal"], ["Phone", "phone", "phone"], ["Wait", "clock", "wait"], ["Menu", "menu", "pause"]]:
		var id: String = str(e[2])
		var b := UiKit.button("%s  %s" % [e[0], GameSettings.key_label(id)], func(): _emit(id))
		b.icon = UiKit.icon(str(e[1]))
		b.focus_mode = Control.FOCUS_NONE
		row.add_child(b)
	_perk = UiKit.primary("New perk ready", func(): phone_pressed.emit())
	_perk.focus_mode = Control.FOCUS_NONE
	_perk.add_theme_font_size_override("font_size", GameSettings.font_size(19))
	row.add_child(_perk)


func _emit(sig: String) -> void:
	match sig:
		"journal": journal_pressed.emit()
		"phone": phone_pressed.emit()
		"wait": wait_pressed.emit()
		"pause": menu_pressed.emit()


func refresh() -> void:
	var s: GameState = Game.state
	if s == null:
		return
	var db: ContentDB = Game.db
	var look := PlayerActor.look_of(db, s)
	if str(look) != _face_key:
		_face_key = str(look)
		UiKit.clear(_face_box)
		_face_box.add_child(Portrait.new().setup(look, 64))
	_cash.text = UiKit.money(s.cash)
	var p := PerkRules.progress(s, db)
	_level.text = "Level %d" % int(p["level"])
	_xp.glide(float(p["frac"]))
	_perk.visible = PerkRules.points(s, db) > 0
	for k in _bars:
		var val := int(s.get(str(k)))
		(_bars[k][0] as UiMeter).glide(val / 100.0)
		(_bars[k][1] as Label).text = str(val)
	_time.text = "%s %s" % [CalendarRules.day_name(s.day), CalendarRules.block_name(s.block).to_lower()]
	_day.text = "Week %d" % CalendarRules.week_number(s.day)
	for i in range(4):
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(4)
		sb.bg_color = UiKit.C_ACCENT if i == s.block else (Color(1, 1, 1, 0.30) if i < s.block else Color(1, 1, 1, 0.12))
		(_blocks[i] as Panel).add_theme_stylebox_override("panel", sb)
	var up := Scheduler.upcoming(s, 1)
	_go_now.visible = false
	if up.is_empty():
		var due: int = int(s.rent.get("next_due_day", 7))
		var pays := s.housing_id != "" and int(db.housing.get(s.housing_id, {}).get("weekly", 0)) > 0
		_next.text = "Rent is due %s." % CalendarRules.describe_slot(due, 0) if pays else "Nothing booked."
	else:
		var c: Dictionary = up[0]
		var now := CalendarRules.slot(s.day, s.block) == Scheduler.start_slot(c)
		var where: String = str(db.locations.get(str(c["location_id"]), {}).get("name", ""))
		_next.text = "%s is on now at %s." % [c["title"], where] if now else "Next: %s, %s." % [c["title"], CalendarRules.describe_slot(int(c["day"]), int(c["block"]))]
		if now and s.location_id != str(c["location_id"]):
			_go_now.visible = true
			_go_now.set_meta("cid", str(c["id"]))
	var obj := GameSim.objective_text(s)
	_objective.text = obj if obj != "" else CareerRules.next_requirements(s, db)
