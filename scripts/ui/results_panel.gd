class_name ResultsPanel
extends VBoxContainer
## After a set: the verdict, XP and level, tonight's goal, one row per joke
## with the reasons behind its score, what changed, and a perk pick on level-up.

var summary: Dictionary
var applied: Dictionary
var changes: Array = []


static func snapshot(s: GameState) -> Dictionary:
	return {"cash": s.cash, "rep": s.reputation, "fame": s.fame, "confidence": s.confidence, "skills": s.skills.duplicate()}


## Readable differences between a snapshot and the state now.
static func diff(s: GameState, before: Dictionary) -> Array:
	var out: Array = []
	if s.cash != int(before["cash"]):
		out.append(["Cash", "%s%s" % ["+" if s.cash > int(before["cash"]) else "", UiKit.money(s.cash - int(before["cash"]))], s.cash > int(before["cash"])])
	for e in [["Reputation", s.reputation - float(before["rep"])], ["Fame", s.fame - float(before["fame"])], ["Confidence", float(s.confidence - int(before["confidence"]))]]:
		if absf(float(e[1])) >= 0.05:
			out.append([e[0], ("%+d" if e[0] == "Confidence" else "%+.1f") % e[1], float(e[1]) > 0.0])
	for k in s.skills:
		var d := float(s.skills[k]) - float(before["skills"].get(k, 0.0))
		if absf(d) >= 0.05:
			out.append([str(k).replace("_", " ").capitalize(), "%+.1f" % d, d > 0.0])
	return out


func setup(p_summary: Dictionary, p_applied: Dictionary, p_changes: Array, extra: Array = [], button_text: String = "Head back out", on_done: Callable = Callable()) -> ResultsPanel:
	summary = p_summary
	applied = p_applied
	changes = p_changes
	add_theme_constant_override("separation", 10)
	_head()
	var cols := UiKit.hbox(22)
	add_child(cols)
	var sc := UiKit.scroll(350)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_stretch_ratio = 1.55
	cols.add_child(sc)
	var jokes := UiKit.vbox(8)
	jokes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(jokes)
	for r in summary["results"]:
		jokes.add_child(_joke_row(r))
	if (summary["results"] as Array).is_empty():
		jokes.add_child(UiKit.label("You didn't tell a single joke. Bold.", 19, UiKit.C_DIM))
	var side := UiKit.scroll(350)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(side)
	side.add_child(_side(extra))
	var picker := PerkPicker.new().setup()
	add_child(picker)
	if on_done.is_valid():
		add_child(UiKit.primary(button_text, on_done))
	return self


func _head() -> void:
	var row := UiKit.hbox(18)
	add_child(row)
	var score := int(float(summary["score"]))
	var num := UiKit.title(str(score), 84, UiKit.C_ACCENT if score >= 65 else (UiKit.C_TEXT if score >= 45 else UiKit.C_BAD))
	row.add_child(num)
	var v := UiKit.vbox(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	v.add_child(UiKit.title(str(summary["tier_label"]), 38))
	var over := float(summary.get("overrun_penalty", 0.0)) > 0.0
	var t := "%s on stage of %s" % [UiKit.clock(float(summary["elapsed"])), UiKit.clock(float(summary["slot_seconds"]))]
	if bool(summary.get("played_off", false)):
		t += ". The band played you off."
	elif over:
		t += ". You ran the light."
	v.add_child(UiKit.label(t, 18, UiKit.C_DIM, false))
	var g: Dictionary = summary.get("challenge", {})
	if not g.is_empty():
		var ok := bool(applied.get("challenge_met", false))
		v.add_child(UiKit.icon_text("check" if ok else "close", "Goal: %s%s" % [g["text"], "" if ok else " (missed)"], 18, UiKit.C_GOOD if ok else UiKit.C_DIM))
	# Level.
	var lv := UiKit.vbox(4)
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.custom_minimum_size.x = 270
	row.add_child(lv)
	var p := PerkRules.progress(Game.state, Game.db)
	var lh := UiKit.hbox(8)
	lv.add_child(lh)
	lh.add_child(UiKit.title("Level %d" % int(p["level"]), 28))
	lh.add_child(UiKit.bold("+%d XP" % int(applied.get("xp", 0)), 19, UiKit.C_WARN))
	var m := UiKit.meter(0.0, UiKit.C_ACCENT, 270, 12)
	lv.add_child(m)
	m.tree_entered.connect(func(): m.glide(float(p["frac"]), 1.0), CONNECT_ONE_SHOT)
	if int(applied.get("levels", 0)) > 0:
		lv.add_child(UiKit.bold("Level up!", 19, UiKit.C_GOOD))
		Sfx.play("level_up")
	else:
		lv.add_child(UiKit.label("%d / %d to the next level" % [int(p["have"]), int(p["need"])] if int(p["need"]) > 0 else "Top level", 16, UiKit.C_DIM, false))


func _joke_row(r: Dictionary) -> Control:
	var pp := UiKit.paper()
	var v := UiKit.vbox(3)
	pp.add_child(v)
	var h := UiKit.hbox(12)
	v.add_child(h)
	var t := UiKit.hand(str(r["title"]), 25, UiKit.C_INK, false)
	t.clip_text = true
	h.add_child(UiKit.grow(t))
	h.add_child(UiKit.bold(str(r["response_label"]), 18, UiKit.C_INK_DIM))
	h.add_child(UiKit.title(str(int(float(r["score"]))), 26, UiKit.C_INK))
	var why: Array = []
	for w in PerformanceRunner.explain(r, Game.db):
		why.append("%s %+d" % [w[0], int(round(float(w[1])))])
	var f: Dictionary = r["factors"]
	why.append("writing %d" % int(float(f["material"])))
	why.append("delivery %d" % int(float(f["delivery"])))
	why.append("room %+d" % int(float(f["warmth"]) + float(f.get("bar", 0.0))))
	why.append("luck %+d" % int(round(float(f["luck"]))))
	if bool(r.get("tag_used", false)):
		why.append("tag landed" if float(r["tag_score"]) >= 50.0 else "tag missed")
	v.add_child(UiKit.label(", ".join(PackedStringArray(why)), 16, UiKit.C_INK_DIM))
	return pp


func _side(extra: Array) -> Control:
	var v := UiKit.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UiKit.heading("Work on"))
	var sg: Array = summary.get("suggestions", [])
	for x in (sg if not sg.is_empty() else ["Honestly? Keep doing exactly this."]):
		v.add_child(UiKit.label(str(x), 18))
	if not changes.is_empty():
		v.add_child(UiKit.heading("What changed"))
		var fl := HFlowContainer.new()
		fl.add_theme_constant_override("h_separation", 6)
		fl.add_theme_constant_override("v_separation", 6)
		for c in changes:
			fl.add_child(UiKit.chip("%s %s" % [c[0], c[1]], UiKit.C_GOOD if bool(c[2]) else UiKit.C_BAD))
		v.add_child(fl)
	for n in (applied.get("notes", []) as Array) + extra:
		v.add_child(UiKit.label(str(n), 18, UiKit.C_WARN))
	return v
