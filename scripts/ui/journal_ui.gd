class_name JournalUI
extends VBoxContainer
## The joke journal: jokes (works in progress + finished archive), the joke
## builder (assemble/rewrite from components), discovered material, sets,
## performance notes and the book shelf.

var ui: UiLayer
var tab: String = "jokes"
var _content: VBoxContainer
var _editing_id: String = ""
var _draft: Dictionary = {}
var _draft_title: String = ""


func setup(p_ui: UiLayer, start_tab: String = "jokes") -> JournalUI:
	ui = p_ui
	tab = start_tab
	add_theme_constant_override("separation", 10)
	custom_minimum_size = Vector2(1130, 640)
	_build()
	return self


func _build() -> void:
	UiKit.clear(self)
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	var head := UiKit.hbox(16)
	add_child(head)
	head.add_child(UiKit.title("Joke journal"))
	head.add_child(UiKit.chip("%d of %d in progress" % [JokeRules.wip_count(s), s.book_capacity(db)], UiKit.C_WARN, "pen"))
	add_child(UiKit.tabs([["jokes", "Jokes", "book"], ["build", "Write", "pen"], ["material", "Material", "bag"], ["sets", "Sets", "mic"], ["notes", "Past shows", "chart"], ["shelf", "Shelf", "trophy"]], tab, _switch))
	var sc := UiKit.scroll(560)
	add_child(sc)
	_content = UiKit.vbox(12)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_content)
	match tab:
		"jokes": _build_jokes()
		"build": _build_editor()
		"material": _build_material()
		"sets": _build_sets()
		"notes": _build_notes()
		"shelf": _build_shelf()


func _switch(t: String) -> void:
	tab = t
	if t != "build":
		_editing_id = ""
		_draft = {}
	_build()
	UiKit.focus_first(self)


func _grid(columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	return g


func _build_jokes() -> void:
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	var room := JokeRules.can_add_wip(s, db)
	var nb := UiKit.with_icon(UiKit.button("Start a new joke", func(): _start_new(), room, "Your notebook is full. Finish a joke or get a bigger book."), "plus")
	nb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_content.add_child(nb)
	for status in ["wip", "complete"]:
		_content.add_child(UiKit.heading("Works in progress" if status == "wip" else "Finished"))
		var g := _grid(2)
		for jid in s.jokes:
			var j: Dictionary = s.jokes[jid]
			if str(j.get("status", "wip")) == status:
				g.add_child(_joke_card(jid, j))
		if g.get_child_count() == 0:
			g.free()
			_content.add_child(UiKit.label("Nothing here yet.", 18, UiKit.C_DIM))
		else:
			if g.get_child_count() == 1:
				g.add_child(UiKit.grow(Control.new()))
			_content.add_child(g)


## A stat on paper: small word, meter, number.
func _paper_stat(word: String, value: int, col: Color) -> Control:
	var h := UiKit.hbox(6)
	h.add_child(UiKit.label(word, 15, UiKit.C_INK_DIM, false))
	var m := UiKit.meter(value / 100.0, col, 64, 7)
	m.track = Color(0, 0, 0, 0.13)
	h.add_child(m)
	h.add_child(UiKit.bold(str(value), 15, UiKit.C_INK))
	return h


func _joke_card(jid: String, j: Dictionary) -> Control:
	var db: ContentDB = Game.db
	var p := UiKit.paper()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UiKit.vbox(5)
	p.add_child(v)
	var st := JokeRules.status_of(db, j)
	var rev := JokeRules.current_revision(j)
	var parts: Dictionary = rev.get("parts", {})
	var top := UiKit.hbox(8)
	v.add_child(top)
	var t := UiKit.hand(str(j["title"]), 28, UiKit.C_INK, false)
	t.clip_text = true
	top.add_child(UiKit.grow(t))
	if st != "coherent":
		top.add_child(UiKit.bold(str(JokeRules.STATUS_LABEL.get(st, st)), 16, Color("#a32a1c")))
	top.add_child(UiKit.bold("%ds" % JokeRules.seconds_of(db, j), 17, UiKit.C_INK_DIM))
	for part in ["setup", "punchline"]:
		if parts.has(part):
			v.add_child(UiKit.label(str(db.component(str(parts[part])).get("text", "")), 17, UiKit.C_INK if part == "punchline" else UiKit.C_INK_DIM))
	var extras: Array = []
	for part in ["tag", "act_out", "callback"]:
		if parts.has(part):
			extras.append(str(part).replace("_", "-"))
	var info := "Draft %d" % int(rev.get("rev", 1))
	if not extras.is_empty():
		info += ", with %s" % " and ".join(PackedStringArray(extras))
	var tested := int(j.get("test_count", 0))
	info += ", never performed" if tested == 0 else ", performed %d time%s" % [tested, "" if tested == 1 else "s"]
	var hist: Array = j.get("history", [])
	if not hist.is_empty():
		var last: Dictionary = hist.back()
		info += ". Last time: %d at %s" % [int(float(last["score"])), db.venues.get(str(last["venue"]), {}).get("name", last["venue"])]
	v.add_child(UiKit.label(info + ".", 15, UiKit.C_INK_DIM))
	if str(j.get("notes", "")) != "":
		v.add_child(UiKit.hand("Note: " + str(j["notes"]), 19, Color("#8a3b12")))
	var fb: Array = j.get("feedback", [])
	if not fb.is_empty():
		v.add_child(UiKit.label(str(fb.back()), 15, Color("#8a3b12")))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(fill)
	var stats := UiKit.hbox(18)
	stats.add_child(_paper_stat("Writing", int(JokeRules.quality_of(db, j)), Color("#b5782a")))
	stats.add_child(_paper_stat("Rehearsed", int(j.get("familiarity", 0)), Color("#3f7a52")))
	v.add_child(stats)
	var row := UiKit.hbox(6)
	var wip := str(j["status"]) == "wip"
	for e in [["Rewrite", func(): _start_edit(jid)], ["Finish it" if wip else "Reopen", func(): _set_status(jid, "complete" if wip else "wip")], ["Title and notes", func(): _edit_notes(jid)]]:
		var b := UiKit.button(str(e[0]), e[1])
		b.theme_type_variation = "PaperButton"
		b.add_theme_font_size_override("font_size", GameSettings.font_size(16))
		row.add_child(b)
	v.add_child(row)
	return p


func _set_status(jid: String, st: String) -> void:
	var res := JokeRules.set_status(Game.state, Game.db, jid, st)
	ui.toast(str(res["message"]))
	Game.notify()
	_build()


func _edit_notes(jid: String) -> void:
	var j: Dictionary = Game.state.jokes[jid]
	var v := UiKit.vbox(8)
	v.add_child(UiKit.title("Title & notes"))
	var t := LineEdit.new()
	t.text = str(j["title"])
	t.max_length = 60
	v.add_child(t)
	var n := TextEdit.new()
	n.text = str(j.get("notes", ""))
	n.custom_minimum_size = Vector2(600, 140)
	v.add_child(n)
	v.add_child(UiKit.label("Just for you. Titles and notes never change how a joke scores.", 16, UiKit.C_DIM))
	var holder: Array = [null]
	v.add_child(UiKit.primary("Save", func():
		JokeRules.rename(Game.state, jid, t.text, n.text)
		ui.close(holder[0])
		_build()))
	holder[0] = ui.open(v, 700)


func _start_new() -> void:
	_editing_id = ""
	_draft = {}
	_draft_title = ""
	tab = "build"
	_build()


func _start_edit(jid: String) -> void:
	_editing_id = jid
	var j: Dictionary = Game.state.jokes[jid]
	_draft = JokeRules.parts_of(j).duplicate()
	_draft_title = str(j["title"])
	tab = "build"
	_build()


func _build_editor() -> void:
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	var editing := _editing_id != ""
	_content.add_child(UiKit.title(("Rewriting “%s”" % _draft_title) if editing else "New joke", 28, UiKit.C_ACCENT))
	_content.add_child(UiKit.label("Pick a premise, a setup and a punchline that belong together. Tags, act-outs and callbacks are extras you can use on stage.", 18, UiKit.C_DIM))
	if not editing:
		var t := LineEdit.new()
		t.placeholder_text = "Working title"
		t.text = _draft_title
		t.max_length = 60
		t.text_changed.connect(func(x: String): _draft_title = x)
		_content.add_child(t)
	var cols := UiKit.hbox(20)
	_content.add_child(cols)
	var picks := UiKit.vbox(10)
	picks.size_flags_stretch_ratio = 1.5
	cols.add_child(UiKit.grow(picks))
	for part in JokeRules.PART_ORDER:
		var box := UiKit.vbox(3)
		picks.add_child(box)
		box.add_child(UiKit.bold(str(part).replace("_", "-").capitalize() + ("" if JokeRules.REQUIRED.has(part) else "  (optional)"), 17, UiKit.C_WARN if JokeRules.REQUIRED.has(part) else UiKit.C_DIM))
		var ob := OptionButton.new()
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.clip_text = true
		ob.add_theme_font_size_override("font_size", GameSettings.font_size(17))
		ob.add_item("None")
		ob.set_item_metadata(0, "")
		var comps := JokeRules.components_of_type(s, db, part)
		var sel := 0
		for i in range(comps.size()):
			var c: Dictionary = comps[i]
			var fam_title: String = str(db.families.get(str(c["family"]), {}).get("title", ""))
			ob.add_item("%s: %s  (%d/10, %ds)" % [fam_title, _short(str(c["text"]), 74), int(c["quality"]), int(c["seconds"])])
			ob.set_item_metadata(i + 1, str(c["id"]))
			if str(_draft.get(part, "")) == str(c["id"]):
				sel = i + 1
		ob.select(sel)
		var part_c: String = part
		ob.item_selected.connect(func(idx: int):
			var cid: String = str(ob.get_item_metadata(idx))
			if cid == "":
				_draft.erase(part_c)
			else:
				_draft[part_c] = cid
			_build())
		box.add_child(ob)
	# Live preview: the joke as it will read on stage.
	var ev := JokeRules.evaluate(db, _draft)
	var st: String = str(ev["status"])
	var side := UiKit.vbox(10)
	cols.add_child(UiKit.grow(side))
	var pp := UiKit.paper()
	side.add_child(pp)
	var pv := UiKit.vbox(6)
	pp.add_child(pv)
	pv.add_child(UiKit.hand(_draft_title if _draft_title != "" else "Untitled", 27))
	for part in ["setup", "punchline", "tag", "act_out", "callback"]:
		if _draft.has(part):
			pv.add_child(UiKit.label(str(db.component(str(_draft[part])).get("text", "")), 18, UiKit.C_INK if part != "setup" else UiKit.C_INK_DIM))
	if not _draft.has("setup"):
		pv.add_child(UiKit.label("The page is mostly a coffee ring so far.", 18, UiKit.C_INK_DIM))
	var col := UiKit.HEX_GOOD if st == "coherent" else (UiKit.HEX_WARN if st == "weak" else UiKit.HEX_BAD)
	var txt := "[b][color=%s]%s[/color][/b]" % [col, JokeRules.STATUS_LABEL.get(st, st)]
	if st == "missing":
		txt += ". Still needs a %s." % " and a ".join(PackedStringArray(ev["missing"]))
	for l in ev["links"]:
		if str(l["status"]) != "coherent":
			txt += "\nThe %s and %s don't quite connect: [color=%s]%s[/color]" % [l["a"], l["b"], UiKit.HEX_WARN if str(l["status"]) == "weak" else UiKit.HEX_BAD, str(JokeRules.STATUS_LABEL.get(str(l["status"]), l["status"])).to_lower()]
	var cb: String = str(_draft.get("callback", ""))
	if cb != "":
		txt += "\nThe callback needs an earlier joke about %s." % str(db.families.get(str(db.component(cb).get("callback_ref", "")), {}).get("title", "?")).to_lower()
	side.add_child(UiKit.rich(txt))
	var polish := 0
	if editing:
		var cur := JokeRules.current_revision(s.jokes[_editing_id])
		if cur.get("parts", {}) == JokeRules._clean_parts(_draft):
			polish = int(cur.get("polish", 0))
	var qual := int(JokeRules.quality_of_parts(db, _draft, polish))
	var qr := UiKit.hbox(10)
	qr.add_child(UiKit.label("Writing", 18, UiKit.C_DIM, false))
	qr.add_child(UiKit.meter(qual / 100.0, UiKit.C_ACCENT, 170, 10))
	qr.add_child(UiKit.bold(str(qual), 20))
	qr.add_child(UiKit.icon_text("clock", "%ds" % JokeRules.seconds_of_parts(db, _draft), 18, UiKit.C_DIM))
	side.add_child(qr)
	var row2 := UiKit.hbox(8)
	if editing:
		row2.add_child(UiKit.primary("Save this draft", func(): _save_edit()))
	else:
		row2.add_child(UiKit.primary("Write it into the journal", func(): _save_new(), JokeRules.can_add_wip(s, db), "Your notebook is full."))
	row2.add_child(UiKit.quiet("Back to jokes", func(): _switch("jokes")))
	_content.add_child(row2)


func _short(t: String, n: int) -> String:
	return t if t.length() <= n else t.substr(0, n - 1) + "…"


func _save_new() -> void:
	var res := JokeRules.create_joke(Game.state, Game.db, _draft_title, _draft)
	ui.toast(str(res["message"]))
	if bool(res["ok"]):
		_switch("jokes")
		Game.notify()


func _save_edit() -> void:
	var res := JokeRules.revise_joke(Game.state, Game.db, _editing_id, _draft)
	ui.toast(str(res["message"]))
	if bool(res["ok"]):
		_switch("jokes")
		Game.notify()


func _build_material() -> void:
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	_content.add_child(UiKit.label("Material comes from work, the street, people, writing sessions, and bombing. Money can't buy it.", 18, UiKit.C_DIM))
	for fam in db.families:
		var pieces: Array = []
		for cid in s.components:
			var c := db.component(str(cid))
			if str(c.get("family", "")) == fam:
				pieces.append(c)
		if pieces.is_empty():
			continue
		var total := db.family_components(fam).size()
		var box := UiKit.inset()
		_content.add_child(box)
		var v := UiKit.vbox(5)
		box.add_child(v)
		var h := UiKit.hbox(10)
		v.add_child(h)
		h.add_child(UiKit.bold(str(db.families[fam]["title"]), 21, UiKit.C_WARN))
		h.add_child(UiKit.meter(float(pieces.size()) / maxi(1, total), UiKit.C_ACCENT, 90, 8))
		h.add_child(UiKit.label("%d of %d pieces" % [pieces.size(), total], 16, UiKit.C_DIM, false))
		for tp in db.families[fam]["topics"]:
			h.add_child(UiKit.chip(str(tp).replace("_", " ")))
		for c in pieces:
			var r := UiKit.hbox(10)
			var k := UiKit.bold(str(c["type"]).replace("_", "-").capitalize(), 16, UiKit.C_DIM)
			k.custom_minimum_size.x = GameSettings.font_size(86)
			k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			r.add_child(k)
			r.add_child(UiKit.grow(UiKit.label(str(c["text"]), 17)))
			r.add_child(UiKit.label("%d/10, %ds" % [int(c["quality"]), int(c["seconds"])], 16, UiKit.C_DIM, false))
			v.add_child(r)


func _build_sets() -> void:
	var s: GameState = Game.state
	SetRules.ensure_defaults(s)
	var e1 := SetEditor.new().setup(SetRules.DEFAULT_ID, 180, "spur_open_mic")
	_content.add_child(e1)
	_content.add_child(UiKit.spacer(12))
	_content.add_child(UiKit.label("Your prepared minute is kept ready in case your name gets pulled at Kill Tony.", 17, UiKit.C_DIM))
	var e2 := SetEditor.new().setup(SetRules.KT_MINUTE_ID, 60, "kill_tony")
	_content.add_child(e2)


func _build_notes() -> void:
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	if s.performances.is_empty():
		_content.add_child(UiKit.label("No shows yet. Notes from every set will land here.", 18, UiKit.C_DIM))
	for i in range(s.performances.size() - 1, maxi(-1, s.performances.size() - 11), -1):
		var p: Dictionary = s.performances[i]
		var box := UiKit.inset()
		_content.add_child(box)
		var h := UiKit.hbox(16)
		box.add_child(h)
		var sc := int(float(p["score"]))
		var n := UiKit.title(str(sc), 36, UiKit.C_ACCENT if sc >= 65 else (UiKit.C_TEXT if sc >= 45 else UiKit.C_BAD))
		n.custom_minimum_size.x = 56
		h.add_child(n)
		var v := UiKit.vbox(2)
		h.add_child(UiKit.grow(v))
		v.add_child(UiKit.bold(str(db.venues.get(str(p["venue"]), {}).get("name", p["venue"])), 19))
		var bits: Array = []
		for jr in p.get("jokes", []):
			bits.append("%s %d" % [s.jokes.get(str(jr["joke_id"]), {}).get("title", jr["joke_id"]), int(float(jr["score"]))])
		v.add_child(UiKit.label(", ".join(PackedStringArray(bits)), 17, UiKit.C_DIM))
		h.add_child(UiKit.label(CalendarRules.describe_slot(int(p["day"]), int(p["block"])), 16, UiKit.C_DIM, false))
	_content.add_child(UiKit.spacer(10))
	_content.add_child(UiKit.heading("Your style"))
	_content.add_child(UiKit.label("Primary: %s. Secondary: %s." % [db.styles.get(str(s.player.get("style", "")), {}).get("name", "?"), db.styles.get(str(s.player.get("secondary_style", "")), {}).get("name", "none")], 18))
	if int(s.stats.get("sets", 0)) >= 5:
		var row := UiKit.hbox(4)
		for sid in db.styles:
			var sid_c: String = sid
			var pick := func():
				Game.state.player["secondary_style"] = sid_c
				_build()
			row.add_child(UiKit.button(str(db.styles[sid]["name"]), pick, sid != str(s.player.get("style", ""))))
		_content.add_child(UiKit.label("After five sets you can develop a secondary style:", 17, UiKit.C_DIM))
		_content.add_child(row)
	else:
		_content.add_child(UiKit.label("Perform five sets to start blending in a second style.", 17, UiKit.C_DIM))


func _build_shelf() -> void:
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	for b in s.books:
		var bk: Dictionary = db.books.get(str(b), {})
		_content.add_child(UiKit.label("%s, holds %d works in progress" % [bk.get("name", b), int(bk.get("capacity", 3))], 20, UiKit.C_ACCENT))
		_content.add_child(UiKit.label(str(bk.get("desc", "")), 17, UiKit.C_DIM))
	_content.add_child(UiKit.label("Your active capacity is set by your biggest book. Finished jokes are archived forever; you never forget a joke because a notebook is small.", 17, UiKit.C_DIM))
	_content.add_child(UiKit.spacer(10))
	_content.add_child(UiKit.heading("Souvenirs"))
	var any := false
	if int(s.stats.get("sets", 0)) > 0:
		_content.add_child(UiKit.label("A drink ticket from your first open mic.", 18))
		any = true
	if int(s.kt.get("appearances", 0)) > 0:
		_content.add_child(UiKit.label("A slip of paper with your name on it, pulled from the bucket (%d appearance%s)." % [int(s.kt["appearances"]), "s" if int(s.kt["appearances"]) > 1 else ""], 18))
		any = true
	if bool(s.flags.get("secret_show_done", false)):
		_content.add_child(UiKit.label("A Secret Show wristband.", 18))
		any = true
	if not any:
		_content.add_child(UiKit.label("Nothing yet. Go get some stories.", 18, UiKit.C_DIM))
