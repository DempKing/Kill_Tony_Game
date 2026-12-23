class_name SetEditor
extends VBoxContainer
## Builds and orders a setlist, with live duration/familiarity/exposure/
## callback analysis. Used by the journal and the pre-show set builder.

signal changed

var setlist_id: String = SetRules.DEFAULT_ID
var slot_seconds: int = 180
var venue_id: String = ""
var _list_box: VBoxContainer
var _add_box: VBoxContainer


func setup(p_setlist: String, p_slot: int, p_venue: String) -> SetEditor:
	setlist_id = p_setlist
	slot_seconds = p_slot
	venue_id = p_venue
	add_theme_constant_override("separation", 8)
	_build()
	return self


func _build() -> void:
	UiKit.clear(self)
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	var entry: Dictionary = s.setlists.get(setlist_id, {"name": "Set", "jokes": []})
	var ids := SetRules.jokes_in(s, setlist_id)
	var a := SetRules.analyze(s, db, ids, slot_seconds, venue_id)
	add_child(UiKit.title(str(entry.get("name", "Set")), 26, UiKit.C_ACCENT))
	# Time used against the slot.
	var secs := int(a["seconds"])
	var row := UiKit.hbox(12)
	add_child(row)
	row.add_child(UiKit.icon_rect("clock", 22, UiKit.C_DIM))
	if slot_seconds > 0:
		var over := int(a["core_seconds"]) > slot_seconds
		row.add_child(UiKit.meter(float(secs) / slot_seconds, UiKit.C_BAD if over else UiKit.C_ACCENT, 260, 12))
		row.add_child(UiKit.bold("%s of %s" % [UiKit.clock(secs), UiKit.clock(slot_seconds)], 19, UiKit.C_BAD if over else UiKit.C_TEXT))
	else:
		row.add_child(UiKit.bold("%s, %d jokes" % [UiKit.clock(secs), int(a["count"])], 19))
	row.add_child(UiKit.chip("Rehearsed %d%%" % int(a["avg_familiarity"])))
	if venue_id != "" and int(a["exposure"]) > 0:
		row.add_child(UiKit.chip("Heard here %d×" % int(a["exposure"]), UiKit.C_WARN))
	for w in a["warnings"]:
		add_child(UiKit.label(str(w), 17, UiKit.C_WARN))
	var cols := UiKit.hbox(18)
	add_child(cols)
	_list_box = UiKit.vbox(6)
	cols.add_child(UiKit.grow(_list_box))
	_list_box.add_child(UiKit.heading("Set list"))
	var pp := UiKit.paper()
	_list_box.add_child(pp)
	var list := UiKit.vbox(4)
	pp.add_child(list)
	for i in range(ids.size()):
		list.add_child(_line(i, str(ids[i]), ids.size()))
	if ids.is_empty():
		list.add_child(UiKit.hand("Nothing yet. Add a joke from the right.", 23, UiKit.C_INK_DIM))
	_add_box = UiKit.vbox(6)
	cols.add_child(UiKit.grow(_add_box))
	_add_box.add_child(UiKit.heading("Add a joke"))
	var any := false
	for jid in s.jokes:
		if ids.has(jid):
			continue
		var joke: Dictionary = s.jokes[jid]
		if JokeRules.status_of(db, joke) == "missing":
			continue
		any = true
		var jid_c: String = jid
		var b := UiKit.button("%s   %ds, writing %d" % [joke["title"], JokeRules.seconds_of(db, joke), int(JokeRules.quality_of(db, joke))], func(): _add(jid_c))
		b.icon = UiKit.icon("plus")
		b.clip_text = true
		_add_box.add_child(b)
	if not any:
		_add_box.add_child(UiKit.label("No other finished jokes. Write one in the journal: premise, setup, punchline.", 17, UiKit.C_DIM))


func _line(i: int, jid: String, count: int) -> Control:
	var s: GameState = Game.state
	var joke: Dictionary = s.jokes[jid]
	var row := UiKit.hbox(6)
	var t := UiKit.hand("%d. %s" % [i + 1, joke["title"]], 24, UiKit.C_INK, false)
	t.clip_text = true
	row.add_child(UiKit.grow(t))
	if count > 1 and (i == 0 or i == count - 1):
		row.add_child(UiKit.bold("opener" if i == 0 else "closer", 15, Color("#a32a1c")))
	row.add_child(UiKit.label("%ds" % JokeRules.seconds_of(Game.db, joke), 16, UiKit.C_INK_DIM, false))
	for e in [["up", "Move up", func(): _move(jid, -1), i > 0], ["down", "Move down", func(): _move(jid, 1), i < count - 1], ["close", "Take out", func(): _remove(jid), true]]:
		var b := UiKit.button("", e[2], bool(e[3]), str(e[1]))
		b.theme_type_variation = "PaperButton"
		b.icon = UiKit.icon(str(e[0]))
		row.add_child(b)
	return row


func _ids() -> Array:
	return SetRules.jokes_in(Game.state, setlist_id)


func _save(ids: Array) -> void:
	SetRules.save_setlist(Game.state, setlist_id, "", ids)
	changed.emit()
	_build()
	UiKit.focus_first(self)


func _move(jid: String, d: int) -> void:
	var ids := _ids()
	var i := ids.find(jid)
	var j := clampi(i + d, 0, ids.size() - 1)
	if i < 0 or i == j:
		return
	ids[i] = ids[j]
	ids[j] = jid
	_save(ids)


func _remove(jid: String) -> void:
	var ids := _ids()
	ids.erase(jid)
	_save(ids)


func _add(jid: String) -> void:
	var ids := _ids()
	ids.append(jid)
	_save(ids)
