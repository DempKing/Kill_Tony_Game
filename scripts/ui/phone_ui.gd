class_name PhoneUI
extends VBoxContainer
## The phone: calendar & obligations, offers, money, contacts, career, map
## (fast travel to known places; walking never costs time so neither does this).

var host: Node
var ui: UiLayer
var tab: String = "calendar"
var _body: VBoxContainer


func setup(p_host: Node, p_ui: UiLayer, p_tab: String = "calendar") -> PhoneUI:
	host = p_host
	ui = p_ui
	tab = p_tab
	custom_minimum_size = Vector2(1130, 640)
	add_theme_constant_override("separation", 8)
	_build()
	return self


func _build() -> void:
	UiKit.clear(self)
	var s: GameState = Game.state
	var head := UiKit.hbox(16)
	add_child(head)
	head.add_child(UiKit.title("Phone"))
	head.add_child(UiKit.chip(CalendarRules.describe(s.day, s.block), UiKit.C_WARN, "clock"))
	var offers_n := OpportunityRules.offers(s).size()
	var pts := PerkRules.points(s, Game.db)
	add_child(UiKit.tabs([["calendar", "Calendar", "calendar"], ["offers", "Offers" + (" (%d)" % offers_n if offers_n > 0 else ""), "mail"], ["career", "Career" + (" (perk!)" if pts > 0 else ""), "star"], ["contacts", "Contacts", "people"], ["money", "Money", "cash"], ["tours", "Tours", "bus"], ["map", "Map", "pin"], ["log", "Messages", "speech"]], tab, _switch))
	var sc := UiKit.scroll(520)
	add_child(sc)
	_body = UiKit.vbox(10)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_body)
	match tab:
		"calendar": _calendar()
		"offers": _offers()
		"money": _money()
		"contacts": _contacts()
		"career": _career()
		"map": _map()
		"tours": _tours()
		"log": _log()


func _box() -> VBoxContainer:
	var p := UiKit.inset()
	_body.add_child(p)
	var v := UiKit.vbox(5)
	p.add_child(v)
	return v


func _switch(t: String) -> void:
	tab = t
	_build()
	UiKit.focus_first(self)


func _calendar() -> void:
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.add_child(Control.new())
	for b in CalendarRules.BLOCK_NAMES:
		grid.add_child(UiKit.bold(str(b), 17, UiKit.C_DIM))
	for d in range(s.day, s.day + 7):
		var wd := CalendarRules.weekday(d)
		var dl := UiKit.title("Today" if d == s.day else CalendarRules.day_short(d), 22, UiKit.C_ACCENT if d == s.day else UiKit.C_TEXT)
		dl.custom_minimum_size.x = 86
		grid.add_child(dl)
		for b in range(4):
			var txt := ""
			var booked := false
			for c in Scheduler.booked(s):
				if Scheduler.overlaps(c, CalendarRules.slot(d, b), 1):
					txt = str(c["title"])
					booked = true
			if txt == "":
				if wd == CalendarRules.MONDAY and b == KillTonyRules.show_block(db):
					txt = "Kill Tony (sign up)"
				elif wd != CalendarRules.MONDAY and b >= 2:
					txt = "open mic"
			var past := d == s.day and b < s.block
			var now := d == s.day and b == s.block
			var cell := PanelContainer.new()
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("#6b4719") if booked else Color(1, 1, 1, 0.02 if past else 0.06)
			sb.set_corner_radius_all(6)
			sb.set_content_margin_all(8)
			if now:
				sb.border_color = UiKit.C_ACCENT
				sb.set_border_width_all(2)
			cell.add_theme_stylebox_override("panel", sb)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.custom_minimum_size = Vector2(222, GameSettings.font_size(42))
			var l := UiKit.label(txt, 16, UiKit.C_TEXT if booked else UiKit.C_DIM, false)
			if booked:
				l.add_theme_font_override("font", UiKit.bold_font())
			l.clip_text = true
			cell.add_child(l)
			grid.add_child(cell)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(grid)
	_body.add_child(UiKit.label("Filled boxes are bookings. Walking around never costs time, and activities show their cost first.", 16, UiKit.C_DIM))
	if s.housing_id != "":
		var h: Dictionary = db.housing.get(s.housing_id, {})
		if int(h.get("weekly", 0)) > 0:
			_body.add_child(UiKit.label("Rent: $%d due %s." % [int(h["weekly"]), CalendarRules.describe_slot(int(s.rent["next_due_day"]), 0)], 18, UiKit.C_WARN))


func _offers() -> void:
	var s: GameState = Game.state
	var list := OpportunityRules.offers(s)
	if list.is_empty():
		_body.add_child(UiKit.label("No offers right now. Bookers notice reputation, relationships and reliability.", 18, UiKit.C_DIM))
	for o in list:
		var oid: String = str(o["id"])
		var row0 := UiKit.hbox(14)
		_box().add_child(row0)
		row0.add_child(Portrait.new().setup(Portrait.npc_look(Game.db, str(o["npc"])), 64))
		var box := UiKit.vbox(3)
		row0.add_child(UiKit.grow(box))
		box.add_child(UiKit.bold(str(o["title"]), 21, UiKit.C_WARN))
		box.add_child(UiKit.label("%s at %s, %s. %s for a %ds set." % [Game.db.character_name(str(o["npc"])), Game.db.locations.get(str(o["location_id"]), {}).get("name", ""), CalendarRules.describe_slot(int(o["day"]), int(o["block"])), UiKit.money(int(o["pay"])), int(o["slot_seconds"])], 18))
		box.add_child(UiKit.label("Reply by %s." % CalendarRules.describe_slot(int(o["expires_day"]), 3), 16, UiKit.C_DIM))
		row0.add_child(UiKit.primary("Accept", func(): _accept(oid, false)))
		row0.add_child(UiKit.button("Decline", func():
			OpportunityRules.decline(Game.state, oid)
			_build()))
	var booked := Scheduler.upcoming(s, 10)
	_body.add_child(UiKit.heading("Coming up"))
	for c in booked:
		_body.add_child(UiKit.label("%s, %s at %s." % [c["title"], CalendarRules.describe_slot(int(c["day"]), int(c["block"])), Game.db.locations.get(str(c["location_id"]), {}).get("name", "")], 18))
	if booked.is_empty():
		_body.add_child(UiKit.label("Nothing booked.", 18, UiKit.C_DIM))


func _accept(oid: String, force: bool) -> void:
	var res := OpportunityRules.accept(Game.state, Game.db, oid, force)
	if not bool(res["ok"]) and res.has("conflicts"):
		var names: Array = []
		for c in res["conflicts"]:
			names.append(str(c["title"]))
		ui.confirm("Conflict", "This booking overlaps: %s.\nAccepting will cancel that commitment (and the people involved will remember)." % ", ".join(PackedStringArray(names)), "Accept and cancel the other", func(): _accept(oid, true))
		return
	ui.toast(str(res["message"]))
	Game.notify()
	_build()


func _money() -> void:
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	_body.add_child(UiKit.title(UiKit.money(s.cash), 46, UiKit.C_GOOD))
	var h: Dictionary = db.housing.get(s.housing_id, {})
	var debt := int(s.rent.get("debt", 0))
	_body.add_child(UiKit.label("%s, $%d a week. Daily essentials cost $%d.%s" % [h.get("name", "No home yet"), int(h.get("weekly", 0)), db.bali("economy.daily_essentials", 8), " You owe $%d." % debt if debt > 0 else ""], 18))
	var week_in := 0
	var week_out := 0
	for e in s.ledger:
		if int(e["day"]) > s.day - 7:
			if int(e["amount"]) > 0:
				week_in += int(e["amount"])
			else:
				week_out -= int(e["amount"])
	_body.add_child(UiKit.label("Last 7 days: earned $%d, spent $%d." % [week_in, week_out], 18))
	_body.add_child(UiKit.heading("Ledger"))
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 4)
	_body.add_child(g)
	for i in range(s.ledger.size() - 1, maxi(-1, s.ledger.size() - 30), -1):
		var e: Dictionary = s.ledger[i]
		g.add_child(UiKit.label(CalendarRules.describe_slot(int(e["day"]), int(e["block"])), 16, UiKit.C_DIM, false))
		g.add_child(UiKit.grow(UiKit.label(str(e["reason"]), 17)))
		g.add_child(UiKit.bold(("+" if int(e["amount"]) > 0 else "") + UiKit.money(int(e["amount"])), 17, UiKit.C_GOOD if int(e["amount"]) > 0 else UiKit.C_TEXT))
		g.add_child(UiKit.label(UiKit.money(int(e["balance"])), 16, UiKit.C_DIM, false))


func _contacts() -> void:
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	var ids: Array = db.npcs.keys()
	for pid in ["partner_redban", "partner_host"]:
		if s.relationships.has(pid):
			ids.append(pid)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	_body.add_child(g)
	for id in ids:
		var r := s.rel(str(id))
		var p := UiKit.inset()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(p)
		var row := UiKit.hbox(14)
		p.add_child(row)
		row.add_child(Portrait.new().setup(Portrait.npc_look(db, str(id)), 76))
		var v := UiKit.vbox(3)
		row.add_child(UiKit.grow(v))
		v.add_child(UiKit.bold(db.character_name(str(id)), 20))
		if db.npcs.has(id):
			var where := WorldRules.npc_location(db, str(id), s.day, s.block)
			v.add_child(UiKit.label("%s. Now at %s." % [db.npcs[id]["role"], db.locations.get(where, {}).get("name", "somewhere else")], 16, UiKit.C_DIM))
		else:
			v.add_child(UiKit.label("From Kill Tony. Placeholder, pending approval.", 16, UiKit.C_DIM))
		for k in ["respect", "chemistry", "trust"]:
			var h := UiKit.hbox(8)
			var w := UiKit.label(str(k).capitalize(), 15, UiKit.C_DIM, false)
			w.custom_minimum_size.x = GameSettings.font_size(74)
			h.add_child(w)
			h.add_child(UiKit.meter(float(r[k]) / 100.0, UiKit.C_ACCENT, 150, 7))
			h.add_child(UiKit.bold(str(int(r[k])), 15))
			v.add_child(h)


func _career() -> void:
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	var top := UiKit.hbox(18)
	_body.add_child(top)
	top.add_child(Portrait.new().setup(PlayerActor.look_of(db, s), 104))
	var v := UiKit.vbox(3)
	top.add_child(UiKit.grow(v))
	v.add_child(UiKit.title(str(s.player.get("stage_name", "")), 34))
	v.add_child(UiKit.bold(CareerRules.tier_name(db, s.career_tier), 21, UiKit.C_WARN))
	v.add_child(UiKit.label(CareerRules.next_requirements(s, db), 17, UiKit.C_DIM))
	var pr := PerkRules.progress(s, db)
	var lv := UiKit.vbox(5)
	lv.custom_minimum_size.x = 260
	top.add_child(lv)
	lv.add_child(UiKit.title("Level %d" % int(pr["level"]), 30, UiKit.C_ACCENT))
	lv.add_child(UiKit.meter(float(pr["frac"]), UiKit.C_ACCENT, 250, 12))
	lv.add_child(UiKit.label("%d of %d XP to the next level" % [int(pr["have"]), int(pr["need"])] if int(pr["need"]) > 0 else "Top level", 16, UiKit.C_DIM, false))
	var picker := PerkPicker.new().setup()
	picker.taken.connect(func(_id: String): _build())
	_body.add_child(picker)
	var owned := PerkRules.owned(s)
	if not owned.is_empty():
		_body.add_child(UiKit.heading("Your perks"))
		var g := GridContainer.new()
		g.columns = 3
		g.add_theme_constant_override("h_separation", 12)
		g.add_theme_constant_override("v_separation", 12)
		_body.add_child(g)
		for id in owned:
			g.add_child(PerkPicker.perk_card(db.perks.get(str(id), {"name": id, "desc": ""})))
	elif PerkRules.points(s, db) == 0:
		_body.add_child(UiKit.label("Stage time earns XP. Every level gives you a perk to keep.", 17, UiKit.C_DIM))
	var cols := UiKit.hbox(12)
	_body.add_child(cols)
	var sk := UiKit.inset()
	cols.add_child(UiKit.grow(sk))
	var sv := UiKit.vbox(6)
	sk.add_child(sv)
	sv.add_child(UiKit.heading("Skills"))
	for k in ["writing", "delivery", "crowd_work", "stage_presence"]:
		sv.add_child(_stat_row(str(k).replace("_", " ").capitalize(), StatsRules.skill(s, k)))
	var st := UiKit.inset()
	cols.add_child(UiKit.grow(st))
	var tv := UiKit.vbox(6)
	st.add_child(tv)
	tv.add_child(UiKit.heading("Standing"))
	for e in [["Fame", s.fame], ["Reputation", s.reputation], ["Local demand", s.local_demand]]:
		tv.add_child(_stat_row(str(e[0]), float(e[1])))
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 8)
	chips.add_theme_constant_override("v_separation", 8)
	_body.add_child(chips)
	for e in [["sets", "sets"], ["paid_sets", "paid sets"], ["bombs", "bombs"], ["shifts", "shifts worked"]]:
		chips.add_child(UiKit.chip("%d %s" % [int(s.stats.get(e[0], 0)), e[1]]))
	chips.add_child(UiKit.chip("%d Kill Tony minutes" % int(s.kt.get("appearances", 0)), UiKit.C_WARN))
	chips.add_child(UiKit.chip("%d golden tickets" % int(s.kt.get("golden_tickets", 0)), UiKit.C_WARN))
	var jobs: Array = []
	for j in s.jobs:
		jobs.append("%s (reliability %d)" % [db.jobs.get(j, {}).get("name", j), int(s.jobs[j].get("reliability", 0))])
	_body.add_child(UiKit.label("Day jobs: " + (", ".join(PackedStringArray(jobs)) if not jobs.is_empty() else "none") + ".", 18))


func _stat_row(name_text: String, value: float) -> Control:
	var h := UiKit.hbox(10)
	var l := UiKit.label(name_text, 18, UiKit.C_TEXT, false)
	l.custom_minimum_size.x = GameSettings.font_size(130)
	h.add_child(l)
	var m := UiKit.meter(value / 100.0, UiKit.C_ACCENT, 160, 9)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(m)
	h.add_child(UiKit.bold("%.0f" % value, 18))
	return h


func _tours() -> void:
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	var chk := TourRules.can_plan(s, db)
	_body.add_child(UiKit.label("Austin is home. Tours are booked here and played on the road. Road offers (opening for headliners) show up under Offers.", 16, UiKit.C_DIM))
	var plan_btn := UiKit.primary("Plan a headline tour", func(): _open_planner(), bool(chk["ok"]), str(chk["reason"]))
	_body.add_child(plan_btn)
	if not bool(chk["ok"]):
		_body.add_child(UiKit.label(str(chk["reason"]), 16, UiKit.C_WARN))
	if s.tours.is_empty():
		_body.add_child(UiKit.label("No tours yet.", 17, UiKit.C_DIM))
	for i in range(s.tours.size() - 1, -1, -1):
		var tr: Dictionary = s.tours[i]
		var sm := TourRules.summary(tr)
		_body.add_child(UiKit.label("%s (%s), leaves %s" % [tr["title"], tr["status"], CalendarRules.describe_slot(int(tr["start_day"]), 0)], 18, UiKit.C_ACCENT))
		for leg in tr["legs"]:
			var sold_txt := ("forecast ~%d" % int(leg["forecast"])) if int(leg["sold"]) < 0 else ("sold %d/%d, payout %s" % [int(leg["sold"]), int(leg["cap"]), TourRules.money_text(int(leg["payout"]))])
			_body.add_child(UiKit.label("%s, %s: %s" % [CalendarRules.describe_slot(int(leg["day"]), 2), leg["venue_name"], sold_txt], 15))
		if str(tr["role"]) == "headliner":
			_body.add_child(UiKit.label("Deposits %s, marketing %s, reserved %s. Settled so far %s, profit so far %s." % [TourRules.money_text(int(tr["deposits"])), TourRules.money_text(int(tr["marketing"])), TourRules.money_text(int(tr["committed"])), TourRules.money_text(int(sm["revenue"])), TourRules.money_text(int(sm["profit"]))], 15, UiKit.C_WARN))
		else:
			_body.add_child(UiKit.label("Opening spot: %s per show, travel covered." % TourRules.money_text(int(tr.get("pay_per_show", 0))), 15, UiKit.C_WARN))
		if str(tr["status"]) == "booked":
			var tid: String = str(tr["id"])
			_body.add_child(UiKit.button("Cancel this tour (deposits are not refunded)", func(): _confirm_cancel(tid)))


func _open_planner() -> void:
	ui.open(TourPlannerUI.new().setup(ui, _on_tour_booked), 1280)


func _on_tour_booked(msg: String) -> void:
	ui.close()
	ui.toast(msg)
	_build()


func _confirm_cancel(tid: String) -> void:
	ui.confirm("Cancel tour?", "You'll lose deposits and marketing, and take a reputation hit.", "Cancel tour", func(): _do_cancel(tid))


func _do_cancel(tid: String) -> void:
	ui.toast(str(TourRules.cancel(Game.state, Game.db, tid)["message"]))
	Game.notify()
	_build()


func _map() -> void:
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	_body.add_child(UiKit.label("Jump to any place you know. Walking costs no time, so neither does this.", 18, UiKit.C_DIM))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	_body.add_child(g)
	for id in db.location_order:
		if not s.discovered_locations.has(id):
			continue
		var lid: String = id
		var open := GameSim.location_open(db, id, s.block)
		var b := UiKit.button("%s%s" % [db.locations[id]["name"], "" if open else "\nclosed now"], func():
			ui.close_all()
			host.teleport_to(lid))
		b.icon = UiKit.icon("pin")
		b.add_theme_color_override("icon_normal_color", Color(str(db.locations[id].get("sign_color", "#ffffff"))) if open else UiKit.C_LINE)
		b.custom_minimum_size = Vector2(0, GameSettings.font_size(66))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(b)


func _log() -> void:
	var s: GameState = Game.state
	for i in range(s.messages.size() - 1, -1, -1):
		var m: Dictionary = s.messages[i]
		_body.add_child(UiKit.label("%s: %s" % [CalendarRules.describe_slot(int(m["day"]), int(m["block"])), m["text"]], 18))
