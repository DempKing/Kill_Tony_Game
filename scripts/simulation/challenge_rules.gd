class_name ChallengeRules
extends RefCounted
## One optional goal per show, picked from the set's stored seed so a reload
## keeps the same goal. Meeting it earns bonus XP; missing it costs nothing.


static func for_sim(sim: PerformanceSim, timing_on: bool = true) -> Dictionary:
	var pool: Array = []
	var has_tag := false
	var has_fresh := false
	for q in sim.queue:
		has_tag = has_tag or not (q["tag"] as Dictionary).is_empty()
		has_fresh = has_fresh or int(q["exposure"]) == 0
	for c in sim.db.show.get("challenges", []):
		if sim.queue.size() < int(c.get("min_jokes", 1)):
			continue
		match str(c.get("needs", "")):
			"tag":
				if not has_tag:
					continue
			"fresh":
				if not has_fresh:
					continue
			"timing":
				if not timing_on:
					continue
		pool.append(c)
	if pool.is_empty():
		return {}
	return pool[absi(hash("%d:goal" % sim.perf_seed)) % pool.size()]


static func met(c: Dictionary, summary: Dictionary) -> bool:
	var results: Array = summary.get("results", [])
	if c.is_empty() or results.is_empty():
		return false
	var v := float(c.get("value", 0))
	var best := 0.0
	var worst := 100.0
	var perfects := 0
	var fresh := 0
	var tags := 0
	var styles: Dictionary = {}
	for r in results:
		best = maxf(best, float(r["score"]))
		worst = minf(worst, float(r["score"]))
		perfects += 1 if str(r.get("timing", "")) == "perfect" else 0
		fresh += 1 if int(r.get("exposure", 0)) == 0 else 0
		tags += 1 if bool(r.get("tag_used", false)) and float(r.get("tag_score", 0.0)) >= 50.0 else 0
		if str(r.get("approach", "")) != "":
			styles[r["approach"]] = true
	match str(c.get("check", "")):
		"best_score":
			return best >= v
		"worst_score":
			return worst >= v and results.size() >= int(c.get("min_jokes", 1))
		"no_overrun":
			return float(summary.get("overrun_penalty", 0.0)) <= 0.0 and results.size() >= int(c.get("min_jokes", 1))
		"perfects":
			return perfects >= int(v)
		"approaches":
			return styles.size() >= int(v)
		"tag_landed":
			return tags >= int(v)
		"fresh":
			return fresh >= int(v)
		"best_last":
			return results.size() >= 2 and float(results.back()["score"]) >= best
	return false
