class_name TourPlannerUI
extends VBoxContainer
## Plan a headline tour: cities, venues, dates, ticket price, marketing,
## transport, lodging and opener, with a live forecast. Forecast revenue is
## labelled as a forecast and is never spendable cash.

var ui: UiLayer
var on_booked: Callable
var plan: Dictionary = {}


func setup(p_ui: UiLayer, p_on_booked: Callable) -> TourPlannerUI:
	ui = p_ui
	on_booked = p_on_booked
	var s: GameState = Game.state
	plan = {"start_day": s.day + 3, "legs": [], "price": 25, "marketing": 150, "transport": "van", "lodging": "motel", "opener": "", "production": "standard"}
	add_theme_constant_override("separation", 6)
	custom_minimum_size = Vector2(1180, 640)
	_build()
	return self


func _row(title: String) -> HFlowContainer:
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 6)
	h.add_theme_constant_override("v_separation", 4)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.set_meta("title", title)
	return h


## Puts a row's title in its own column so wrapped options line up.
func _place(v: Control, h: HFlowContainer) -> void:
	var line := UiKit.hbox(8)
	var l := UiKit.bold(str(h.get_meta("title")), 18, UiKit.C_DIM)
	l.custom_minimum_size = Vector2(GameSettings.font_size(116), 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(l)
	line.add_child(h)
	v.add_child(line)


func _opt(row: HFlowContainer, text: String, selected: bool, cb: Callable, enabled: bool = true, tip: String = "") -> void:
	var b := UiKit.option(text, selected, cb, enabled, tip)
	b.add_theme_font_size_override("font_size", GameSettings.font_size(16))
	row.add_child(b)


func _choose(key: String, v: Variant) -> void:
	plan[key] = v
	_build()


func _build() -> void:
	UiKit.clear(self)
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	add_child(UiKit.title("Plan a headline tour"))
	var sc := UiKit.scroll(500)
	add_child(sc)
	var v := UiKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	# Dates.
	var r0 := _row("Leave on")
	for d in range(s.day + 2, s.day + 12):
		var dd := d
		_opt(r0, CalendarRules.describe_slot(d, 0).replace(", Morning", ""), int(plan["start_day"]) == d, func(): _choose("start_day", dd))
	_place(v, r0)
	# Cities.
	var legs: Array = plan["legs"]
	var r1 := _row("Route")
	if legs.is_empty():
		r1.add_child(UiKit.label("(add cities below, one per night)", 16, UiKit.C_DIM, false))
	for i in range(legs.size()):
		var idx := i
		var m := TourRules.market(db, str(legs[i]["market"]))
		_opt(r1, "%d. %s, %s" % [i + 1, str(m["name"]).split(",")[0], legs[i]["venue_type"]], true, func(): _remove_leg(idx))
	_place(v, r1)
	var theater_ok := s.career_tier >= int(TourRules.t(db, "theater_min_tier", 6))
	var arena_ok := s.career_tier >= int(TourRules.t(db, "arena_min_tier", 7))
	var has_arena := false
	var biggest := "club"
	for lg in plan["legs"]:
		if str(lg["venue_type"]) == "arena":
			has_arena = true
			biggest = "arena"
		elif str(lg["venue_type"]) == "theater" and biggest == "club":
			biggest = "theater"
	var r2 := _row("Add city")
	for m in db.touring.get("markets", []):
		var mid: String = str(m["id"])
		var fame_ok := s.fame >= float(m.get("min_fame", 0))
		var label := "%s%s" % [str(m["name"]).split(",")[0], "" if bool(m.get("drive", false)) else " ✈"]
		var room := legs.size() < int(TourRules.t(db, "max_legs", 5))
		var vs: Dictionary = m.get("venues", {})
		if vs.has("club"):
			_opt(r2, label + " (club)", false, func(): _add_leg(mid, "club"), fame_ok and room, "Needs fame %d" % int(m.get("min_fame", 0)))
		if theater_ok and vs.has("theater"):
			_opt(r2, label + " (theater)", false, func(): _add_leg(mid, "theater"), fame_ok and room)
		if arena_ok and vs.has("arena"):
			_opt(r2, label + " (ARENA %d)" % int(vs["arena"]["cap"]), false, func(): _add_leg(mid, "arena"), fame_ok and room)
	_place(v, r2)
	# Price / marketing / transport / lodging.
	var r3 := _row("Ticket price")
	for p in TourRules.t(db, "prices", [20, 25, 35]):
		var pv: int = int(p)
		_opt(r3, "$%d" % pv, int(plan["price"]) == pv, func(): _choose("price", pv))
	_place(v, r3)
	var r4 := _row("Marketing")
	for mk in TourRules.t(db, "marketing_options", [0, 150, 400]):
		var mv: int = int(mk)
		_opt(r4, "none" if mv == 0 else "$%d" % mv, int(plan["marketing"]) == mv, func(): _choose("marketing", mv))
	_place(v, r4)
	var r5 := _row("Transport")
	_opt(r5, "Van (Texas only, cheap, +stress)", plan["transport"] == "van", func(): _choose("transport", "van"))
	_opt(r5, "Fly", plan["transport"] == "flight", func(): _choose("transport", "flight"))
	_place(v, r5)
	var r6 := _row("Lodging")
	_opt(r6, "Motels (cheap, poor rest)", plan["lodging"] == "motel", func(): _choose("lodging", "motel"))
	_opt(r6, "Hotels (better rest)", plan["lodging"] == "hotel", func(): _choose("lodging", "hotel"))
	_place(v, r6)
	if has_arena:
		var rp := _row("Production")
		for lvl in ["minimal", "standard", "spectacle"]:
			var pr := TourRules.production(db, lvl)
			var lv: String = lvl
			_opt(rp, "%s, %s a show" % [pr.get("label", lvl), TourRules.money_text(int(pr.get("cost", 0)))], str(plan["production"]) == lvl, func(): _choose("production", lv), true,
				"Room warmth %+d, fame from the show ×%.1f." % [int(pr.get("warmth", 0)), float(pr.get("fame_mult", 1.0))])
		_place(v, rp)
	var r7 := _row("Opener")
	_opt(r7, "None", str(plan["opener"]) == "", func(): _choose("opener", ""))
	_place(v, r7)
	var fee_mult: Dictionary = TourRules.t(db, "opener_fee_mult", {})
	for o0 in TourRules.openers_all(s, db):
		var o := TourRules.opener_for(s, db, str(o0["id"]))
		var oid: String = str(o["id"])
		var relt := "no history"
		if str(o.get("npc", "")) != "":
			var r := s.rel(str(o["npc"]))
			relt = "trust %d, chemistry %d" % [int(r["trust"]), int(r["chemistry"])]
		var shows: int = int(s.mentees.get(oid, 0))
		var fit := TourRules.audience_fit(db, o, biggest)
		var on := str(plan["opener"]) == oid
		var b := UiKit.button("", func(): _choose("opener", "" if on else oid), true, str(o.get("desc", "")))
		b.theme_type_variation = "SelectedButton" if on else "Button"
		b.custom_minimum_size.y = GameSettings.font_size(62)
		var bh := UiKit.hbox(12)
		bh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bh.offset_left = 14
		bh.offset_right = -14
		bh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bh)
		var bv := UiKit.vbox(-2)
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bh.add_child(UiKit.grow(bv))
		bv.add_child(UiKit.bold("%s%s%s" % [o["name"], ", scouted on Kill Tony" if bool(o.get("from_panel", false)) else "", ", broke out" if bool(o.get("broke_out", false)) else ""], 19))
		var sub := UiKit.label("%s, reliability %d, %s potential, %s, opened %d of %d shows" % [str(o["style"]).replace("_", "-"), int(o["reliability"]), o["potential"], relt, shows, int(o.get("breakout_shows", 6))], 16, UiKit.C_DIM, false)
		sub.clip_text = true
		bv.add_child(sub)
		bh.add_child(UiKit.chip("%+d with %s crowds" % [int(fit), biggest], UiKit.C_GOOD if fit >= 0 else UiKit.C_BAD))
		bh.add_child(UiKit.bold("$%d a show" % (int(o["fee"]) * int(fee_mult.get(biggest, 1))), 19, UiKit.C_WARN))
		v.add_child(b)
	# Forecast.
	var ev := TourRules.evaluate_plan(s, db, plan)
	if not (ev["legs"] as Array).is_empty():
		v.add_child(UiKit.heading("Forecast (estimates, not money in the bank)"))
	for f in ev["legs"]:
		var dm: Dictionary = f["demand"]
		var box := UiKit.inset()
		v.add_child(box)
		var bv := UiKit.vbox(4)
		box.add_child(bv)
		var h := UiKit.hbox(12)
		bv.add_child(h)
		h.add_child(UiKit.grow(UiKit.bold("%s: %s" % [str(TourRules.market(db, str(f["market"]))["name"]).split(",")[0], f["venue_name"]], 19)))
		h.add_child(UiKit.meter(float(f["expected"]) / maxf(1.0, float(f["cap"])), UiKit.C_ACCENT, 160, 10))
		h.add_child(UiKit.bold("%d of %d seats" % [int(f["expected"]), int(f["cap"])], 18))
		h.add_child(UiKit.bold(TourRules.money_text(int(f["gross"])), 19, UiKit.C_GOOD))
		bv.add_child(UiKit.label("%s. Your draw ×%.2f, price ×%.2f, marketing ×%.2f%s." % [CalendarRules.describe_slot(int(f["day"]), 2), float(dm["star"]), float(dm["price_factor"]), float(dm["marketing_factor"]), ", played here recently ×0.6" if float(dm["recency"]) < 1.0 else ""], 16, UiKit.C_DIM))
	var t := "[b]Pay now:[/b] deposits %s and marketing %s." % [TourRules.money_text(int(ev["deposits"])), TourRules.money_text(int(ev["marketing"]))]
	t += "\n[b]Charged when you leave:[/b] transport %s, lodging %s, opener %s." % [TourRules.money_text(int(ev["transport_cost"])), TourRules.money_text(int(ev["lodging_cost"])), TourRules.money_text(int(ev["opener_cost"]))]
	t += "\nAway %d night(s), back the following afternoon." % int(ev["nights"])
	for e in ev["errors"]:
		t += "\n[color=%s]%s[/color]" % [UiKit.HEX_BAD, e]
	for c in ev["conflicts"]:
		t += "\n[color=%s]Overlaps %s (%s)[/color]" % [UiKit.HEX_WARN, c["title"], CalendarRules.describe_slot(int(c["day"]), int(c["block"]))]
	v.add_child(UiKit.rich(t, 17))
	# Always-visible money summary next to the Book button.
	var bar := UiKit.hbox(22)
	add_child(bar)
	for e in [["Cash", s.cash, UiKit.C_TEXT], ["Pay now", int(ev["upfront"]), UiKit.C_WARN], ["Due at departure", int(ev["committed"]), UiKit.C_WARN], ["Expected revenue", int(ev["forecast_revenue"]), UiKit.C_TEXT], ["Expected profit", int(ev["forecast_net"]), UiKit.C_GOOD if int(ev["forecast_net"]) >= 0 else UiKit.C_BAD]]:
		var mv := UiKit.vbox(-4)
		mv.add_child(UiKit.label(str(e[0]), 16, UiKit.C_DIM, false))
		mv.add_child(UiKit.title(TourRules.money_text(int(e[1])), 26, e[2]))
		bar.add_child(mv)
	var why := "" if (ev["errors"] as Array).is_empty() else str(ev["errors"][0])
	var wl := UiKit.label(why, 16, UiKit.C_BAD)
	bar.add_child(UiKit.grow(wl))
	bar.add_child(UiKit.primary("Book this tour", func(): _book(false), bool(ev["ok"]), why))


func _add_leg(mid: String, vtype: String) -> void:
	(plan["legs"] as Array).append({"market": mid, "venue_type": vtype})
	_build()


func _remove_leg(i: int) -> void:
	(plan["legs"] as Array).remove_at(i)
	_build()


func _book(force: bool) -> void:
	var res := TourRules.book(Game.state, Game.db, plan, force)
	if not bool(res["ok"]) and res.has("conflicts"):
		ui.confirm("Conflicts", "The tour overlaps other commitments. Booking it means you'll miss them.", "Book anyway", func(): _book(true))
		return
	if not bool(res["ok"]):
		ui.info("Can't book", str(res["message"]))
		return
	Game.notify()
	if on_booked.is_valid():
		on_booked.call(str(res["message"]))
