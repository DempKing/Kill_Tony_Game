class_name Interior3D
extends Node3D
## 3D rooms behind the location screens. Each place is built from boxes, Poly
## Haven props and materials; whoever is there stands or sits in the room.
## Runs inside its own SubViewport world, so it never touches the street.

var loc: Dictionary = {}
var people: Array = []      # [{look, name}]
var player_look: Dictionary = {}
var block: int = 0
var cam: Camera3D
var _t: float = 0.0

const W := 11.0
const D := 7.0
const H := 3.6


func setup(p_loc: Dictionary, p_people: Array, p_player: Dictionary, p_block: int) -> Interior3D:
	loc = p_loc
	people = p_people
	player_look = p_player
	block = p_block
	_build()
	return self


func _c(key: String, fallback: String) -> Color:
	return Color(str((loc.get("interior", {}) as Dictionary).get(key, fallback)))


func _build() -> void:
	var id: String = str(loc.get("id", ""))
	var accent := _c("accent", str(loc.get("sign_color", "#ffffff")))
	var club := id in ["rusty_spur", "lantern", "cellar", "mothership"]
	var day := block < 2
	StageFx.room_environment(self, Color("#0a0808"), Color("#cfc4b8") if not club else accent.lerp(Color("#c8b8a8"), 0.6), 0.62 if club else (0.85 if day else 0.6))
	var spots := [Vector3(-1.5, 0, -0.9), Vector3(1.1, 0, -1.1), Vector3(-2.9, 0, 0.2)]
	match id:
		"transit_stop", "job_board":
			_street(id, day)
		_:
			_shell(id, accent)
			match id:
				"hostel":
					_bunks(accent, day)
				"apartments":
					_apartment(accent, day)
				"diner":
					_counter(accent, true, day)
				"coffee":
					_counter(accent, false, day)
				"mart":
					_mart(accent)
				_:
					_club(id, accent)
	for i in range(mini(people.size(), 3)):
		var c := Character3D.create(people[i]["look"], str(people[i]["name"]), Color("#ffe6b0"))
		c.position = spots[i]
		c.set_tag_scale(0.5)
		c.rotation.y = [0.35, -0.25, 0.6][i]
		add_child(c)
	if not player_look.is_empty():
		var p := Character3D.create(player_look)
		p.position = Vector3(0.1, 0, 1.0) if not people.is_empty() else Vector3(-0.9, 0, 0.0)
		p.rotation.y = PI * 0.86 if not people.is_empty() else 0.3
		add_child(p)
	cam = Camera3D.new()
	cam.fov = 46.0
	add_child(cam)
	cam.make_current()
	_place()


func _place() -> void:
	var sway := 0.0 if GameSettings.reduced_motion() else sin(_t * 0.25) * 0.12
	# The actions panel covers the right side, so look a little to the right.
	cam.look_at_from_position(Vector3(1.0 + sway, 1.95, 4.9), Vector3(1.35, 1.15, -1.6), Vector3.UP)


func _process(delta: float) -> void:
	_t += delta
	_place()


func _light(pos: Vector3, col: Color, energy: float, rng: float = 6.0) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	add_child(l)


func _cyl(pos: Vector3, r0: float, r1: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r0
	cm.bottom_radius = r1
	cm.height = h
	cm.radial_segments = 16
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _prop(id: String, pos: Vector3, rot: float = 0.0, sc: float = 1.0) -> void:
	var m := ModelLib.instance(id, [], sc)
	if m != null:
		m.position = pos
		m.rotation.y = rot
		add_child(m)


func _shell(id: String, accent: Color) -> void:
	var wall_tex: String = {"rusty_spur": "red_brick_03", "lantern": "plastered_wall", "cellar": "concrete_wall_003", "mothership": "", "coffee": "red_brick_03"}.get(id, "plastered_wall")
	var wall := _c("wall", "#555555")
	var wm: Material = Mat3D.surface(wall_tex, wall.lightened(0.35), 0.45) if wall_tex != "" else Mat3D.color(wall.lightened(0.08), 0.7)
	var floor_tex: String = {"mart": "concrete_tiles_02", "cellar": "concrete_tiles_02", "diner": "concrete_tiles_02", "mothership": "dirty_carpet", "lantern": "dirty_carpet"}.get(id, "wood_floor")
	Mat3D.box(self, Vector3(0, -0.05, 0), Vector3(W + 4, 0.1, D * 2), Mat3D.surface(floor_tex, _c("floor", "#333333").lightened(0.5), 0.5, 0.5))
	Mat3D.box(self, Vector3(0, H * 0.5, -D * 0.5), Vector3(W + 4, H, 0.2), wm)
	for sx in [-1.0, 1.0]:
		Mat3D.box(self, Vector3(sx * (W * 0.5 + 0.6), H * 0.5, 0), Vector3(0.2, H, D * 2), wm)
	Mat3D.box(self, Vector3(0, H + 0.05, 0), Vector3(W + 4, 0.1, D * 2), Mat3D.color(wall.darkened(0.55), 0.95))
	Mat3D.box(self, Vector3(0, 0.08, -D * 0.5 + 0.12), Vector3(W + 1, 0.16, 0.04), Mat3D.color(accent.darkened(0.6), 0.6))


func _window(pos: Vector3, day: bool, w: float = 1.7, h: float = 1.4) -> void:
	Mat3D.box(self, pos, Vector3(w + 0.16, h + 0.16, 0.06), Mat3D.color(Color("#3a2e26"), 0.6))
	Mat3D.box(self, pos + Vector3(0, 0, 0.03), Vector3(w, h, 0.03), Mat3D.glow(Color("#cfe4f2") if day else Color("#1c2036"), 0.9))
	for k in [Vector3(0.05, h, 0.05), Vector3(w, 0.05, 0.05)]:
		Mat3D.box(self, pos + Vector3(0, 0, 0.06), k, Mat3D.color(Color("#3a2e26"), 0.6))
	_light(pos + Vector3(0, 0, 0.8), Color("#dcecff") if day else Color("#5a6cb0"), 1.8 if day else 0.6, 5.0)


func _pendant(x: float, z: float, col: Color, energy: float = 1.5) -> void:
	_cyl(Vector3(x, H - 0.45, z), 0.012, 0.012, 0.9, Mat3D.color(Color("#141212"), 0.6))
	_cyl(Vector3(x, H - 0.95, z), 0.05, 0.2, 0.18, Mat3D.color(Color("#2a2422"), 0.4, 0.5))
	_cyl(Vector3(x, H - 1.05, z), 0.1, 0.1, 0.03, Mat3D.glow(col, 1.6))
	StageFx.halo(self, Vector3(x, H - 1.08, z), Vector2(0.9, 0.9), Color(col, 0.45))
	_light(Vector3(x, H - 1.3, z), col, energy, 5.5)


func _sign(accent: Color, size: int = 70, y: float = 2.75, x: float = 0.4) -> void:
	var n := StageFx.neon(self, Vector3(x, y, -D * 0.5 + 0.16), str(loc.get("name", "")).to_upper(), size, accent, 3.6)
	n.outline_size = 6


func _bunks(accent: Color, day: bool) -> void:
	var wood := Mat3D.surface("dark_wood", Color("#c49a70"), 1.0)
	var sheets := ["#7d8fa3", "#a35f4a", "#6f8f6a", "#b59a5a"]
	for i in range(3):
		var x := -4.4 + i * 2.35
		for sx in [-0.95, 0.95]:
			for z in [-3.2, -2.3]:
				Mat3D.box(self, Vector3(x + sx, 1.0, z), Vector3(0.09, 2.0, 0.09), wood)
		for k in range(2):
			var y := 0.45 + k * 1.1
			Mat3D.box(self, Vector3(x, y, -2.75), Vector3(1.98, 0.1, 1.0), wood)
			Mat3D.box(self, Vector3(x, y + 0.13, -2.75), Vector3(1.85, 0.16, 0.9), Mat3D.color(Color("#e9e2d2"), 0.95))
			Mat3D.box(self, Vector3(x + 0.25, y + 0.2, -2.74), Vector3(1.35, 0.1, 0.94), Mat3D.color(Color(str(sheets[(i * 2 + k) % 4])), 0.95))
			Mat3D.box(self, Vector3(x - 0.7, y + 0.25, -2.75), Vector3(0.38, 0.14, 0.6), Mat3D.color(Color("#fbf7ec"), 0.95))
	_window(Vector3(3.5, 1.9, -D * 0.5 + 0.12), day)
	Mat3D.box(self, Vector3(3.6, 0.5, -2.9), Vector3(1.8, 1.0, 0.7), Mat3D.surface("dark_wood", Color("#b08a66"), 1.0))
	_prop("potted_plant_02", Vector3(4.9, 0, -2.6), 0.0, 1.2)
	_pendant(-1.5, -0.8, Color("#ffcf8a"), 1.6)
	_pendant(2.6, -0.9, Color("#ffcf8a"), 1.3)
	_light(Vector3(1, 2.4, 3.0), accent.lerp(Color.WHITE, 0.6), 1.0, 7.0)


func _apartment(accent: Color, day: bool) -> void:
	_window(Vector3(-2.4, 1.9, -D * 0.5 + 0.12), day, 2.2, 1.6)
	_window(Vector3(3.2, 1.9, -D * 0.5 + 0.12), day)
	Mat3D.box(self, Vector3(-2.4, 0.4, -2.6), Vector3(2.5, 0.45, 1.0), Mat3D.color(Color("#4d6470"), 0.95))
	Mat3D.box(self, Vector3(-2.4, 0.85, -3.0), Vector3(2.5, 0.6, 0.25), Mat3D.color(Color("#5a7480"), 0.95))
	Mat3D.box(self, Vector3(3.0, 0.75, -2.5), Vector3(2.0, 0.08, 0.9), Mat3D.surface("dark_wood", Color("#c49a70"), 1.0))
	for sx in [2.1, 3.9]:
		Mat3D.box(self, Vector3(sx, 0.36, -2.5), Vector3(0.08, 0.72, 0.8), Mat3D.surface("dark_wood", Color("#a07a54"), 1.0))
	_prop("classic_laptop", Vector3(3.0, 0.79, -2.5), 0.2)
	_prop("potted_plant_02", Vector3(0.3, 0, -2.9), 0.0, 1.5)
	_pendant(2.4, -0.8, Color("#ffe0b0"), 1.8)
	_light(Vector3(1, 2.4, 3.0), Color("#fff2e0"), 1.2, 7.0)
	_sign(accent, 40, 2.95, 0.5)


## Diner and coffee shop: a counter with stools, shelves, tables.
func _counter(accent: Color, diner: bool, day: bool) -> void:
	var top := Mat3D.color(Color("#e8e2d6") if diner else Color("#caa27a"), 0.3)
	Mat3D.box(self, Vector3(1.4, 0.55, -2.35), Vector3(6.6, 1.1, 0.7), Mat3D.color(Color("#a8322c"), 0.4) if diner else Mat3D.surface("dark_wood", Color("#b98f66"), 1.0))
	Mat3D.box(self, Vector3(1.4, 1.13, -2.3), Vector3(6.8, 0.07, 0.9), top)
	if diner:
		for k in range(3):
			Mat3D.box(self, Vector3(1.4, 0.3 + k * 0.28, -1.99), Vector3(6.62, 0.05, 0.02), Mat3D.color(Color("#d8d8de"), 0.2, 0.9))
	for i in range(5):
		_prop("bar_chair_round_01" if diner else "metal_stool_01", Vector3(-1.2 + i * 1.3, 0, -1.55))
	for sy in [1.75, 2.3]:
		Mat3D.box(self, Vector3(2.4, sy, -3.25), Vector3(4.2, 0.05, 0.3), Mat3D.surface("dark_wood", Color("#a07a54"), 1.0))
		for k in range(13):
			_cyl(Vector3(0.5 + k * 0.31, sy + 0.1, -3.25), 0.055, 0.045, 0.15, Mat3D.color([Color("#f4efe4"), accent.darkened(0.15), Color("#d8a04a")][k % 3], 0.4))
	Mat3D.box(self, Vector3(4.0, 1.42, -2.5), Vector3(0.8, 0.5, 0.45), Mat3D.color(Color("#b9bcc2"), 0.2, 0.9))
	for x in [-4.2, -2.6]:
		_prop("round_wooden_table_01", Vector3(x, 0, -1.7 if x < -4 else -0.4), 0.0, 0.75)
	if not diner:
		_prop("classic_laptop", Vector3(-4.2, 0.62, -1.7), 0.5)
		_prop("potted_plant_02", Vector3(-5.0, 0, -2.9), 0.0, 1.4)
	_window(Vector3(-3.6, 1.95, -D * 0.5 + 0.12), day, 2.2, 1.5)
	for x in [-2.6, 2.9]:
		_pendant(x, -1.4, Color("#ffd08c"), 1.1)
	_light(Vector3(1, 2.4, 3.0), Color("#fff0dc"), 1.0, 7.0)
	_sign(accent, 62, 2.95, 0.9)


func _mart(accent: Color) -> void:
	var metal := Mat3D.color(Color("#c4c8d0"), 0.4, 0.5)
	for i in range(4):
		var x := -4.6 + i * 1.75
		Mat3D.box(self, Vector3(x, 1.1, -3.1), Vector3(1.6, 2.2, 0.1), metal)
		for k in range(4):
			var y := 0.25 + k * 0.55
			Mat3D.box(self, Vector3(x, y, -2.85), Vector3(1.6, 0.04, 0.45), metal)
			for q in range(7):
				var col := Color.from_hsv(fmod(q * 0.11 + k * 0.23 + i * 0.37, 1.0), 0.5, 0.62)
				Mat3D.box(self, Vector3(x - 0.66 + q * 0.22, y + 0.17, -2.8), Vector3(0.16, 0.28 + 0.05 * (q % 2), 0.16), Mat3D.color(col, 0.5))
	# Drinks fridge.
	Mat3D.box(self, Vector3(3.6, 1.2, -3.0), Vector3(2.4, 2.4, 0.7), Mat3D.color(Color("#20242c"), 0.4))
	Mat3D.box(self, Vector3(3.6, 1.2, -2.66), Vector3(2.2, 2.2, 0.02), Mat3D.glow(Color("#bfe2ff"), 0.75))
	for k in range(4):
		for q in range(9):
			_cyl(Vector3(2.65 + q * 0.24, 0.35 + k * 0.52, -2.58), 0.06, 0.06, 0.3, Mat3D.color(Color.from_hsv(fmod(q * 0.17 + k * 0.3, 1.0), 0.7, 0.8), 0.25))
	Mat3D.box(self, Vector3(-4.4, 0.5, 0.2), Vector3(1.0, 1.0, 2.4), Mat3D.color(Color("#3a4a6a"), 0.6))
	for x in [-3.0, 0.0, 3.0]:
		Mat3D.box(self, Vector3(x, H - 0.04, -1.0), Vector3(1.8, 0.05, 0.3), Mat3D.glow(Color("#f2f8ff"), 1.4))
		_light(Vector3(x, H - 0.5, -1.0), Color("#eaf4ff"), 1.5, 5.5)
	_sign(accent, 54, 2.95, -2.0)


func _club(id: String, accent: Color) -> void:
	# A little stage at the back left, the bar on the right.
	var warm := Color("#ffcf90")
	Mat3D.box(self, Vector3(-2.9, 0.2, -2.6), Vector3(4.2, 0.4, 1.7), Mat3D.surface("wood_floor", Color("#c8b08c"), 0.6, 0.4))
	if id in ["lantern", "mothership"]:
		for i in range(9):
			var f := Mat3D.box(self, Vector3(-4.9 + i * 0.5, 1.9, -3.3 + (0.06 if i % 2 else 0.0)), Vector3(0.52, 3.0, 0.08), Mat3D.surface("velour_velvet", Color("#c42c38") if i % 2 else Color("#961f2b"), 0.6))
			f.rotation.y = 0.25 if i % 2 else -0.25
	_cyl(Vector3(-2.9, 1.15, -2.5), 0.015, 0.015, 1.5, Mat3D.color(Color("#a8a8b0"), 0.3, 0.8))
	_cyl(Vector3(-2.9, 0.42, -2.5), 0.2, 0.2, 0.03, Mat3D.color(Color("#2a2a2e"), 0.4, 0.8))
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	ball.mesh = sm
	ball.material_override = Mat3D.color(Color("#b0b0ba"), 0.25, 0.9)
	ball.position = Vector3(-2.9, 1.95, -2.5)
	add_child(ball)
	StageFx.beam(self, Vector3(-2.2, H - 0.1, -1.4), Vector3(-2.9, 0.4, -2.5), 0.8, accent.lerp(Color.WHITE, 0.45), 0.25)
	StageFx.par_can(self, Vector3(-2.2, H - 0.15, -1.4), Vector3(-2.9, 0.4, -2.5), accent)
	StageFx.halo(self, Vector3(-2.9, 0.415, -2.5), Vector2(2.4, 1.6), Color(warm, 0.5), true)
	_light(Vector3(-2.7, 2.4, -1.6), warm, 2.2, 4.5)
	# Bar.
	Mat3D.box(self, Vector3(2.9, 0.55, -2.2), Vector3(4.4, 1.1, 0.7), Mat3D.surface("dark_wood", Color("#c08e64"), 1.0))
	Mat3D.box(self, Vector3(2.9, 1.13, -2.15), Vector3(4.6, 0.07, 0.9), Mat3D.surface("dark_wood", Color("#a07050"), 1.0, 0.35))
	Mat3D.box(self, Vector3(2.9, 1.95, -3.36), Vector3(4.2, 1.5, 0.05), Mat3D.color(Color("#3a322e"), 0.15, 0.7))
	for sy in [1.55, 2.1]:
		Mat3D.box(self, Vector3(2.9, sy, -3.2), Vector3(4.2, 0.04, 0.28), Mat3D.surface("dark_wood", Color("#a07050"), 1.0))
		for k in range(17):
			_cyl(Vector3(0.95 + k * 0.245, sy + 0.17, -3.2), 0.025, 0.05, 0.3, Mat3D.color(Color.from_hsv(fmod(0.05 + k * 0.09, 0.42), 0.75, 0.65), 0.12, 0.2))
	Mat3D.box(self, Vector3(2.9, 2.62, -3.2), Vector3(4.2, 0.03, 0.03), Mat3D.glow(accent, 1.8))
	_light(Vector3(2.9, 2.3, -2.7), accent.lerp(warm, 0.5), 1.8, 4.0)
	for i in range(4):
		_prop("bar_chair_round_01", Vector3(1.3 + i * 1.05, 0, -1.4))
	_prop("round_wooden_table_01", Vector3(-4.0, 0, 0.2), 0.0, 0.75)
	_pendant(2.7, -0.4, warm, 1.4)
	_light(Vector3(1, 2.4, 3.0), warm, 1.1, 7.0)
	_sign(accent, 47, 3.05, 1.08)


func _street(id: String, day: bool) -> void:
	Mat3D.box(self, Vector3(0, -0.05, 0), Vector3(40, 0.1, 30), Mat3D.surface("concrete_tiles_02", Color("#b3aa9d"), 0.5))
	Mat3D.box(self, Vector3(0, 2.6, -4.2), Vector3(40, 5.2, 0.3), Mat3D.surface("factory_brick", Color("#b89a86"), 0.4))
	var sky := Color("#dfeaf4") if day else Color("#ff9d5a")
	_light(Vector3(-3, 3.4, 2.0), sky, 3.0, 11.0)
	_light(Vector3(3, 3.0, 0.5), Color("#ffd9a0"), 2.0 if not day else 1.2, 9.0)
	if id == "transit_stop":
		for sx in [-2.6, 2.2]:
			Mat3D.box(self, Vector3(sx, 1.3, -2.6), Vector3(0.1, 2.6, 0.1), Mat3D.color(Color("#7c8890"), 0.4, 0.7))
		Mat3D.box(self, Vector3(-0.2, 2.65, -2.4), Vector3(5.2, 0.1, 1.6), Mat3D.color(Color("#56636c"), 0.4, 0.5))
		Mat3D.box(self, Vector3(-0.2, 1.4, -3.0), Vector3(4.8, 1.9, 0.04), Mat3D.color(Color(0.7, 0.88, 0.95, 0.25), 0.08))
		Mat3D.box(self, Vector3(-0.6, 0.48, -2.7), Vector3(3.2, 0.08, 0.5), Mat3D.surface("dark_wood", Color("#c49a70"), 1.0))
		StageFx.neon(self, Vector3(3.0, 2.8, -2.4), "BUS", 60, Color("#7fd1ff"))
		Mat3D.box(self, Vector3(3.0, 1.3, -2.45), Vector3(0.08, 2.6, 0.08), Mat3D.color(Color("#7c8890"), 0.4, 0.7))
	else:
		Mat3D.box(self, Vector3(1.3, 1.6, -3.9), Vector3(5.4, 2.2, 0.1), Mat3D.surface("dark_wood", Color("#c49a70"), 1.0))
		var r := RandomNumberGenerator.new()
		r.seed = 4
		for i in range(22):
			var n := Mat3D.box(self, Vector3(-0.9 + (i % 8) * 0.62 + r.randf_range(-0.06, 0.06), 0.95 + int(i / 8.0) * 0.62, -3.83 + i * 0.001), Vector3(0.44, 0.52, 0.01), Mat3D.color(Color(str(["#f4e9cf", "#ffd98a", "#cfe4d2", "#f0b8a0"][r.randi() % 4])), 0.95))
			n.rotation.z = r.randf_range(-0.09, 0.09)
