class_name PerkRules
extends RefCounted
## Comic levels. Stage time earns XP; every level offers three perks and the
## player keeps one. The offer is derived from the career seed and the level,
## so closing the game never rerolls it. State: stats.xp, flags.perks (ids).


static func xp(s: GameState) -> int:
	return int(s.stats.get("xp", 0))


static func owned(s: GameState) -> Array:
	return s.flags.get("perks", [])


static func has(s: GameState, id: String) -> bool:
	return owned(s).has(id)


## Total XP needed to reach `level` (level 1 is the start).
static func xp_for_level(db: ContentDB, level: int) -> int:
	var total := 0
	for n in range(1, level):
		total += db.bali("leveling.xp_base", 60) + db.bali("leveling.xp_step", 40) * (n - 1)
	return total


static func max_level(db: ContentDB) -> int:
	return mini(db.bali("leveling.max_level", 13), db.perks.size() + 1)


static func level(s: GameState, db: ContentDB) -> int:
	var lv := 1
	while lv < max_level(db) and xp(s) >= xp_for_level(db, lv + 1):
		lv += 1
	return lv


## Progress inside the current level: {level, have, need, frac}.
static func progress(s: GameState, db: ContentDB) -> Dictionary:
	var lv := level(s, db)
	if lv >= max_level(db):
		return {"level": lv, "have": 0, "need": 0, "frac": 1.0}
	var lo := xp_for_level(db, lv)
	var hi := xp_for_level(db, lv + 1)
	return {"level": lv, "have": xp(s) - lo, "need": hi - lo, "frac": clampf(float(xp(s) - lo) / float(hi - lo), 0.0, 1.0)}


static func points(s: GameState, db: ContentDB) -> int:
	return maxi(0, level(s, db) - 1 - owned(s).size())


## Adds XP and returns the number of levels gained.
static func add_xp(s: GameState, db: ContentDB, amount: int) -> int:
	var before := level(s, db)
	s.stats["xp"] = xp(s) + maxi(0, amount)
	return level(s, db) - before


## The three perks on offer for the next unspent level.
static func offer(s: GameState, db: ContentDB) -> Array:
	if points(s, db) <= 0:
		return []
	var pool: Array = []
	for id in db.perks:
		if not has(s, str(id)):
			pool.append(str(id))
	var r := RandomNumberGenerator.new()
	r.seed = hash("%d:perk:%d" % [s.master_seed, owned(s).size()])
	var out: Array = []
	while out.size() < db.bali("leveling.choices", 3) and not pool.is_empty():
		var i := r.randi_range(0, pool.size() - 1)
		out.append(pool[i])
		pool.remove_at(i)
	return out


static func take(s: GameState, db: ContentDB, id: String) -> bool:
	if not offer(s, db).has(id):
		return false
	var o := owned(s).duplicate()
	o.append(id)
	s.flags["perks"] = o
	return true


## Sum of one effect key over every owned perk.
static func fx(s: GameState, db: ContentDB, key: String) -> float:
	var total := 0.0
	for id in owned(s):
		total += float((db.perks.get(str(id), {}) as Dictionary).get("fx", {}).get(key, 0.0))
	return total


static func xp_for_set(db: ContentDB, score: float, kind: String, on_tour: bool) -> int:
	var mults: Dictionary = db.bal("leveling.venue_mult", {})
	var m := float(mults.get("tour" if on_tour else kind, 1.0))
	return int(round((12.0 + score * db.balf("leveling.score_scale", 0.6)) * m))
