extends TestCase
## The live show: hand order, deliveries, timing, moods, hecklers, goals, perks.


func _state(seed_value: int = 1) -> GameState:
	var s := new_state(seed_value)
	for fam in ["fam_heat", "fam_bucket", "fam_coffee", "fam_delivery", "fam_bbq"]:
		var jid := make_joke(s, fam, true, true)
		s.jokes[jid]["familiarity"] = 50
	s.skills["delivery"] = 20.0
	return s


func _play(s: GameState, seed_value: int, smart: bool, timing: String, venue: String = "spur_open_mic") -> Dictionary:
	var sim := PerformanceSim.build(s, db(), venue, s.jokes.keys(), seed_value)
	sim.live = true
	while sim.has_next():
		var pick := "straight"
		if smart:
			for a in db().show["approaches"]:
				if sim.approach_value(str(a["id"])) > sim.approach_value(pick):
					pick = str(a["id"])
		sim.perform(0, pick, timing)
		if not sim.heckle.is_empty():
			sim.answer_heckle("roast")
		if sim.awaiting_choice:
			sim.choose("continue")
	return sim.finish()


func test_any_joke_in_hand_can_go_next() -> void:
	var s := _state()
	var ids: Array = s.jokes.keys()
	var sim := PerformanceSim.build(s, db(), "spur_open_mic", ids, 5)
	var r := sim.perform(2, "straight", "good")
	eq(str(r["joke_id"]), str(ids[2]), "the chosen joke is performed")
	eq(sim.queue.size(), ids.size() - 1, "it leaves the hand")
	check(r["factors"].has("approach") and r["factors"].has("timing"), "delivery and timing are explained factors")


func test_plain_performance_is_unchanged_by_new_factors() -> void:
	var s := _state()
	var sim := PerformanceSim.build(s, db(), "spur_open_mic", s.jokes.keys(), 5)
	var r := sim.perform_next()
	check(not r["factors"].has("approach") and not r["factors"].has("timing"), "neutral delivery adds no factors")
	check(sim.heckle.is_empty(), "no hecklers outside the live show")


func test_bigger_rooms_expect_more() -> void:
	var s := _state()
	var bars: Array = []
	for v in ["spur_open_mic", "lantern_showcase"]:
		var sim := PerformanceSim.build(s, db(), v, s.jokes.keys(), 5)
		check(not sim.perform_next()["factors"].has("bar"), "only live shows have expectations")
		bars.append(sim.expectation())
	check(float(bars[1]) > float(bars[0]), "a showcase asks for more than an open mic")
	for k in ["tour_club", "tour_theater", "tour_arena"]:
		check(float(db().show["expectations"].get(k, 0.0)) > float(bars[1]), "%s asks for more than Austin rooms" % k)


func test_timing_grades() -> void:
	var s := _state()
	var sim := PerformanceSim.build(s, db(), "spur_open_mic", s.jokes.keys(), 5)
	eq(sim.grade_timing(0.0, 0.15), "perfect", "dead on the beat")
	eq(sim.grade_timing(0.12, 0.15), "good", "inside the window")
	eq(sim.grade_timing(-0.2, 0.15), "off", "a little early")
	eq(sim.grade_timing(0.6, 0.15), "miss", "way late")
	var w := sim.timing_window(0, "straight")
	check(sim.timing_window(0, "slow") > w and sim.timing_window(0, "big") < w, "slow burn is forgiving, going big is tight")
	s.jokes[s.jokes.keys()[0]]["familiarity"] = 100
	var rehearsed := PerformanceSim.build(s, db(), "spur_open_mic", s.jokes.keys(), 5).timing_window(0, "straight")
	check(rehearsed > w, "rehearsal widens the window")
	s.stress = 100
	s.energy = 0
	check(PerformanceSim.build(s, db(), "spur_open_mic", s.jokes.keys(), 5).timing_window(0, "straight") < rehearsed, "nerves shrink it")


func test_reading_the_room_and_timing_pay_off() -> void:
	var s := _state()
	var totals := {"plain": 0.0, "smart": 0.0, "timed": 0.0, "bad": 0.0}
	var n := 150
	for i in range(n):
		totals["plain"] += float(_play(s, 1000 + i, false, "")["score"])
		totals["smart"] += float(_play(s, 1000 + i, true, "")["score"])
		totals["timed"] += float(_play(s, 1000 + i, true, "perfect")["score"])
		totals["bad"] += float(_play(s, 1000 + i, false, "miss")["score"])
	print("       live averages: plain %.1f, reads room %.1f, + perfect timing %.1f, bad timing %.1f" % [totals["plain"] / n, totals["smart"] / n, totals["timed"] / n, totals["bad"] / n])
	check(totals["smart"] > totals["plain"] + n * 2.0, "matching the room helps")
	check(totals["timed"] > totals["smart"] + n * 6.0, "timing helps")
	check(totals["bad"] < totals["plain"] - n * 4.0, "bad timing hurts")


func test_hecklers_show_up_and_resolve() -> void:
	var s := _state()
	var seen := 0
	var wins := 0
	for i in range(200):
		var sim := PerformanceSim.build(s, db(), "spur_open_mic", s.jokes.keys(), 2000 + i, 0, "bar_crowd")
		sim.live = true
		while sim.has_next():
			sim.perform(0, "straight", "good")
			if not sim.heckle.is_empty():
				seen += 1
				eq(sim.heckle_options().size(), 4, "four comebacks")
				var before := sim.elapsed
				var r := sim.answer_heckle("roast")
				wins += 1 if bool(r["ok"]) else 0
				check(str(r["message"]) != "" and sim.elapsed > before and sim.heckle.is_empty(), "heckle resolved")
			sim.choose("continue")
	check(seen > 60 and seen < 400, "hecklers are regular, not constant (%d in 200 sets)" % seen)
	check(wins > seen * 0.15 and wins < seen * 0.95, "comebacks can go either way (%d/%d)" % [wins, seen])


func test_no_hecklers_in_a_kill_tony_minute() -> void:
	var s := _state()
	for i in range(60):
		var sim := PerformanceSim.build(s, db(), "kill_tony", s.jokes.keys(), i)
		sim.live = true
		while sim.has_next():
			sim.perform(0, "straight", "good")
			check(sim.heckle.is_empty(), "the minute is yours")
			sim.choose("continue")


func test_show_content_is_complete() -> void:
	var d := db()
	for h in d.show["hecklers"]:
		for tone in d.show["tones"]:
			check(h["win"].has(tone) and h["tones"].has(tone), "%s answers %s" % [h["id"], tone])
	for a in d.show["approaches"]:
		for m in d.show["moods"]:
			check(a["moods"].has(m), "%s rated for %s" % [a["id"], m])
	for m in d.show["moods"]:
		check(d.show["moods"].has(d.show["moods"][m]["up"]) and d.show["moods"].has(d.show["moods"][m]["down"]), "mood %s links" % m)


func test_goals() -> void:
	var s := _state()
	var sim := PerformanceSim.build(s, db(), "spur_open_mic", s.jokes.keys(), 77)
	var c := ChallengeRules.for_sim(sim)
	check(not c.is_empty(), "a goal is offered")
	eq(str(c["id"]), str(ChallengeRules.for_sim(PerformanceSim.build(s, db(), "spur_open_mic", s.jokes.keys(), 77))["id"]), "same show, same goal")
	var good := {"results": [{"score": 50.0, "timing": "perfect", "approach": "slow"}, {"score": 80.0, "timing": "perfect", "approach": "big"}], "overrun_penalty": 0.0}
	check(ChallengeRules.met({"check": "perfects", "value": 2}, good), "two perfect beats")
	check(ChallengeRules.met({"check": "best_last", "value": 1}, good), "closed strong")
	check(not ChallengeRules.met({"check": "worst_score", "value": 60}, good), "missed goals are missed")


func test_levels_and_perks() -> void:
	var s := _state()
	var d := db()
	eq(PerkRules.level(s, d), 1, "start at level 1")
	check(PerkRules.offer(s, d).is_empty(), "nothing to pick yet")
	eq(PerkRules.add_xp(s, d, PerkRules.xp_for_level(d, 3)), 2, "gained two levels")
	eq(PerkRules.points(s, d), 2, "two picks")
	var o := PerkRules.offer(s, d)
	eq(o.size(), 3, "three perks offered")
	eq(o, PerkRules.offer(s, d), "the offer never rerolls")
	check(not PerkRules.take(s, d, "nope"), "can't take what isn't offered")
	check(PerkRules.take(s, d, str(o[0])), "take one")
	check(not PerkRules.offer(s, d).has(o[0]), "owned perks aren't offered again")
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	eq(PerkRules.owned(back), PerkRules.owned(s), "perks survive a save")
	s.flags["perks"] = d.perks.keys()
	s.stats["xp"] = 999999
	check(PerkRules.points(s, d) == 0 and PerkRules.offer(s, d).is_empty(), "fully levelled careers stay valid")


func test_perks_change_play() -> void:
	var s := _state()
	var plain := PerformanceSim.build(s, db(), "spur_open_mic", s.jokes.keys(), 9)
	s.flags["perks"] = ["metronome", "cold_open", "iron_lungs"]
	var perked := PerformanceSim.build(s, db(), "spur_open_mic", s.jokes.keys(), 9)
	check(perked.timing_window(0, "straight") > plain.timing_window(0, "straight"), "Metronome widens timing")
	perked.perform(0, "big", "good")
	plain.perform(0, "big", "good")
	check(float(perked.results[0]["score"]) > float(plain.results[0]["score"]), "Cold Open lifts the first joke")
	check(perked.energy_spent == 0 and plain.energy_spent > 0, "Iron Lungs saves energy")


func test_sets_pay_xp_once() -> void:
	var s := _state()
	SetRules.save_setlist(s, SetRules.DEFAULT_ID, "", s.jokes.keys())
	var b := GameSim.begin_performance(s, db(), "spur_open_mic", SetRules.DEFAULT_ID, "")
	var sum := _play(s, 3, true, "good")
	var r := GameSim.apply_performance(s, db(), b["context"], sum)
	check(int(r["xp"]) > 0 and PerkRules.xp(s) == int(r["xp"]), "XP earned")
	GameSim.apply_performance(s, db(), b["context"], sum)
	eq(PerkRules.xp(s), int(r["xp"]), "applied once")
