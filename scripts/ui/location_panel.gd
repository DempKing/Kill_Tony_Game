class_name LocationPanel
extends Control
## A place you've walked into: the room in 3D with whoever is there, and a
## panel of things to do with their time cost and conflicts.

const ICONS := {
	"pick_up_bag": "bag", "rent_bunk": "bed", "sleep": "bed", "rest": "bed", "nap": "bed", "write": "pen", "workshop": "pen", "buy": "food", "work": "cash", "shift": "cash",
	"apply": "cash", "talk": "speech", "eat": "food", "coffee": "food", "snack": "food", "open_mic": "mic", "perform": "mic", "kt_signup": "star",
	"kill_tony": "star", "depart_tour": "bus", "watch": "eye", "observe": "eye", "kt_panel": "star", "leads": "mail", "schedule": "calendar",
}

var host: Node   # District
var ui: UiLayer
var location_id: String
var _actions_box: VBoxContainer
var _log: RichTextLabel
var _room_holder: Control
var _room_key: String = ""
var _side: VBoxContainer


func setup(p_host: Node, p_ui: UiLayer, p_location: String) -> LocationPanel:
	host = p_host
	ui = p_ui
	location_id = p_location
	theme = GameSettings.theme
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color("#0d0a09")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_room_holder = Control.new()
	_room_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_room_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_room_holder)
	add_child(UiKit.scrim(300, 0.75))
	var pc := UiKit.panel()
	pc.anchor_left = 1.0
	pc.anchor_right = 1.0
	pc.anchor_bottom = 1.0
	pc.offset_left = -600
	pc.offset_right = -24
	pc.offset_top = 24
	pc.offset_bottom = -24
	add_child(pc)
	_side = UiKit.vbox(10)
	pc.add_child(_side)
	_build()
	return self


func _build(log_text: String = "") -> void:
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	var loc: Dictionary = db.locations.get(location_id, {})
	var here := WorldRules.npcs_at(s, db, location_id)
	_build_room(loc, here)
	UiKit.clear(_side)
	var head := UiKit.hbox(10)
	_side.add_child(head)
	var tl := UiKit.title(str(loc.get("name", "")), 34)
	tl.clip_text = true
	head.add_child(UiKit.grow(tl))
	head.add_child(UiKit.quiet("Leave", func(): ui.close(), "door", "Back to the street (Esc)"))
	_side.add_child(UiKit.label(str(loc.get("desc", "")), 18, UiKit.C_DIM))
	var meta := UiKit.hbox(8)
	meta.add_child(UiKit.chip(CalendarRules.describe(s.day, s.block), UiKit.C_WARN, "clock"))
	meta.add_child(UiKit.chip(UiKit.money(s.cash), UiKit.C_GOOD, "cash"))
	meta.add_child(UiKit.chip("Energy %d" % s.energy, UiKit.C_BLUE, "bolt"))
	_side.add_child(meta)
	if log_text != "":
		var box := UiKit.inset()
		_side.add_child(box)
		_log = UiKit.rich(log_text)
		box.add_child(_log)
	var sc := UiKit.scroll(200)
	_side.add_child(sc)
	_actions_box = UiKit.vbox(8)
	_actions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_actions_box)
	var actions := GameSim.actions_for(s, db, location_id)
	if actions.is_empty():
		_actions_box.add_child(UiKit.label("Nothing to do here right now. Places change through the day and week.", 18, UiKit.C_DIM))
	for a in actions:
		_actions_box.add_child(_action(a))
	UiKit.focus_first(_actions_box)


func _build_room(loc: Dictionary, here: Array) -> void:
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	var key := "%s|%d|%s" % [location_id, s.block, str(here)]
	if key == _room_key:
		return
	_room_key = key
	UiKit.clear(_room_holder)
	if DisplayServer.get_name() == "headless":
		return
	var people: Array = []
	for n in here:
		people.append({"look": StreetNpc.look_for(str(n), db.npcs[n]), "name": StreetNpc.short_name(db.npcs[n])})
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room_holder.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.handle_input_locally = false
	vp.msaa_3d = Viewport.MSAA_2X
	svc.add_child(vp)
	vp.add_child(Interior3D.new().setup(loc, people, PlayerActor.look_of(db, s), s.block))


func _action(act: Dictionary) -> Control:
	var on := bool(act["enabled"])
	var hint := str(act["hint"]) if on else str(act["reason"])
	var b := UiKit.button("", func(): _try(act), on)
	b.custom_minimum_size.y = GameSettings.font_size(74 if hint.length() > 58 else 58)
	var row := UiKit.hbox(12)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -14
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var icon_id := "play"
	for k in ICONS:
		if str(act["id"]).begins_with(k) or str(k) in str(act["id"]):
			icon_id = ICONS[k]
			break
	row.add_child(UiKit.icon_rect(icon_id, 26, UiKit.C_ACCENT if on else Color(UiKit.C_DIM, 0.5)))
	var v := UiKit.vbox(-2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(UiKit.grow(v))
	var t := UiKit.bold(str(act["label"]), 19, UiKit.C_TEXT if on else UiKit.C_DIM)
	t.clip_text = true
	v.add_child(t)
	if hint != "":
		var h := UiKit.label(hint, 15, UiKit.C_DIM if on else UiKit.C_BAD)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.max_lines_visible = 2
		v.add_child(h)
		b.tooltip_text = hint
	var blocks := int(act["blocks"])
	if blocks > 0:
		row.add_child(UiKit.icon_text("clock", "%d block%s" % [blocks, "s" if blocks > 1 else ""], 16, UiKit.C_WARN if on else UiKit.C_DIM))
	return b


func refresh(log_text: String = "") -> void:
	_build(log_text)


## Warns about conflicts before running anything that takes time.
func _try(a: Dictionary) -> void:
	var s: GameState = Game.state
	var conf := GameSim.conflicts_for(s, a)
	if not conf.is_empty():
		var names: Array = []
		for c in conf:
			names.append("%s (%s)" % [c["title"], CalendarRules.describe_slot(int(c["day"]), int(c["block"]))])
		ui.confirm("You're already booked", "This takes %d block(s) and overlaps %s.\n\nIf you go ahead you'll miss it, and the people involved will notice." % [int(a["blocks"]), ", ".join(PackedStringArray(names))], "Do it anyway", func(): _run(a, true))
		return
	if str(a["id"]) == "kt_signup":
		var info := KillTonyRules.signup_info(s, Game.db)
		ui.confirm("Kill Tony signup", "\n".join(PackedStringArray(info["lines"])), "Put my name in", func(): _run(a, not (info["conflicts"] as Array).is_empty()))
		return
	_run(a, false)


func _run(a: Dictionary, force: bool) -> void:
	var act := a.duplicate(true)
	act["force"] = force
	var cash_before: int = Game.state.cash
	var res := GameSim.run_action(Game.state, Game.db, act)
	if Game.state.cash > cash_before:
		Sfx.play("cash")
	Game.notify()
	var open: String = str(res.get("open", ""))
	match open:
		"writing":
			host.open_writing(location_id)
			return
		"shift":
			host.open_shift(res["shift"])
			return
		"set_builder":
			host.open_set_builder(str(res["venue_id"]), str(res.get("commitment_id", "")))
			return
		"kill_tony":
			host.start_kill_tony(str(res["commitment_id"]))
			return
		"tour":
			host.start_tour()
			return
		"kt_panel":
			host.start_kt_panel(str(res["commitment_id"]))
			return
		"leads", "schedule":
			ui.info("", str(res["message"]))
			refresh()
			return
	var msg := str(res.get("message", ""))
	if not bool(res.get("ok", true)):
		msg = "[color=%s]%s[/color]" % [UiKit.HEX_BAD, msg]
	host.after_action()
	refresh(msg)
	if res.has("summary"):
		host.show_day_summary(res["summary"], str(res.get("message", "")))
