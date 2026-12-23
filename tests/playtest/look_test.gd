extends Node3D
## DEV ONLY. Renders one art setup to a PNG for quick visual checks:
##   godot --path . res://tests/playtest/look_test.tscn -- --look=dive:set --look=kt:panel --dir=/tmp
## Setups: people, kt:<camera phase>, or a Stage3D style (dive, lantern, cellar,
## secret, road_club, theater, arena) with :<shot> (wide, set, close, crowd, side).


func _ready() -> void:
	var dir := "user://"
	var looks: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			dir = a.split("=")[1]
		elif a.begins_with("--look="):
			looks.append(a.split("=")[1])
	for l in looks:
		var parts: PackedStringArray = str(l).split(":")
		var arg: String = parts[1] if parts.size() > 1 else "set"
		var n := Node3D.new()
		add_child(n)
		match parts[0]:
			"people":
				_people(n)
			"kt":
				var k := KtStage3D.new()
				k.layout = Game.db.stage_layout
				k.partner = Game.db.partner
				k.player_look = CharacterArt.npc_look("#c23b2a", false, 7)
				k.guests = (Game.db.partner["guest_pool"] as Array).slice(0, 2)
				k.player_at_mic = arg != "bucket"
				k.show_bucket = arg == "bucket"
				n.add_child(k)
				k.frame(arg, true)
			_:
				var s := Stage3D.new()
				for v in Game.db.venues.values():
					if str(v.get("stage", {}).get("style", "")) == parts[0]:
						s.stage = v["stage"]
				s.audience_size = 30
				s.player_look = CharacterArt.npc_look("#c23b2a", false, 7)
				s.production = "standard"
				n.add_child(s)
				s.shot(arg, true)
				s.reaction = 0.8
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join("look_%s.png" % str(l).replace(":", "_")))
		n.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func _people(root: Node3D) -> void:
	StageFx.room_environment(root, Color("#3a3f48"), Color.WHITE, 0.5)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	for i in range(7):
		var lk := CharacterArt.npc_look(["#8f3a4a", "#3a5f8f", "#3f7a52", "#c98a2b", "#6b4f8f", "#8a8a90", "#b04030"][i], i % 2 == 1, i * 5 + 2)
		lk["top"] = i % 5
		var c := Character3D.create(lk)
		c.mic_hand = i >= 5 or i == 0
		c.position = Vector3(-2.7 + i * 0.9, 0, 0)
		root.add_child(c)
	var cr := Crowd3D.new()
	var spots := []
	for i in range(8):
		spots.append(Vector3(-2.6 + i * 0.75, 0, -2.6))
	cr.setup(spots, Color.BLACK, Color.WHITE)
	cr.rotation.y = PI
	cr.position = Vector3(-0.2, 1.7, -5.0)
	root.add_child(cr)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.7, 4.6)
	cam.fov = 48
	root.add_child(cam)
	cam.make_current()
