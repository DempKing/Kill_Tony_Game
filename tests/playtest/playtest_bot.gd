extends Node
## DEV ONLY. Drives the real game through its main flows and saves screenshots.
## Launched by Game when started with:
##   godot --path . -- --playtest=<out_dir> [--part=start,life,menus,show,kt,tour,panel]
## Each part starts its own career, so parts can run in separate processes at
## the same time (give each its own XDG_DATA_HOME). Without --part, all run.
## Not part of release exports (tests/ is excluded).

const PARTS := ["start", "life", "menus", "show", "kt", "tour", "panel"]

var out_dir: String = "user://playtest"
var part: String = ""
var shot_n: int = 0
var s: GameState
var db: ContentDB


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	shot_n += 1
	img.save_png(out_dir.path_join("%s_%02d_%s.png" % [part, shot_n, label]))
	print("[playtest] shot ", part, " ", label)


func scene() -> Node:
	return get_tree().current_scene


func check(what: String, ok: bool) -> void:
	print("[playtest] %s %s" % ["ok  " if ok else "FAIL", what])


func _run() -> void:
	db = Game.db
	var wanted: Array = PARTS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			wanted = Array(a.split("=")[1].split(","))
	for p in wanted:
		part = str(p)
		shot_n = 0
		await call("_part_" + part)
	print("[playtest] done.")
	get_tree().quit()


# --- Helpers -----------------------------------------------------------------

func _new_career(pick_up: bool = true) -> Node:
	Game.start_new_game({"name": "Sam", "stage_name": "Sammy Vale", "gender": "female", "background": "theater_kid", "style": "absurdist", "appearance": {"skin": 2, "hair": 5, "outfit": 3, "hair_style": 1, "top": 1}})
	await _wait(1.0)
	s = Game.state
	if pick_up:
		scene().ui.close_all()
		s.flags["tut_landmark"] = true
		s.flags["journal_intro"] = true
		GameSim.run_action(s, db, {"id": "pick_up_bag", "params": {}})
		scene().player.configure(db, s)
		Game.notify()
	return scene()


## Fills the notebook with every family's best joke, rehearsed.
func _stock_jokes(familiarity: int = 65) -> void:
	for id in db.components:
		JokeRules.unlock_component(s, db, str(id))
	for fam in db.families:
		var parts := {}
		for c in db.family_components(str(fam)):
			var t: String = str(c["type"])
			if t in ["premise", "setup", "tag"] or (t == "punchline" and str(c["id"]).ends_with("_u2")):
				parts[t] = str(c["id"])
		for jid in s.jokes:
			s.jokes[jid]["status"] = "complete"
		JokeRules.create_joke(s, db, str(db.families[fam]["title"]), parts)
	for jid in s.jokes:
		s.jokes[jid]["familiarity"] = familiarity


func _best(n: int, setlist: String) -> void:
	var ids: Array = s.jokes.keys()
	ids.sort_custom(func(a, b): return JokeRules.quality_of(db, s.jokes[a]) > JokeRules.quality_of(db, s.jokes[b]))
	SetRules.ensure_defaults(s)
	SetRules.save_setlist(s, setlist, "", ids.slice(0, n))


## Plays whatever the runner shows until the set is over.
func _play_set(r: PerformanceRunner, shots: bool = false) -> void:
	r._pick("_start")
	await _wait(0.5)
	if shots:
		await shot("hand")
	r.auto_grade = "good"
	var n := 0
	var guard := 0
	while is_instance_valid(r) and not r._done and guard < 80:
		guard += 1
		if r._busy:
			await _wait(0.1)
			continue
		if not r.sim.heckle.is_empty():
			if shots:
				await shot("heckler")
			r._pick("heckle:roast")
		elif r.sim.has_next():
			r._pick("approach:" + ["straight", "slow", "big", "toss"][n % 4])
			n += 1
			if shots and n == 1:
				# The real meter, answered by a key press on the beat.
				r.auto_grade = ""
				r._pick("tell:0")
				while not r._meter.running:
					await _wait(0.05)
				while r._meter.pos < TimingMeter.BEAT - 0.03:
					await get_tree().process_frame
				await shot("meter")
				r._meter.press()
				await _wait(1.0)
				await shot("response")
				r.auto_grade = "good"
			else:
				r._pick("tell:0")
		elif r.sim.awaiting_choice and not r.sim.available_choices().is_empty() and str(r.sim.available_choices()[0]["id"]) in ["pause", "acknowledge"]:
			if shots:
				await shot("last_reaction")
			r._pick(str(r.sim.available_choices()[0]["id"]))
		else:
			r._pick("_finish")
		await _wait(0.05)
	check("set finished", guard < 80)
	await _wait(1.0)


# --- Parts ---------------------------------------------------------------------

func _part_start() -> void:
	await _wait(1.5)
	await shot("title")
	scene().ui.open(SettingsUI.new().setup(scene().ui), 900)
	await _wait(0.5)
	await shot("settings")
	Game.goto(Game.SCENE_CREATE)
	await _wait(1.0)
	var cc := scene()
	cc.setup["name"] = "Sam"
	cc.setup["stage_name"] = "Sammy Vale"
	cc._pick("gender", "female")
	cc._pick_appearance("skin", 2)
	cc._pick_appearance("top", 1)
	await _wait(0.6)
	await shot("creator")
	await _new_career(false)
	await _wait(0.6)
	await shot("arrival")
	scene().ui.close_all()
	await _wait(0.8)
	await shot("bus_stop")
	GameSim.run_action(s, db, {"id": "pick_up_bag", "params": {}})
	scene().player.configure(db, s)
	scene().open_journal()
	await _wait(0.4)
	await shot("journal_intro")
	scene().ui.close_all()
	scene().player.position = Vector2(1250, 620)
	await _wait(2.8)
	await shot("landmark")


func _part_life() -> void:
	var d := await _new_career()
	d.player.position = Vector2(1000, 640)
	await _wait(1.0)
	await shot("street_morning")
	d.open_location("hostel")
	await _wait(0.7)
	await shot("hostel")
	d.ui.close_all()
	check("rent bunk", bool(GameSim.run_action(s, db, {"id": "rent_bunk", "params": {}}).get("ok", false)))
	JobRules.hire(s, db, "server")
	d.open_location("coffee")
	await _wait(0.7)
	await shot("coffee")
	d.ui.close_all()
	d.open_writing("coffee")
	await _wait(0.4)
	await shot("writing")
	d.ui.close_all()
	GameSim.advance(s, db, 2)
	Game.notify()
	d.ui.close_all()
	d.player.position = Vector2(1300, 640)
	await _wait(1.5)
	await shot("street_evening")
	d.player.position = Vector2(500, 760)
	await _wait(1.0)
	await shot("south_night")
	for id in ["rusty_spur", "diner", "mart", "mothership", "lantern"]:
		d.ui.close_all()
		d.ui.open_full(LocationPanel.new().setup(d, d.ui, id))
		await _wait(0.6)
		await shot("in_" + id)


func _part_menus() -> void:
	var d := await _new_career()
	_stock_jokes(30)
	for t in ["jokes", "build", "material", "sets", "notes", "shelf"]:
		var j := JournalUI.new().setup(d.ui, t)
		if t == "build":
			j._start_edit(str(s.jokes.keys()[2]))
		d.ui.open(j, 1180)
		await _wait(0.3)
		await shot("journal_" + t)
		d.ui.close_all()
	OpportunityRules.create_offer(s, db, "opp_lantern_showcase", s.day)
	s.stats["xp"] = 170
	for t in ["calendar", "offers", "money", "contacts", "career", "tours", "map", "log"]:
		d.open_phone(t)
		await _wait(0.3)
		await shot("phone_" + t)
		d.ui.close_all()
	_best(5, SetRules.DEFAULT_ID)
	d.open_set_builder("spur_open_mic", "")
	await _wait(0.4)
	await shot("set_builder")
	d.ui.close_all()
	d.open_pause()
	await _wait(0.4)
	await shot("pause")


func _part_show() -> void:
	await _new_career()
	_stock_jokes(55)
	_best(5, SetRules.DEFAULT_ID)
	s.stats["xp"] = 50
	GameSim.advance(s, db, 2, true)
	check("begin open mic", bool(GameSim.begin_performance(s, db, "spur_open_mic", SetRules.DEFAULT_ID, "").get("ok", false)))
	Game.goto(Game.SCENE_PERFORMANCE)
	await _wait(1.2)
	var ps := scene()
	await shot("walk_up")
	ps.runner.sim.room_rng.seed = 11
	# Make sure one heckler shows up.
	ps.runner.reacted.connect(func(_r):
		if ps.sim.heckles_seen.is_empty() and ps.sim.has_next():
			ps.sim.heckle = db.show["hecklers"][0]
			ps.sim.heckles_seen.append(str(ps.sim.heckle["id"])))
	await _play_set(ps.runner, true)
	await shot("results")
	check("xp gained", PerkRules.xp(s) > 50)
	if PerkRules.points(s, db) > 0:
		check("perk taken", PerkRules.take(s, db, str(PerkRules.offer(s, db)[0])))
	Game.goto(Game.SCENE_DISTRICT)
	await _wait(1.0)


func _part_kt() -> void:
	var d := await _new_career()
	_stock_jokes(60)
	_best(2, SetRules.KT_MINUTE_ID)
	while CalendarRules.weekday(s.day) != 0 or s.block != 0:
		GameSim.advance(s, db, 1, true)
	s.energy = 90
	Game.notify()
	d.ui.close_all()
	d.teleport_to("mothership")
	await _wait(1.0)
	await shot("monday_line")
	check("signup " + str(KillTonyRules.signup(s, db).get("message")), not Scheduler.upcoming(s, 1).is_empty())
	GameSim.advance(s, db, 2, true)
	s.flags["dev_force_bucket"] = "selected"
	d.ui.close_all()
	d.start_kill_tony(str(Scheduler.current(s)[0]["id"]))
	await _wait(1.4)
	await shot("arrive")
	var kt := scene()
	kt.ui.close_all()
	kt._reveal()
	await _wait(0.6)
	await shot("bucket_name")
	kt.ui.close_all()
	kt._called()
	await _wait(1.0)
	await shot("called")
	kt.ui.close_all()
	kt._goto_minute()
	await _wait(1.0)
	await shot("at_mic")
	kt.ui.close_all()
	kt._choose_set(SetRules.KT_MINUTE_ID)
	await _wait(1.0)
	await _play_set(kt.runner, true)
	await shot("results")
	kt.ui.close_all()
	kt._interview()
	await _wait(1.0)
	await shot("interview")
	for i in range(4):
		var ids: Array = kt.night.get("prompts", [])
		var answers: Array = kt.night.get("answers", [])
		if answers.size() >= ids.size():
			break
		kt.ui.close_all()
		var p: Dictionary = kt._prompt_by_id(str(ids[answers.size()]))
		kt._answer(p, p["responses"][0])
		await _wait(0.3)
	kt.ui.close_all()
	kt._interview()
	await _wait(1.2)
	await shot("rewards")
	check("kt appearance counted", int(s.kt.get("appearances", 0)) == 1)
	Game.goto(Game.SCENE_DISTRICT)
	await _wait(0.8)


func _pro(d: Node, tier: int, fame: float, cash: int) -> void:
	s.career_tier = tier
	s.fame = fame
	s.reputation = 90.0
	StatsRules.add_cash(s, cash, "DEV playtest")
	_stock_jokes(75)
	Game.notify()
	d.ui.close_all()


func _leg(ts: Node, i: int, shots: bool, label: String) -> void:
	ts.ui.close_all()
	ts._sales()
	await _wait(0.4)
	if shots:
		await shot(label + "_box_office")
	ts.ui.close_all()
	ts._pick_set()
	await _wait(0.4)
	if shots:
		await shot(label + "_set_pick")
	ts._start_show()
	await _wait(1.0)
	ts.runner._pick("_start")
	await _wait(0.5)
	await shot(label + "_show_%d" % i)
	await _play_set(ts.runner)
	await shot(label + "_results_%d" % i)
	ts.ui.close_all()
	ts._night()
	await _wait(0.8)


func _part_tour() -> void:
	var d := await _new_career()
	_pro(d, 6, 30.0, 20000)
	var planner := TourPlannerUI.new().setup(d.ui, func(_m): pass)
	planner.plan["legs"] = [{"market": "houston", "venue_type": "club"}, {"market": "dallas", "venue_type": "theater"}]
	planner.plan["opener"] = "deshawn"
	planner.plan["marketing"] = 400
	planner._build()
	d.ui.open(planner, 1240)
	await _wait(0.5)
	await shot("planner")
	var res := TourRules.book(s, db, planner.plan)
	check("book: " + str(res.get("message")), bool(res.get("ok", false)))
	d.ui.close_all()
	if not bool(res.get("ok", false)):
		return
	var tr: Dictionary = res["tour"]
	while s.day < int(tr["start_day"]):
		GameSim.advance(s, db, 1, true)
	check("depart", bool(GameSim.run_action(s, db, {"id": "depart_tour", "params": {"tour_id": tr["id"]}}).get("ok", true)))
	d.start_tour()
	await _wait(1.3)
	await shot("arrive")
	var ts := scene()
	for i in range(tr["legs"].size()):
		await _leg(ts, i, i == 0, "leg")
	await shot("home")
	print("[playtest] tour summary: ", TourRules.summary(tr), " tier=", s.career_tier)


func _part_panel() -> void:
	var d := await _new_career()
	_pro(d, 7, 75.0, 900000)
	s.fans["houston"] = 400
	var o := OpportunityRules.create_offer(s, db, "opp_kt_panel", s.day)
	OpportunityRules.accept(s, db, str(o["id"]))
	while s.day < int(o["day"]) or s.block < 2:
		GameSim.advance(s, db, 1, true)
	var cid := ""
	for c in Scheduler.current(s):
		if str(c["kind"]) == "kt_panel":
			cid = str(c["id"])
	d.start_kt_panel(cid)
	await _wait(1.3)
	await shot("intro")
	var kt := scene()
	for i in range(3):
		kt.ui.close_all()
		kt._panel_save("walkup")
		kt._panel_step()
		await _wait(0.6)
		kt.ui.close_all()
		kt._panel_save("set")
		kt._panel_step()
		await _wait(1.0)
		if i == 0:
			await shot("minute")
		kt.ui.close_all()
		kt._panel_react(kt.night["comics"][i], "laugh")
		kt.ui.close_all()
		kt._panel_step()
		await _wait(1.0)
		if i == 0:
			await shot("interview")
		kt.ui.close_all()
		kt._panel_contribute(kt.night["comics"][i], ["roast", "support", "absurd"][i])
		kt.ui.close_all()
		kt.night["idx"] = i + 1
		kt.night["step"] = "walkup"
	kt.ui.close_all()
	kt._panel_end()
	await _wait(1.0)
	await shot("results")
	Game.goto(Game.SCENE_DISTRICT)
	await _wait(1.0)
	d = scene()
	d.ui.close_all()
	var planner := TourPlannerUI.new().setup(d.ui, func(_m): pass)
	planner.plan["legs"] = [{"market": "houston", "venue_type": "arena"}]
	planner.plan["transport"] = "flight"
	planner.plan["price"] = 75
	planner.plan["marketing"] = 2500
	planner.plan["production"] = "spectacle"
	planner.plan["opener"] = "deshawn"
	var res := TourRules.book(s, db, planner.plan)
	planner.free()
	check("arena book: " + str(res.get("message")), bool(res.get("ok", false)))
	if not bool(res.get("ok", false)):
		return
	var tr: Dictionary = res["tour"]
	while s.day < int(tr["start_day"]):
		GameSim.advance(s, db, 1, true)
	TourRules.depart(s, db, str(tr["id"]))
	d.start_tour()
	await _wait(1.3)
	await _leg(scene(), 0, false, "arena")
	await shot("arena_home")
	print("[playtest] arena: ", TourRules.summary(tr), " tier=", s.career_tier)
