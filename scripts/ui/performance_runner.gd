class_name PerformanceRunner
extends Control
## Plays a PerformanceSim live. The player holds a hand of jokes: pick a
## delivery, pick a joke, land the punchline on the beat, then ride or rescue
## the reaction. The room's mood, the clock, hecklers and tonight's goal are
## always on screen.
##
## Emits `reacted` per joke (sound and stage animation), `shot_wanted` for
## camera moves and `finished` with the summary. Everything can be driven
## through _pick(id), which the playtest bot uses.

signal reacted(result: Dictionary)
signal choice_made(choice_id: String, message: String)
signal shot_wanted(shot: String)
signal finished(summary: Dictionary)

const APPROACH_ICONS := {"straight": "mic", "slow": "snail", "big": "bolt", "toss": "wave"}
const TONE_ICONS := {"roast": "flame", "charm": "heart", "riff": "pen", "ignore": "hush"}
const CHOICE_ICONS := {"pause": "clock", "tag": "plus", "crowd": "people", "acknowledge": "speech", "end_now": "door"}
const RESPONSE_COLORS := {"applause": "#ffcf70", "big_laugh": "#ffcf70", "laugh": "#93d989", "chuckle": "#f6efe2", "silence": "#ff8573"}
const GRADE_TEXT := {"perfect": "Perfect timing", "good": "Good timing", "off": "A little off the beat", "miss": "Stepped on the punchline"}

var sim: PerformanceSim
var goal: Dictionary = {}
var approach: String = "straight"
## Set by automated playtests: skips the meter and uses this grade.
var auto_grade: String = ""

var _heading: String = ""
var _intro: String = ""
var _busy: bool = false
var _reading: bool = false
var _skip_read: bool = false
var _done: bool = false
var _mood_label: Label
var _mood_read: Label
var _heat: UiMeter
var _caption: Label
var _clock: Label
var _clock_bar: UiMeter
var _light: Panel
var _light_text: Label
var _streak: Label
var _setup_line: Label
var _punch_line: Label
var _banner: Label
var _chips: HBoxContainer
var _speech: VBoxContainer
var _meter: TimingMeter
var _meter_hint: Label
var _bottom: HBoxContainer
var _left: VBoxContainer
var _hand_box: VBoxContainer
var _hand: HBoxContainer
var _hint: Label
var _right: VBoxContainer
var _heckle_card: PanelContainer


func setup(p_sim: PerformanceSim, heading: String = "", intro: String = "") -> PerformanceRunner:
	sim = p_sim
	sim.live = true
	_heading = heading
	_intro = intro
	goal = ChallengeRules.for_sim(sim, timing_mode() != "auto")
	theme = GameSettings.theme
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.scrim(420, 0.86))
	_build_top()
	_build_speech()
	_build_bottom()
	_update_status()
	Sfx.subtitle.connect(func(t: String): _caption.text = t)
	if sim.queue.is_empty():
		_say("You step up with nothing prepared.", "The mic hums. So does the ice machine.")
		_show_single("Say goodnight", "_finish")
	else:
		_say(_intro if _intro != "" else "You walk up to the mic. The room looks at you.", "")
		_show_single("Start your set", "_start")
	return self


static func timing_mode() -> String:
	return str(GameSettings.values.get("timing", "timed"))


func _ready() -> void:
	shot_wanted.emit.call_deferred("set")


# --- Layout ----------------------------------------------------------------

func _hud_panel(width: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "HudPanel"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size.x = width
	add_child(p)
	return p


func _build_top() -> void:
	# Left: where you are and tonight's goal.
	var a := _hud_panel(360)
	a.position = Vector2(22, 18)
	var av := UiKit.vbox(4)
	a.add_child(av)
	av.add_child(UiKit.title(_heading if _heading != "" else str(sim.venue.get("name", "")), 26))
	av.add_child(UiKit.label(str(sim.audience.get("name", "")), 17, UiKit.C_DIM, false))
	if not goal.is_empty():
		var gr := UiKit.icon_text("target", "%s  (+%d XP)" % [goal["text"], int(goal["xp"])], 17, UiKit.C_WARN)
		av.add_child(gr)
	# Middle: the clock and the light.
	var c := _hud_panel(250)
	c.set_anchors_preset(Control.PRESET_CENTER_TOP)
	c.offset_left = -125
	c.offset_right = 125
	c.offset_top = 18
	var cv := UiKit.vbox(4)
	c.add_child(cv)
	var ch := UiKit.hbox(12)
	ch.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_child(ch)
	_light = Panel.new()
	_light.custom_minimum_size = Vector2(20, 20)
	_light.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ch.add_child(_light)
	_clock = UiKit.title("0:00", 34)
	ch.add_child(_clock)
	_light_text = UiKit.label("", 17, UiKit.C_DIM, false)
	ch.add_child(_light_text)
	_clock_bar = UiKit.meter(0.0, UiKit.C_ACCENT, 210, 8)
	cv.add_child(_clock_bar)
	# Right: the room.
	var r := _hud_panel(360)
	r.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	r.offset_left = -382
	r.offset_right = -22
	r.offset_top = 18
	var rv := UiKit.vbox(5)
	r.add_child(rv)
	var rh := UiKit.hbox(8)
	rv.add_child(rh)
	rh.add_child(UiKit.icon_rect("people", 22, UiKit.C_DIM))
	rh.add_child(UiKit.label("The room is", 18, UiKit.C_DIM, false))
	_mood_label = UiKit.title("", 24)
	rh.add_child(_mood_label)
	_heat = UiKit.meter(0.4, UiKit.C_ACCENT, 310, 12)
	rv.add_child(_heat)
	_mood_read = UiKit.label("", 17, UiKit.C_TEXT)
	rv.add_child(_mood_read)
	_streak = UiKit.label("", 17, UiKit.C_WARN, false)
	rv.add_child(_streak)
	_caption = UiKit.label("", 16, UiKit.C_DIM, false)
	rv.add_child(_caption)


func _build_speech() -> void:
	_speech = UiKit.vbox(6)
	_speech.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speech.anchor_left = 0.5
	_speech.anchor_right = 0.5
	_speech.anchor_top = 1.0
	_speech.anchor_bottom = 1.0
	_speech.offset_left = -560
	_speech.offset_right = 560
	_speech.alignment = BoxContainer.ALIGNMENT_END
	_speech.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_speech)
	_banner = UiKit.outlined(UiKit.title("", 58), 12)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speech.add_child(_banner)
	_setup_line = UiKit.outlined(UiKit.label("", 26, UiKit.C_TEXT))
	_setup_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speech.add_child(_setup_line)
	_punch_line = UiKit.outlined(UiKit.bold("", 29, UiKit.C_WARN, true))
	_punch_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_punch_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speech.add_child(_punch_line)
	_chips = UiKit.hbox(8)
	_chips.alignment = BoxContainer.ALIGNMENT_CENTER
	_speech.add_child(_chips)
	_meter = TimingMeter.new()
	_meter.anchor_left = 0.5
	_meter.anchor_right = 0.5
	_meter.anchor_top = 1.0
	_meter.anchor_bottom = 1.0
	_meter.offset_left = -330
	_meter.offset_right = 330
	_meter.offset_top = -130
	_meter.offset_bottom = -78
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.visible = false
	add_child(_meter)
	_meter_hint = UiKit.outlined(UiKit.bold("", 20), 6)
	_meter_hint.anchor_left = 0.5
	_meter_hint.anchor_right = 0.5
	_meter_hint.anchor_top = 1.0
	_meter_hint.anchor_bottom = 1.0
	_meter_hint.offset_left = -400
	_meter_hint.offset_right = 400
	_meter_hint.offset_top = -64
	_meter_hint.offset_bottom = -30
	_meter_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_meter_hint.visible = false
	add_child(_meter_hint)


func _build_bottom() -> void:
	_bottom = UiKit.hbox(22)
	_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom.offset_left = 22
	_bottom.offset_right = -22
	_bottom.offset_top = -258
	_bottom.offset_bottom = -20
	_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bottom)
	_left = UiKit.vbox(5)
	_left.custom_minimum_size.x = 280
	_left.alignment = BoxContainer.ALIGNMENT_END
	_bottom.add_child(_left)
	_hand_box = UiKit.vbox(8)
	_hand_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hand_box.alignment = BoxContainer.ALIGNMENT_END
	_bottom.add_child(_hand_box)
	_hand = UiKit.hbox(10)
	_hand.alignment = BoxContainer.ALIGNMENT_CENTER
	_hand_box.add_child(_hand)
	_hint = UiKit.outlined(UiKit.label("", 17, UiKit.C_TEXT), 5)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hand_box.add_child(_hint)
	_right = UiKit.vbox(5)
	_right.custom_minimum_size.x = 280
	_right.alignment = BoxContainer.ALIGNMENT_END
	_bottom.add_child(_right)


# --- Status ------------------------------------------------------------------

func _update_status() -> void:
	var m: Dictionary = sim.db.show.get("moods", {}).get(sim.mood, {})
	_mood_label.text = str(m.get("label", "")).to_lower()
	_mood_read.text = str(m.get("read", ""))
	var h := sim.heat()
	var cold := Color("#6cc4e8")
	_heat.color = cold.lerp(UiKit.C_ACCENT, clampf(h / 60.0, 0.0, 1.0)).lerp(Color("#ff5a36"), clampf((h - 65.0) / 35.0, 0.0, 1.0))
	_mood_label.add_theme_color_override("font_color", _heat.color.lightened(0.25))
	_heat.glide(h / 100.0)
	_streak.visible = sim.streak >= 2
	_streak.text = "%d big laughs in a row" % sim.streak
	var over := sim.elapsed >= sim.slot_seconds
	var close := not over and sim.time_left() < 20.0
	_clock.text = "%s / %s" % [UiKit.clock(sim.elapsed), UiKit.clock(sim.slot_seconds)]
	_clock_bar.glide(sim.elapsed / float(maxi(1, sim.slot_seconds)))
	_clock_bar.color = UiKit.C_RED if over else UiKit.C_ACCENT
	_light_text.text = "wrap it up" if over else ("almost time" if close else "")
	_light_text.visible = _light_text.text != ""
	_light_text.add_theme_color_override("font_color", UiKit.C_BAD if over else UiKit.C_WARN)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#ff3b2f") if over else (Color("#7a4a1a") if close else Color("#3a2a26"))
	sb.set_corner_radius_all(10)
	if over:
		sb.shadow_color = Color(1, 0.2, 0.15, 0.55)
		sb.shadow_size = 9
	_light.add_theme_stylebox_override("panel", sb)


func _say(line: String, punch: String) -> void:
	_setup_line.text = line
	_setup_line.visible = line != ""
	_punch_line.text = punch
	_punch_line.visible = punch != ""


func _place_speech(low: bool) -> void:
	_speech.offset_bottom = -160 if low else -286
	_speech.offset_top = _speech.offset_bottom - 40


func _clear_banner() -> void:
	_banner.text = ""
	_banner.visible = false
	UiKit.clear(_chips)
	_chips.visible = false


# --- Between jokes --------------------------------------------------------------

func _show_single(text: String, id: String) -> void:
	_place_speech(false)
	_bottom.visible = true
	UiKit.clear(_left)
	UiKit.clear(_hand)
	UiKit.clear(_right)
	_hint.text = ""
	var b := UiKit.primary(text, func(): _pick(id))
	b.custom_minimum_size = Vector2(280, 58)
	_hand.add_child(b)
	if id == "_start":
		_hint.text = _how_to()
	UiKit.focus_first(_hand)


func _how_to() -> String:
	match timing_mode():
		"auto":
			return "Choose a delivery, then a joke. Read the room, watch the clock."
	return "Choose a delivery, then a joke. Hit the punchline on the beat: Space, click or tap."


func _show_hand() -> void:
	_place_speech(false)
	_bottom.visible = true
	_meter.visible = false
	_meter_hint.visible = false
	_build_deliveries()
	_build_cards()
	_build_reactions()
	_update_status()
	_hint.text = "Next joke?" if not sim.queue.is_empty() else "That's everything you brought."
	if sim.queue.is_empty():
		UiKit.focus_first(_right)
	else:
		UiKit.focus_first(_hand)


## A button with an icon, a bold line and a small line under it.
func _tile(icon_id: String, text: String, sub: String, hint: String, id: String, variation: String = "Button", tag: String = "", tag_col: Color = UiKit.C_DIM) -> Button:
	var b := UiKit.button("", func(): _pick(id), true, "")
	b.theme_type_variation = variation
	b.custom_minimum_size = Vector2(0, GameSettings.font_size(50))
	var row := UiKit.hbox(10)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12
	row.offset_right = -12
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.add_child(UiKit.icon_rect(icon_id, 24, UiKit.C_ACCENT if variation != "PrimaryButton" else UiKit.C_INK))
	var v := UiKit.vbox(-3)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	var ink := UiKit.C_INK if variation == "PrimaryButton" else UiKit.C_TEXT
	v.add_child(UiKit.bold(text, 18, ink))
	if sub != "":
		var sl := UiKit.label(sub, 15, Color(ink, 0.75), false)
		sl.clip_text = true
		v.add_child(sl)
	if tag != "":
		row.add_child(UiKit.bold(tag, 18, tag_col))
	if hint != "":
		b.mouse_entered.connect(func(): _hint.text = hint)
		b.focus_entered.connect(func(): _hint.text = hint)
	return b


func _build_deliveries() -> void:
	UiKit.clear(_left)
	if sim.queue.is_empty():
		return
	_left.add_child(UiKit.outlined(UiKit.heading("How you'll tell it"), 5))
	var exact := sim._perk("room_reader") > 0.0
	for a in sim.db.show.get("approaches", []):
		var id: String = str(a["id"])
		var best: Array = []
		for m in a.get("moods", {}):
			if float(a["moods"][m]) >= 6.0:
				best.append(str(sim.db.show["moods"][m]["label"]).to_lower())
		var sub := "for: %s" % ", ".join(PackedStringArray(best)) if not best.is_empty() else "works anywhere"
		var v := sim.approach_value(id)
		var tag := "%+d" % int(v) if exact else ""
		_left.add_child(_tile(APPROACH_ICONS.get(id, "mic"), str(a["label"]), sub, str(a["hint"]), "approach:" + id, "SelectedButton" if id == approach else "Button", tag, UiKit.C_GOOD if v >= 0.0 else UiKit.C_BAD))


func _build_cards() -> void:
	UiKit.clear(_hand)
	var n := sim.queue.size()
	if n == 0:
		return
	var avail := maxf(700.0, get_viewport_rect().size.x - 2 * 22 - 2 * 280 - 2 * 22) if is_inside_tree() else 990.0
	var w := clampf((avail - 10.0 * (n - 1)) / n, 96.0, 200.0)
	for i in range(n):
		_hand.add_child(_card(i, sim.queue[i], w, n))


func _card(i: int, j: Dictionary, w: float, n: int) -> Control:
	var h := 178.0
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(w, h)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := Button.new()
	b.theme_type_variation = "PaperButton"
	b.size = Vector2(w, h)
	b.pivot_offset = Vector2(w * 0.5, h)
	var tilt := (i - (n - 1) * 0.5) * 0.018
	b.rotation = tilt
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiKit.C_PAPER if st == "normal" else Color("#fff8e4")
		sb.set_corner_radius_all(4)
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_size = 7
		sb.shadow_offset = Vector2(0, 3)
		b.add_theme_stylebox_override(st, sb)
	holder.add_child(b)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 8 if w < 125.0 else 11)
	m.add_theme_constant_override("margin_top", 9)
	m.add_theme_constant_override("margin_bottom", 9)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(m)
	var v := UiKit.vbox(3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	var narrow := w < 150.0
	var t := UiKit.hand(str(j["title"]), 17 if w < 125.0 else (20 if narrow else 24))
	t.custom_minimum_size.x = 0
	t.max_lines_visible = 3
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(t)
	var f := sim.factors_for(j)
	var fit := float(f["fit"])
	var word := "good fit" if fit >= 4.0 else ("tough sell" if fit <= -4.0 else "could go either way")
	if narrow and word.length() > 10:
		word = "neutral"
	v.add_child(UiKit.bold(word, 15, Color("#2f6b2c") if fit >= 4.0 else (Color("#a32a1c") if fit <= -4.0 else UiKit.C_INK_DIM), false))
	var secs := int(j["core_seconds"])
	for k in ["act_out", "callback"]:
		secs += int((j[k] as Dictionary).get("seconds", 0))
	var heard := int(j["exposure"])
	var info := "%ds" % secs
	if not narrow or heard > 0:
		info += ", heard %d×" % heard if heard > 0 else ", new here"
	v.add_child(UiKit.label(info, 15, UiKit.C_INK_DIM, false))
	var fam := UiKit.meter(float(j["familiarity"]) / 100.0, Color("#b5782a"), 20, 6)
	fam.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fam.track = Color(0, 0, 0, 0.14)
	fam.tooltip_text = "Rehearsed"
	v.add_child(fam)
	var hint := "%s Rehearsed %d%%." % [_card_hint(j), int(j["familiarity"])]
	var lift := func(up: bool):
		_hint.text = hint if up else _hint.text
		holder.z_index = 1 if up else 0
		if GameSettings.reduced_motion():
			return
		var tw := b.create_tween().set_parallel(true)
		tw.tween_property(b, "position:y", -16.0 if up else 0.0, 0.12)
		tw.tween_property(b, "rotation", 0.0 if up else tilt, 0.12)
	b.mouse_entered.connect(func(): lift.call(true))
	b.mouse_exited.connect(func(): lift.call(b.has_focus()))
	b.focus_entered.connect(func(): lift.call(true))
	b.focus_exited.connect(func(): lift.call(false))
	b.pressed.connect(func():
		Sfx.play("click")
		_pick("tell:%d" % i))
	return holder


func _card_hint(j: Dictionary) -> String:
	var bits: Array = ["“%s”" % str((j["lines"] as Array)[0])]
	if not (j["tag"] as Dictionary).is_empty():
		bits.append("Has a tag.")
	if not (j["act_out"] as Dictionary).is_empty():
		bits.append("Has an act-out (needs energy).")
	if not (j["callback"] as Dictionary).is_empty():
		var ready := sim.good_families.has(str(j["callback"].get("callback_ref", "")))
		bits.append("Callback is ready." if ready else "Callback needs its first joke to land.")
	return " ".join(PackedStringArray(bits))


func _build_reactions() -> void:
	UiKit.clear(_right)
	var opts := sim.available_choices() if sim.awaiting_choice else []
	var shown := false
	for o in opts:
		var id: String = str(o["id"])
		if id in ["continue", "push", "end_now"]:
			continue
		if not shown:
			_right.add_child(UiKit.outlined(UiKit.heading("Or, right now"), 5))
			shown = true
		var sub: String = str({"pause": "+4s, builds momentum", "acknowledge": "+5s, can win them back", "crowd": "+15s, high risk", "tag": "one more punch"}.get(id, ""))
		_right.add_child(_tile(CHOICE_ICONS.get(id, "speech"), str(o["label"]), sub, str(o["hint"]), id))
	if sim.results.size() > 0:
		_right.add_child(_tile("door", "Say goodnight", "end the set here", "Leave them wanting more. Unused jokes stay in your pocket.", "_finish", "PrimaryButton" if sim.queue.is_empty() else "Button"))


# --- Input ------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not (_meter.running or _reading):
		return
	var hit := event.is_action_pressed("ui_accept") or event.is_action_pressed("interact")
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		hit = hit or (mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT)
	if not hit or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if _meter.running:
		_meter.press()
	else:
		_skip_read = true


func _pick(id: String) -> void:
	if _busy or _done:
		return
	if id == "_start":
		_say("", "")
		_show_hand()
	elif id == "_next":
		_tell(0)
	elif id == "_finish":
		_done = true
		var sm := sim.finish()
		sm["challenge"] = goal
		finished.emit(sm)
	elif id.begins_with("approach:"):
		approach = id.trim_prefix("approach:")
		_build_deliveries()
		for c in _left.get_children():
			if c is Button and (c as Button).theme_type_variation == "SelectedButton":
				(c as Button).grab_focus()
	elif id.begins_with("tell:"):
		_tell(int(id.trim_prefix("tell:")))
	elif id.begins_with("heckle:"):
		_answer(id.trim_prefix("heckle:"))
	else:
		_react(id)


func _react(id: String) -> void:
	var before := sim.momentum
	var r := sim.choose(id)
	choice_made.emit(id, str(r["message"]))
	_clear_banner()
	_say(str(r["message"]), "")
	if sim.momentum - before >= 4.0:
		Sfx.play("laugh")
	if sim.ended:
		_update_status()
		_show_single("Walk off", "_finish")
	else:
		_show_hand()


# --- Telling a joke ------------------------------------------------------------------

func _sleep(sec: float) -> void:
	if auto_grade != "":
		sec *= 0.15
	await get_tree().create_timer(sec).timeout


func _tell(index: int) -> void:
	if not sim.has_next():
		return
	_busy = true
	if sim.awaiting_choice:
		# Going straight to the next joke rides the laugh or buries the miss.
		sim.choose("push" if float(sim.last.get("score", 50.0)) < 45.0 else "continue")
	var i := clampi(index, 0, sim.queue.size() - 1)
	var j: Dictionary = sim.queue[i]
	var lines: Array = j["lines"]
	_bottom.visible = false
	_clear_banner()
	_place_speech(true)
	_say(str(lines[0]) if lines.size() > 0 else "", "")
	shot_wanted.emit("close" if approach in ["slow", "toss"] else "set")
	var grade := auto_grade if auto_grade != "" else await _beat(i, str(_setup_line.text))
	if not is_inside_tree():
		return
	var res := sim.perform(i, approach, grade)
	_say(str(_setup_line.text), str(lines[1]) if lines.size() > 1 else "")
	await _sleep(0.75)
	if not is_inside_tree():
		return
	_meter.visible = false
	_meter_hint.visible = false
	reacted.emit(res)
	shot_wanted.emit("crowd")
	_show_response(res)
	_update_status()
	await _sleep(1.25)
	if not is_inside_tree():
		return
	shot_wanted.emit("set")
	_busy = false
	if sim.ended:
		_say(str(sim.notes.back()) if not sim.notes.is_empty() else "", "")
		_show_single("Walk off", "_finish")
	elif not sim.heckle.is_empty():
		_show_heckle()
	else:
		_say("", "")
		_show_hand()


## Reading time for the setup, then the beat. Returns a timing grade.
func _beat(index: int, line: String) -> String:
	var mode := timing_mode()
	_reading = true
	_skip_read = false
	var read := clampf(0.5 + line.length() * 0.021, 0.8, 3.0)
	var t := 0.0
	while t < read and not (_skip_read and t > 0.25):
		await get_tree().process_frame
		if not is_inside_tree():
			return "good"
		t += get_process_delta_time()
	_reading = false
	if mode == "auto":
		return "good"
	var relaxed := mode == "relaxed"
	var w := sim.timing_window(index, approach) * (1.4 if relaxed else 1.0)
	var secs := sim.db.balf("timing.sweep_seconds", 1.7) / maxf(0.3, float(sim.approach_data(approach).get("speed", 1.0)))
	_meter.visible = true
	_meter_hint.visible = true
	_meter_hint.text = "Land the punchline:  Space, A, click or tap"
	_meter_hint.add_theme_color_override("font_color", UiKit.C_TEXT)
	_meter.start(minf(w, 0.33), sim.db.balf("timing.perfect_fraction", 0.38), secs * (1.7 if relaxed else 1.0))
	var off: float = await _meter.hit
	var g := sim.grade_timing(off, minf(w, 0.33))
	_meter.show_grade(g)
	_meter_hint.text = str(GRADE_TEXT[g])
	_meter_hint.add_theme_color_override("font_color", Color("#fff3c4") if g == "perfect" else (UiKit.C_GOOD if g == "good" else (UiKit.C_WARN if g == "off" else UiKit.C_BAD)))
	if g == "perfect":
		Sfx.play("confirm")
	return g


func _show_response(res: Dictionary) -> void:
	_setup_line.visible = false
	_banner.visible = true
	_banner.text = str(res["response_label"]).to_upper()
	_banner.add_theme_color_override("font_color", Color(str(RESPONSE_COLORS.get(str(res["response"]), "#f6efe2"))))
	_chips.visible = true
	UiKit.clear(_chips)
	_chips.add_child(UiKit.chip("%d / 100" % int(float(res["score"])), UiKit.C_TEXT))
	for w in explain(res, sim.db).slice(0, 4):
		_chips.add_child(UiKit.chip("%s %+d" % [w[0], int(round(float(w[1])))], UiKit.C_GOOD if float(w[1]) > 0.0 else UiKit.C_BAD))
	for c in _chips.get_children():
		var sb := (c as PanelContainer).get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		sb.bg_color = Color(0.06, 0.045, 0.04, 0.88)
		(c as PanelContainer).add_theme_stylebox_override("panel", sb)
	if not GameSettings.reduced_motion():
		_banner.pivot_offset = Vector2(560, 40)
		_banner.scale = Vector2(1.35, 1.35)
		_banner.modulate.a = 0.0
		var tw := _banner.create_tween().set_parallel(true)
		tw.tween_property(_banner, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_banner, "modulate:a", 1.0, 0.12)


## The reasons worth telling the player, biggest first: [[text, points], ...].
static func explain(res: Dictionary, db: ContentDB) -> Array:
	var f: Dictionary = res.get("factors", {})
	var out: Array = []
	var ap := ""
	for a in db.show.get("approaches", []):
		if str(a["id"]) == str(res.get("approach", "")):
			ap = str(a["label"])
	var names := {
		"approach": ap, "timing": GRADE_TEXT.get(str(res.get("timing", "")), "Timing"),
		"fit": "Their kind of joke" if float(f.get("fit", 0.0)) > 0.0 else "Not their thing",
		"exposure": "They've heard it", "condition": "Tired or stressed", "difficulty": "Hard joke",
		"extras": "Act-out or callback", "momentum": "Momentum", "perks": "Perk",
	}
	for k in names:
		var v := float(f.get(k, 0.0))
		if absf(v) >= 2.0:
			out.append([names[k], v])
	out.sort_custom(func(a, b): return absf(float(a[1])) > absf(float(b[1])))
	return out


# --- Hecklers ----------------------------------------------------------------------

func _show_heckle() -> void:
	_clear_banner()
	_say("", "")
	_bottom.visible = false
	shot_wanted.emit("crowd")
	Sfx.play("heckle")
	_heckle_card = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.06, 0.055, 0.97)
	sb.border_color = UiKit.C_RED
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(22)
	_heckle_card.add_theme_stylebox_override("panel", sb)
	_heckle_card.anchor_left = 0.5
	_heckle_card.anchor_right = 0.5
	_heckle_card.anchor_top = 1.0
	_heckle_card.anchor_bottom = 1.0
	_heckle_card.offset_left = -430
	_heckle_card.offset_right = 430
	_heckle_card.offset_top = -40
	_heckle_card.offset_bottom = -28
	_heckle_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_heckle_card)
	var v := UiKit.vbox(10)
	_heckle_card.add_child(v)
	v.add_child(UiKit.title("Heckler", 24, UiKit.C_BAD))
	v.add_child(UiKit.label("%s%s %s" % [sim.heckle["who"], ":" if str(sim.heckle["line"]).begins_with("\"") else "", sim.heckle["line"]], 23))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	for o in sim.heckle_options():
		var c := float(o["chance"])
		var b := _tile(TONE_ICONS.get(str(o["id"]), "speech"), str(o["label"]), "uses %s" % str(o["skill"]).replace("_", " "), "", "heckle:" + str(o["id"]), "Button", str(o["odds"]), UiKit.C_GOOD if c > 0.6 else (UiKit.C_WARN if c > 0.4 else UiKit.C_BAD))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(b)
	UiKit.focus_first(g)


func _answer(tone: String) -> void:
	if sim.heckle.is_empty():
		return
	_busy = true
	var r := sim.answer_heckle(tone)
	if _heckle_card != null:
		_heckle_card.queue_free()
		_heckle_card = null
	_place_speech(true)
	_banner.visible = true
	_banner.text = "YOU WIN THE ROOM" if bool(r["ok"]) else "THEY WIN THAT ONE"
	_banner.add_theme_color_override("font_color", UiKit.C_WARN if bool(r["ok"]) else UiKit.C_BAD)
	_say(str(r["message"]), "")
	choice_made.emit("heckle_" + tone, str(r["message"]))
	Sfx.play("big_laugh" if bool(r["ok"]) else "groan")
	_update_status()
	await _sleep(1.9)
	if not is_inside_tree():
		return
	_busy = false
	_clear_banner()
	_say("", "")
	shot_wanted.emit("set")
	_show_hand()
