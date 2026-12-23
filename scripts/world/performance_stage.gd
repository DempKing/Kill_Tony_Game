extends Node3D
## Generic performance scene (open mic, showcases, late shows, The Secret Show).
## Reads the stored performance context, runs the set, applies results once,
## shows explainable feedback, then returns to the district.

var s: GameState
var db: ContentDB
var ctx: Dictionary
var sim: PerformanceSim
var art: Stage3D
var ui: UiLayer
var runner: PerformanceRunner
var _before: Dictionary = {}


func _ready() -> void:
	s = Game.state
	db = Game.db
	if s == null:
		Game.goto(Game.SCENE_BOOT)
		return
	ctx = s.flags.get("active_performance", {})
	if ctx.is_empty():
		Game.goto(Game.SCENE_DISTRICT)
		return
	var venue: Dictionary = db.venues.get(str(ctx["venue_id"]), {})
	sim = GameSim.build_sim(s, db, ctx)
	art = Stage3D.new()
	art.stage = venue.get("stage", {})
	art.reduced = GameSettings.reduced_motion()
	art.audience_size = int(sim.audience.get("size", 30))
	var pa := PlayerActor.new()
	pa.configure(db, s)
	art.player_colors = pa.colors
	art.player_look = pa.look
	pa.free()
	add_child(art)
	ui = UiLayer.new()
	add_child(ui)
	var intro: String = str(venue.get("host_intro", ""))
	if intro != "":
		intro = GameSim.fmt(s, db, intro)
	ui.subtitle_label.visible = false
	runner = PerformanceRunner.new().setup(sim, str(venue.get("name", "")), intro)
	runner.reacted.connect(_on_reacted)
	runner.shot_wanted.connect(func(id: String): art.shot(id))
	runner.finished.connect(_on_finished)
	ui.root.add_child(runner)
	_before = ResultsPanel.snapshot(s)
	Sfx.play_music("room_loop")


func _on_reacted(res: Dictionary) -> void:
	var resp: String = str(res.get("response", "silence"))
	art.reaction = float({"applause": 1.0, "big_laugh": 0.8, "laugh": 0.5, "chuckle": 0.15}.get(resp, -0.5))
	Sfx.play_response(resp)
	art.light_on = sim.elapsed >= sim.slot_seconds


func _on_finished(summary: Dictionary) -> void:
	var applied := GameSim.apply_performance(s, db, ctx, summary)
	SaveManager.autosave()
	Game.notify()
	runner.visible = false
	art.shot("wide")
	Sfx.stop_music()
	Sfx.play("clap" if float(summary["score"]) >= 45.0 else "silence")
	ui.open(ResultsPanel.new().setup(summary, applied, ResultsPanel.diff(s, _before), [], "Head back out", func():
		Sfx.play("confirm")
		Game.goto(Game.SCENE_DISTRICT)), 1160, false)
