class_name Stage3D
extends Node3D
## Generic 3D club stage (open mic, showcase, late show, secret show, road
## clubs, theaters, arenas). Same knobs as the old 2D StageArt so the scene
## controllers barely changed: stage, audience_size, reaction, light_on,
## production, player_look, show_light. Call rebuild() after changing `stage`.
##
## Layout (meters): stage riser x -6..6, front lip at z 0.6, back wall at
## z -4; audience rows from z 2.2 toward the camera (+Z).

var stage: Dictionary = {}
var player_colors: Dictionary = {}
var player_look: Dictionary = {}
var audience_size: int = 30
var reaction: float = 0.0
var light_on: bool = false
var reduced: bool = false
var production: String = ""
var show_light: bool = true
var show_performer: bool = true

var cam: Camera3D
var _root: Node3D
var _performer: Character3D
var _crowd: Crowd3D
var _light_lamp: MeshInstance3D
var _light_label: Label3D
var _light_glow: OmniLight3D
var _beams: Array = []
var _sign: Label3D
var _t: float = 0.0
var _cam_from := Vector3(0, 2.6, 9)
var _look := Vector3(0.3, 1.7, -1.5)
var _cam_tween: Tween
var _shot: String = ""
var _built_key: String = ""
var _crowd_total: int = 0

const H := 0.6   # riser height


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 44.0
	add_child(cam)
	cam.make_current()
	rebuild()


## Kept so older callers that "redraw" still work.
func queue_redraw() -> void:
	rebuild()


func rebuild() -> void:
	var key := "%s|%s|%d|%s|%s" % [str(stage), production, audience_size, str(show_light), str(player_look.size())]
	if key == _built_key and _root != null:
		if _crowd != null:
			_crowd.set_count(_shown())
		return
	_built_key = key
	if _root != null:
		_root.queue_free()
	_root = Node3D.new()
	add_child(_root)
	_beams.clear()
	_light_lamp = null
	var back := Color(str(stage.get("backdrop", "#2a1a10")))
	var light := Color(str(stage.get("light", "#ffcf8a")))
	var floor_c := Color(str(stage.get("floor", "#1a1008")))
	var style: String = str(stage.get("style", "dive"))
	_environment(back, light, style)
	# Room shell: floor, side walls, ceiling.
	var wide := style in ["theater", "arena"]
	var hw := 16.0 if wide else 9.0
	# Early-career rooms (dive, cellar) are grimy; nicer rooms get clean carpet.
	var grimy := style in ["dive", "cellar"]
	var floor_mat: Material = Mat3D.surface("dirty_carpet", Color("#7a6a5c"), 0.5) if grimy else Mat3D.color(back.darkened(0.35), 0.9)
	Mat3D.box(_root, Vector3(0, -0.05, 6), Vector3(hw * 2, 0.1, 24), floor_mat)
	if style != "arena":
		for sx in [-1.0, 1.0]:
			var wall_mat: Material = Mat3D.surface(_wall_tex(style), back.lightened(0.45), 0.4) if _wall_tex(style) != "" else Mat3D.color(back.lightened(0.15), 0.6)
			Mat3D.box(_root, Vector3(sx * hw, 3.5, 6), Vector3(0.2, 7, 24), wall_mat)
		Mat3D.box(_root, Vector3(0, 7.0 if style != "cellar" else 4.6, 6), Vector3(hw * 2, 0.2, 24), Mat3D.color(back.darkened(0.7), 0.9))
	# Back of the room (seen when the camera looks out at the crowd).
	if not wide:
		var top := 7.0 if style != "cellar" else 4.6
		Mat3D.box(_root, Vector3(0, top * 0.5, 11.5), Vector3(hw * 2, top, 0.2), Mat3D.surface("plastered_wall" if _wall_tex(style) == "" else _wall_tex(style), back.lightened(0.4), 0.4))
		Mat3D.box(_root, Vector3(-2.5, 0.6, 10.6), Vector3(9.0, 1.2, 0.7), Mat3D.surface("dark_wood", Color("#c89870"), 1.0))
		for k in range(26):
			_cyl(_root, Vector3(-6.4 + k * 0.31, 2.05 + (0.62 if k % 2 else 0.0), 11.2), 0.035, 0.06, 0.34, Mat3D.color(Color.from_hsv(fmod(0.06 + k * 0.13, 0.45), 0.75, 0.6), 0.15, 0.2))
		for sy in [1.85, 2.47]:
			Mat3D.box(_root, Vector3(-2.5, sy, 11.2), Vector3(8.4, 0.05, 0.3), Mat3D.surface("dark_wood", Color("#a07050"), 1.0))
		_point(Vector3(-2.5, 3.0, 10.4), Color("#ffc070"), 1.8, 6.0)
		var ex := Node3D.new()
		ex.position = Vector3(5.4, 3.0, 11.35)
		ex.rotation.y = PI
		_root.add_child(ex)
		StageFx.neon(ex, Vector3.ZERO, "EXIT", 60, Color("#ff3b2f"))
	# Riser.
	Mat3D.box(_root, Vector3(0, H * 0.5, -1.7), Vector3(12, H, 4.6), Mat3D.surface("wood_floor", floor_c.lerp(Color("#c8b08c"), 0.72), 0.5, 0.42))
	Mat3D.box(_root, Vector3(0, H * 0.5, 0.62), Vector3(12.1, H, 0.06), Mat3D.color(floor_c.darkened(0.4), 0.8))
	Mat3D.box(_root, Vector3(0, H + 0.01, 0.58), Vector3(12.0, 0.03, 0.05), Mat3D.color(Color("#d8b24a"), 0.4, 0.6))
	StageFx.bulbs(_root, [[Vector3(-5.8, H * 0.45, 0.68), Vector3(5.9, H * 0.45, 0.68)]], 0.55, 0.05)
	match style:
		"lantern":
			_lantern(back, light)
		"cellar":
			_cellar(back, light)
		"secret":
			_secret(back, light)
		"road_club":
			_road_club(back, light)
		"theater":
			_theater(back, light)
		"arena":
			_arena(back, light)
		_:
			_dive(back, light)
	# Sign.
	var sign_text := str(stage.get("sign", ""))
	if sign_text != "":
		_sign = StageFx.neon(_root, Vector3(0, 4.55 if style != "cellar" else 3.0, -3.42), sign_text, 150, _neon_color(style, light), 7.0)
	# Key light on the performer, a visible beam, and a colored back light.
	var lamp := Vector3(1.6, 6.2, 4.2) if style != "cellar" else Vector3(1.4, 4.3, 3.6)
	var mark := Vector3(0.6, H, -1.2)
	var spot := SpotLight3D.new()
	_root.add_child(spot)
	spot.look_at_from_position(lamp, mark + Vector3(0, 0.9, 0))
	spot.light_color = light.lerp(Color.WHITE, 0.62)
	spot.light_energy = 7.5
	spot.spot_range = 15.0
	spot.spot_angle = 15.0
	spot.spot_angle_attenuation = 0.6
	spot.shadow_enabled = true
	StageFx.par_can(_root, lamp, mark, light)
	StageFx.beam(_root, lamp, mark, 1.55, light.lerp(Color.WHITE, 0.4), 0.16)
	var back_lamp := Vector3(-2.6, 5.9 if style != "cellar" else 4.2, -3.2)
	var rim := SpotLight3D.new()
	_root.add_child(rim)
	rim.look_at_from_position(back_lamp, mark + Vector3(0, 1.3, 0))
	rim.light_color = _neon_color(style, light)
	rim.light_energy = 5.0
	rim.spot_range = 9.0
	rim.spot_angle = 22.0
	StageFx.par_can(_root, back_lamp, mark + Vector3(0, 1, 0), _neon_color(style, light))
	StageFx.beam(_root, back_lamp, mark, 1.1, _neon_color(style, light), 0.10)
	StageFx.halo(_root, mark + Vector3(0, 0.012, 0), Vector2(4.2, 4.2), Color(light, 0.30), true)
	StageFx.dust(_root, Vector3(0.6, 3.0, 0.8), Vector3(3.0, 2.2, 2.5), light, 70)
	# Mic stand (the mic is in hand), cable, stool with water.
	var stand := _cyl(_root, Vector3(-0.1, H + 0.75, -1.0), 0.02, 0.02, 1.5, Mat3D.color(Color("#9a9aa4"), 0.3, 0.8))
	stand.rotation.z = 0.05
	_cyl(_root, Vector3(-0.1, H + 0.02, -1.0), 0.25, 0.25, 0.04, Mat3D.color(Color("#2a2a2e"), 0.4, 0.8))
	var stool := ModelLib.instance("metal_stool_01")
	if stool != null:
		stool.position = Vector3(2.0, H, -1.9)
		_root.add_child(stool)
		_cyl(_root, Vector3(2.0, H + 1.0, -1.9), 0.035, 0.035, 0.22, Mat3D.color(Color(0.7, 0.85, 1.0, 0.6), 0.1))
	# Time light (open mics).
	if show_light:
		Mat3D.box(_root, Vector3(-4.3, 3.0, -3.66), Vector3(0.7, 1.0, 0.2), Mat3D.color(Color("#1a1414"), 0.6))
		_light_lamp = MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.2
		sph.height = 0.4
		_light_lamp.mesh = sph
		_light_lamp.position = Vector3(-4.3, 3.15, -3.5)
		_root.add_child(_light_lamp)
		_light_label = Mat3D.label(_root, Vector3(-4.3, 2.7, -3.54), "TIME", 26, Color("#a08070"), false, 4)
		_light_glow = OmniLight3D.new()
		_light_glow.position = Vector3(-4.3, 3.15, -3.2)
		_light_glow.light_color = Color(1, 0.15, 0.15)
		_light_glow.omni_range = 4.0
		_root.add_child(_light_glow)
	# Performer.
	if not show_performer:
		_performer = null
		_mic_on_stand()
		_build_crowd(style, light)
		_frame(style)
		return
	var look := player_look if not player_look.is_empty() else CharacterArt.look_from(player_colors)
	_performer = Character3D.create(look)
	_performer.mic_hand = true
	_performer.position = Vector3(0.6, H, -1.2)
	_performer.rotation.y = -0.15
	_root.add_child(_performer)
	_build_crowd(style, light)
	_frame(style)


## Clubs show one figure per audience member. Theaters and arenas treat
## audience_size (capped at 60 by the callers) as a fill fraction of the house.
func _shown() -> int:
	if str(stage.get("style", "")) in ["theater", "arena"]:
		return int(_crowd_total * clampf(audience_size / 60.0, 0.15, 1.0))
	return audience_size


func _wall_tex(style: String) -> String:
	# "" = clean painted wall (no texture).
	return {"dive": "red_brick_03", "lantern": "plastered_wall", "cellar": "concrete_wall_003", "secret": "", "road_club": "factory_brick", "theater": "velour_velvet"}.get(style, "")


func _environment(back: Color, light: Color, style: String) -> void:
	StageFx.room_environment(_root, back.darkened(0.88), back.lerp(light, 0.45).lerp(Color("#b9b4c8"), 0.55), 0.85 if style != "arena" else 0.5)
	var house := OmniLight3D.new()
	house.position = Vector3(0, 5.0, 4.5)
	house.light_color = light
	house.light_energy = 1.7
	house.omni_range = 14.0
	_root.add_child(house)
	# Spill from the stage onto the first rows.
	var spill := OmniLight3D.new()
	spill.position = Vector3(0.6, 2.6, 0.9)
	spill.light_color = light
	spill.light_energy = 1.6
	spill.omni_range = 5.5
	_root.add_child(spill)


static func _neon_color(style: String, light: Color) -> Color:
	return Color(str({"dive": "#ff5a36", "lantern": "#ffb02e", "cellar": "#ff3d9a", "secret": "#4fb4ff", "road_club": "#ff8a2a", "theater": "#ffc24a", "arena": "#ff4a3d"}.get(style, light.to_html(false))))


func _mic_on_stand() -> void:
	var m := _cyl(_root, Vector3(-0.07, H + 1.55, -1.0), 0.03, 0.018, 0.2, Mat3D.color(Color("#1c1c20"), 0.35, 0.6))
	m.rotation.x = 0.5
	var s := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.045
	sm.height = 0.09
	s.mesh = sm
	s.material_override = Mat3D.color(Color("#a8a8b2"), 0.25, 0.9)
	s.position = Vector3(-0.07, H + 1.65, -0.95)
	_root.add_child(s)


func _frame(_style: String) -> void:
	_shot = ""
	shot("wide", true)


## Camera positions. "set" is the working shot (room for the cards at the
## bottom), "close" pushes in for a punchline, "crowd" looks back at the house.
func camera_for(shot_id: String) -> Array:
	var style: String = str(stage.get("style", "dive"))
	var big := style in ["theater", "arena"]
	match shot_id:
		"set":
			return [Vector3(1.35, 2.1, 3.6), Vector3(0.6, 1.2, -1.2), 44.0]
		"title":
			return [Vector3(-2.3, 1.75, 2.9), Vector3(-1.35, 1.62, -1.6), 46.0]
		"close":
			return [Vector3(-0.1, 2.0, 1.7), Vector3(0.6, 1.5, -1.2), 38.0]
		"crowd":
			if big:
				return [Vector3(-1.6, 3.0, -2.9), Vector3(1.2, 1.5, 6.0), 52.0]
			return [Vector3(-0.9, 2.55, -2.7), Vector3(1.3, 1.15, 4.2), 50.0]
		"side":
			return [Vector3(-4.4, 1.9, 2.2), Vector3(0.9, 1.25, -1.0), 42.0]
	if style == "arena":
		return [Vector3(-1.2, 4.6, 13.5), Vector3(0.2, 3.5, -2), 58.0]
	if style == "theater":
		return [Vector3(-0.8, 3.7, 10.5), Vector3(0.2, 2.7, -1.5), 54.0]
	return [Vector3(-0.6, 2.5, 8.6), Vector3(0.3, 1.9, -1.5), 50.0]


func shot(shot_id: String, instant: bool = false, seconds: float = 0.9) -> void:
	if _shot == shot_id and not instant:
		return
	_shot = shot_id
	var c := camera_for(shot_id)
	if _cam_tween != null and _cam_tween.is_valid():
		_cam_tween.kill()
	if instant or reduced or not is_inside_tree():
		_cam_from = c[0]
		_look = c[1]
		cam.fov = c[2]
		_place_camera()
		return
	_cam_tween = create_tween().set_parallel(true)
	_cam_tween.tween_property(self, "_cam_from", c[0], seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_property(self, "_look", c[1], seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_property(cam, "fov", c[2], seconds).set_trans(Tween.TRANS_CUBIC)


func _place_camera() -> void:
	var drift := Vector3.ZERO if reduced else Vector3(sin(_t * 0.23) * 0.09, sin(_t * 0.31) * 0.04, 0.0)
	cam.position = _cam_from + drift
	cam.look_at(_look, Vector3.UP)


func _build_crowd(style: String, light: Color) -> void:
	var rows := 4
	var per_row := 9
	var spread := 7.0
	var gap := 1.15
	match style:
		"theater":
			rows = 7
			per_row = 16
			spread = 12.0
			gap = 1.0
		"arena":
			rows = 10
			per_row = 30
			spread = 15.0
			gap = 1.0
	var spots: Array = []
	for r in range(rows):
		var n := per_row + (r % 2)
		var rise := r * (0.25 if style in ["theater", "arena"] else 0.0)
		for i in range(n):
			var x := -spread + 2.0 * spread * (i + 0.5) / n
			spots.append(Vector3(x, rise, 2.3 + r * gap))
	# Fill from the front rows first, spread evenly within each row.
	_crowd = Crowd3D.new()
	_crowd.setup(spots, Color("#0e0c14"), light.lerp(_neon_color(style, light), 0.4), style != "arena", style not in ["theater", "arena", "cellar"])
	_root.add_child(_crowd)
	_crowd_total = spots.size()
	_crowd.set_count(_shown())
	if style in ["theater", "arena"]:
		for r in range(rows):
			Mat3D.box(_root, Vector3(0, r * 0.25 - 0.1, 2.3 + r * gap + 0.4), Vector3(spread * 2 + 1, 0.2, gap), Mat3D.color(Color("#18141c"), 0.9))


# --- Room styles ---------------------------------------------------------

func _dive(back: Color, light: Color) -> void:
	Mat3D.box(_root, Vector3(0, 3.5, -4.0), Vector3(18, 7, 0.2), Mat3D.surface("red_brick_03", Color("#c08a76"), 0.6))
	# Bar along the right wall with Poly Haven bar chairs and bottles.
	Mat3D.box(_root, Vector3(7.6, 0.55, 3.5), Vector3(1.0, 1.1, 8.0), Mat3D.surface("dark_wood", Color("#c89870"), 1.0))
	Mat3D.box(_root, Vector3(7.6, 1.12, 3.5), Vector3(1.2, 0.06, 8.2), Mat3D.surface("dark_wood", Color("#a07050"), 1.0))
	for i in range(4):
		var ch := ModelLib.instance("bar_chair_round_01")
		if ch != null:
			ch.position = Vector3(6.6, 0, 0.8 + i * 1.8)
			_root.add_child(ch)
	var bottles := ModelLib.instance("wine_bottles_01")
	if bottles != null:
		bottles.position = Vector3(7.7, 1.15, 2.0)
		bottles.rotation.y = PI * 0.5
		_root.add_child(bottles)
	var neon_n := Node3D.new()
	neon_n.position = Vector3(-6.7, 2.9, -3.78)
	_root.add_child(neon_n)
	StageFx.neon(neon_n, Vector3.ZERO, "COLD BEER", 62, Color("#2ec8ff"))
	_posters([Vector3(4.3, 2.6, -3.88), Vector3(5.5, 2.45, -3.88), Vector3(6.6, 2.7, -3.88)])
	_point(Vector3(-6.7, 2.9, -3.0), Color("#2ec8ff"), 1.3, 3.6)
	# String bulbs across the back.
	var strings: Array = []
	for i in range(8):
		var x0 := -8.6 + i * 2.15
		for k in range(4):
			var u0 := k / 4.0
			var u1 := (k + 1) / 4.0
			strings.append([Vector3(x0 + 2.15 * u0, 6.2 - sin(u0 * PI) * 0.45, -3.6), Vector3(x0 + 2.15 * u1, 6.2 - sin(u1 * PI) * 0.45, -3.6)])
	StageFx.bulbs(_root, strings, 0.5, 0.055)
	for x in [-4.0, 4.0]:
		var lamp := ModelLib.instance("hanging_industrial_lamp")
		if lamp != null:
			lamp.position = Vector3(x, 5.6, 2.0)
			_root.add_child(lamp)
		_point(Vector3(x, 5.5, 2.0), light, 0.8, 6.0)


func _lantern(back: Color, light: Color) -> void:
	# Red velvet curtain with folds, sconces, candle-lit tables.
	for i in range(28):
		var f := Mat3D.box(_root, Vector3(-6.75 + i * 0.5, 3.3, -3.9 + (0.08 if i % 2 else 0.0)), Vector3(0.52, 6.6, 0.12), Mat3D.surface("velour_velvet", Color("#d03040") if i % 2 else Color("#a02030"), 0.6))
		f.rotation.y = 0.25 if i % 2 else -0.25
	Mat3D.box(_root, Vector3(0, 6.6, -3.8), Vector3(14, 0.6, 0.3), Mat3D.color(Color("#3a0a10"), 0.6))
	Mat3D.box(_root, Vector3(0, 3.5, -4.1), Vector3(18, 7, 0.2), Mat3D.surface("plastered_wall", back.lightened(0.4), 0.4))
	for sx in [-7.5, 7.5]:
		Mat3D.box(_root, Vector3(sx, 3.0, -3.9), Vector3(0.2, 0.5, 0.2), Mat3D.color(Color("#8a6a30"), 0.3, 0.8))
		_point(Vector3(sx, 3.3, -3.6), light, 1.2, 5.0)
	for i in range(5):
		var tbl := ModelLib.instance("round_wooden_table_01", [], 0.75)
		if tbl != null:
			tbl.position = Vector3(-6.0 + i * 3.0, 0, 3.0 + (i % 2) * 2.2)
			_root.add_child(tbl)
			_cyl(_root, tbl.position + Vector3(0, 0.8, 0), 0.04, 0.04, 0.08, Mat3D.glow(Color("#ffd070"), 3.0))


func _cellar(back: Color, light: Color) -> void:
	Mat3D.box(_root, Vector3(0, 2.3, -4.0), Vector3(18, 4.6, 0.2), Mat3D.surface("concrete_wall_003", Color("#8a8894"), 0.16))
	for y in [4.1, 3.8]:
		var pipe := _cyl(_root, Vector3(0, y, -3.6), 0.12, 0.12, 18.0, Mat3D.color(Color("#5a5a60"), 0.4, 0.7))
		pipe.rotation.z = PI * 0.5
	_cyl(_root, Vector3(-5.0, 2.3, -3.7), 0.1, 0.1, 4.6, Mat3D.color(Color("#5a5a60"), 0.4, 0.7))
	_point(Vector3(0, 3.6, -3.2), light, 1.5, 6.0)


## The Secret Show runs inside the Comedy Mothership, so the room is clean:
## dark acoustic wall panels, wood slats, warm string lights.
func _secret(back: Color, light: Color) -> void:
	Mat3D.box(_root, Vector3(0, 3.5, -4.0), Vector3(18, 7, 0.2), Mat3D.color(Color("#161624"), 0.8))
	for i in range(12):
		Mat3D.box(_root, Vector3(-7.7 + i * 1.4, 3.2, -3.85), Vector3(1.25, 4.6, 0.1), Mat3D.color(Color("#262840") if i % 2 else Color("#20223a"), 0.95))
	for i in range(36):
		Mat3D.box(_root, Vector3(-8.75 + i * 0.5, 6.2, -3.85), Vector3(0.22, 1.2, 0.12), Mat3D.surface("dark_wood", Color("#c8a080"), 1.0))
	for i in range(17):
		_cyl(_root, Vector3(-8 + i, 5.4 + (0.3 if i % 2 == 0 else 0.0), -3.6), 0.06, 0.06, 0.1, Mat3D.glow(light, 3.0))
	Mat3D.box(_root, Vector3(6.0, 2.5, -3.78), Vector3(2.4, 0.7, 0.06), Mat3D.color(Color("#0c0c14"), 0.4))
	Mat3D.label(_root, Vector3(6.0, 2.5, -3.74), "NO PHONES", 40, Color("#ff6060"), false, 4)


func _road_club(back: Color, light: Color) -> void:
	Mat3D.box(_root, Vector3(0, 3.5, -4.0), Vector3(18, 7, 0.2), Mat3D.surface("factory_brick", Color("#b08090"), 0.5))
	Mat3D.box(_root, Vector3(0, 4.7, -3.9), Vector3(7.6, 1.2, 0.1), Mat3D.color(Color("#160e14"), 0.5))
	for e in [[Vector3(0, 5.32, -3.84), Vector3(7.6, 0.05, 0.05)], [Vector3(0, 4.08, -3.84), Vector3(7.6, 0.05, 0.05)], [Vector3(-3.8, 4.7, -3.84), Vector3(0.05, 1.25, 0.05)], [Vector3(3.8, 4.7, -3.84), Vector3(0.05, 1.25, 0.05)]]:
		Mat3D.box(_root, e[0], e[1], Mat3D.glow(light, 2.5))
	Mat3D.box(_root, Vector3(-6.0, 2.6, -3.85), Vector3(1.6, 0.6, 0.1), Mat3D.color(Color("#101010"), 0.6))
	Mat3D.label(_root, Vector3(-6.0, 2.6, -3.78), "2-DRINK MIN", 30, Color("#ffb040"), false, 4)


func _theater(back: Color, light: Color) -> void:
	Mat3D.box(_root, Vector3(0, 3.5, -4.1), Vector3(32, 7, 0.2), Mat3D.color(Color("#1a0c10"), 0.9))
	for i in range(30):
		var f := Mat3D.box(_root, Vector3(-7.25 + i * 0.5, 3.2, -3.9), Vector3(0.52, 6.4, 0.12), Mat3D.surface("velour_velvet", Color("#c02838") if i % 2 else Color("#901828"), 0.6))
		f.rotation.y = 0.25 if i % 2 else -0.25
	var gold := Mat3D.color(Color("#c8a040"), 0.35, 0.8)
	Mat3D.box(_root, Vector3(0, 6.7, -3.6), Vector3(16.4, 0.8, 0.5), gold)
	for sx in [-8.0, 8.0]:
		Mat3D.box(_root, Vector3(sx, 3.4, -3.6), Vector3(0.6, 6.8, 0.5), gold)
	for sx in [-12.5, 12.5]:
		for by in [2.8, 4.8]:
			Mat3D.box(_root, Vector3(sx, by, 1.0), Vector3(3.0, 0.8, 2.0), Mat3D.color(Color("#3a2010"), 0.6))
			Mat3D.box(_root, Vector3(sx, by + 0.42, 1.0), Vector3(3.1, 0.08, 2.1), gold)
			_point(Vector3(sx, by + 0.6, 1.0), light, 0.6, 3.0)


func _arena(back: Color, light: Color) -> void:
	Mat3D.box(_root, Vector3(0, 8, -6), Vector3(40, 16, 0.2), Mat3D.color(Color("#06060c"), 0.9))
	var truss := Mat3D.color(Color("#5a5a66"), 0.4, 0.8)
	Mat3D.box(_root, Vector3(0, 8.0, -1.5), Vector3(20, 0.35, 0.35), truss)
	for sx in [-10.0, 10.0]:
		Mat3D.box(_root, Vector3(sx, 4.0, -1.5), Vector3(0.35, 8.0, 0.35), truss)
	for sx in [-8.0, 0.0, 8.0]:
		_point(Vector3(sx, 6.0, 6.0), Color("#7a5cff") if sx != 0.0 else light, 2.2, 12.0)
	_point(Vector3(-8.8, 5.2, -2.4), light, 1.6, 4.5)
	_point(Vector3(8.8, 5.2, -2.4), light, 1.6, 4.5)
	var beams := {"minimal": 2, "standard": 6, "spectacle": 12}.get(production, 6) as int
	for i in range(beams):
		var x := -9.0 + i * (18.0 / maxf(1.0, beams - 1))
		var col := Color.from_hsv(fmod(0.62 + i * 0.07, 1.0), 0.6, 1.0)
		var cone := StageFx.beam(_root, Vector3(x, 7.8, -1.5), Vector3(x * 0.4, 0.0, 4.0), 1.9, col, 0.30)
		_beams.append([cone, x])
	if production != "minimal":
		for sx in [-11.0, 11.0]:
			Mat3D.box(_root, Vector3(sx * 0.8, 5.2, -4.1), Vector3(5.2, 3.8, 0.2), Mat3D.color(Color("#101828"), 0.4))
			Mat3D.box(_root, Vector3(sx * 0.8, 5.2, -3.98), Vector3(4.9, 3.5, 0.04), Mat3D.glow(Color("#2b2350").lerp(light, 0.12), 0.9))
			var mini := Character3D.create(player_look if not player_look.is_empty() else CharacterArt.look_from(player_colors))
			mini.scale = Vector3.ONE * 1.6
			mini.position = Vector3(sx * 0.8, 3.5, -3.6)
			mini.mic_hand = true
			if show_performer:
				_root.add_child(mini)
			else:
				mini.free()


## Old gig posters: paper, a color block and a couple of ink bars.
func _posters(spots: Array) -> void:
	var inks := ["#c23b2a", "#d9a02a", "#2a6f7a", "#7a3b6f"]
	for i in range(spots.size()):
		var n := Node3D.new()
		n.position = spots[i]
		n.rotation.z = [-0.05, 0.04, -0.02, 0.06][i % 4]
		_root.add_child(n)
		Mat3D.box(n, Vector3.ZERO, Vector3(0.82, 1.15, 0.02), Mat3D.color(Color("#d8cba8"), 0.95))
		Mat3D.box(n, Vector3(0, 0.16, 0.012), Vector3(0.7, 0.62, 0.01), Mat3D.color(Color(inks[i % 4]), 0.95))
		for k in range(3):
			Mat3D.box(n, Vector3(0, -0.26 - k * 0.09, 0.012), Vector3(0.62 - k * 0.14, 0.04, 0.01), Mat3D.color(Color("#2a2420"), 0.95))


# --- Helpers -------------------------------------------------------------

func _cyl(parent: Node3D, pos: Vector3, top: float, bottom: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _point(pos: Vector3, col: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	_root.add_child(l)


func _process(delta: float) -> void:
	_t += delta
	_place_camera()
	reaction = move_toward(reaction, 0.0, delta * 0.35)
	if _crowd != null:
		_crowd.reaction = maxf(_crowd.reaction, reaction)
	if _performer != null:
		var expr := "neutral"
		if reaction > 0.35:
			expr = "laugh"
		elif reaction > 0.1:
			expr = "smile"
		elif reaction < -0.2:
			expr = "nervous"
		_performer.set_expression(expr)
	if _light_lamp != null:
		_light_lamp.material_override = Mat3D.glow(Color("#ff2a2a"), 3.0) if light_on else Mat3D.color(Color("#3a1010"), 0.5)
		_light_label.text = "WRAP UP" if light_on else "TIME"
		_light_label.modulate = Color.WHITE if light_on else Color("#a08070")
		_light_glow.visible = light_on
	if _sign != null and str(stage.get("style", "")) == "cellar" and not reduced:
		_sign.modulate.a = 0.75 + 0.25 * sin(_t * 3.0)
	if not reduced:
		for b in _beams:
			var cone: MeshInstance3D = b[0]
			var x: float = b[1]
			StageFx.aim(cone, Vector3(x, 7.8, -1.5), Vector3(x * 0.4 + sin(_t * 0.8 + x) * 3.0, 0.0, 4.0))
