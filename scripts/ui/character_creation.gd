extends Control
## Character creation: name, stage name, looks, background and starting style,
## with a live 3D preview on stage. Backgrounds give hooks, a small skill edge
## and a little starting material; they never lock any career path.

var setup: Dictionary = {"name": "", "stage_name": "", "gender": "male", "appearance": {"skin": 1, "hair": 0, "outfit": 0, "hair_style": 0, "top": 0}, "background": "server_vet", "style": "observational"}
var ui: UiLayer
var _box: VBoxContainer
var _world: Node3D
var _model: Character3D
var _turn: float = -0.25
var _mic: bool = false
var _drag: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = GameSettings.theme
	_build_world()
	var pc := UiKit.panel()
	pc.anchor_bottom = 1.0
	pc.offset_left = 28
	pc.offset_right = 980
	pc.offset_top = 24
	pc.offset_bottom = -24
	add_child(pc)
	var outer := UiKit.vbox(12)
	pc.add_child(outer)
	outer.add_child(UiKit.title("Who's getting off the bus?", 38))
	var sc := UiKit.scroll(300)
	outer.add_child(sc)
	_box = UiKit.vbox(12)
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_box)
	var row := UiKit.hbox(10)
	outer.add_child(row)
	row.add_child(UiKit.quiet("Back to title", func(): Game.goto(Game.SCENE_BOOT)))
	row.add_child(UiKit.grow(UiKit.primary("Get on the bus to Austin", func(): _start())))
	var tools := UiKit.hbox(8)
	tools.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	tools.offset_left = -420
	tools.offset_right = -40
	tools.offset_top = -80
	tools.offset_bottom = -30
	tools.alignment = BoxContainer.ALIGNMENT_END
	add_child(tools)
	tools.add_child(UiKit.with_icon(UiKit.button("Try the mic", func(): _toggle_mic()), "mic"))
	tools.add_child(UiKit.button("Turn around", func(): _turn += PI * 0.5))
	ui = UiLayer.new()
	add_child(ui)
	_build()


func _build_world() -> void:
	_world = Node3D.new()
	add_child(_world)
	StageFx.room_environment(_world, Color("#0c0807"), Color("#d8c8c0"), 0.75)
	Mat3D.box(_world, Vector3(0, -0.05, 0), Vector3(16, 0.1, 10), Mat3D.surface("wood_floor", Color("#c8b08c"), 0.5, 0.4))
	Mat3D.box(_world, Vector3(0, 2.6, -2.4), Vector3(16, 5.4, 0.2), Mat3D.surface("red_brick_03", Color("#c08a76"), 0.6))
	var lamp := Vector3(1.6, 4.6, 3.0)
	var spot := SpotLight3D.new()
	_world.add_child(spot)
	spot.look_at_from_position(lamp, Vector3(0, 0.9, 0))
	spot.light_color = Color("#ffe6c4")
	spot.light_energy = 6.0
	spot.spot_range = 10.0
	spot.spot_angle = 20.0
	spot.shadow_enabled = true
	StageFx.halo(_world, Vector3(0, 0.02, 0), Vector2(3.4, 3.4), Color(1.0, 0.82, 0.55, 0.35), true)
	StageFx.dust(_world, Vector3(0, 1.6, 0.6), Vector3(1.8, 1.4, 1.0), Color("#ffdca8"), 40)
	var wall := OmniLight3D.new()
	wall.position = Vector3(1.6, 2.6, -1.2)
	wall.light_color = Color("#ff9d5a")
	wall.light_energy = 1.6
	_world.add_child(wall)
	var cam := Camera3D.new()
	cam.fov = 34.0
	cam.position = Vector3(-1.05, 1.25, 4.9)
	_world.add_child(cam)
	cam.look_at(Vector3(-1.05, 0.98, 0))
	cam.make_current()


func _process(delta: float) -> void:
	if _model != null:
		if not GameSettings.reduced_motion() and not _drag:
			_turn += delta * 0.12
		_model.rotation.y = lerp_angle(_model.rotation.y, _turn, minf(1.0, delta * 8.0))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_drag = (event as InputEventMouseButton).pressed
	elif event is InputEventMouseMotion and _drag:
		_turn += (event as InputEventMouseMotion).relative.x * 0.01


func _toggle_mic() -> void:
	_mic = not _mic
	_refresh_model()


func _refresh_model() -> void:
	if _model != null:
		_model.queue_free()
	_model = Character3D.create(CharacterArt.look_from(_colors(), setup["appearance"]))
	_model.mic_hand = _mic
	_model.rotation.y = _turn
	_world.add_child(_model)


func _colors() -> Dictionary:
	var ap: Dictionary = Game.db.appearance
	var a: Dictionary = setup["appearance"]
	return {"skin": Color(str(ap["skin"][int(a["skin"])])), "hair": Color(str(ap["hair"][int(a["hair"])])), "outfit": Color(str(ap["outfit"][int(a["outfit"])])), "long_hair": setup["gender"] == "female"}


func _row(title: String) -> HFlowContainer:
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 8)
	h.add_theme_constant_override("v_separation", 6)
	var l := UiKit.bold(title, 19, UiKit.C_DIM)
	l.custom_minimum_size = Vector2(GameSettings.font_size(110), GameSettings.font_size(40))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	_box.add_child(h)
	return h


func _edit(row: Container, key: String, hint: String) -> void:
	var e := LineEdit.new()
	e.text = str(setup[key])
	e.placeholder_text = hint
	e.custom_minimum_size = Vector2(330, 0)
	e.max_length = 30
	e.text_changed.connect(func(t: String): setup[key] = t)
	row.add_child(e)


func _swatch(c: Color, on: bool, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(44, 44)
	b.tooltip_text = tip
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c if st != "hover" else c.lightened(0.12)
		sb.set_corner_radius_all(22)
		if on:
			sb.border_color = Color.WHITE
			sb.set_border_width_all(4)
		b.add_theme_stylebox_override(st, sb)
	if on:
		b.icon = UiKit.icon("check")
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var ink := Color.BLACK if c.get_luminance() > 0.45 else Color.WHITE
		for k in ["icon_normal_color", "icon_hover_color", "icon_focus_color", "icon_pressed_color"]:
			b.add_theme_color_override(k, ink)
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	return b


func _card(title: String, desc: String, foot: String, on: bool, cb: Callable) -> Button:
	var b := UiKit.button("", cb)
	b.theme_type_variation = "SelectedButton" if on else "Button"
	b.custom_minimum_size = Vector2(0, GameSettings.font_size(118))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UiKit.vbox(2)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14
	v.offset_right = -14
	v.offset_top = 10
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var h := UiKit.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if on:
		h.add_child(UiKit.icon_rect("check", 20, UiKit.C_ACCENT))
	h.add_child(UiKit.bold(title, 20))
	v.add_child(h)
	var d := UiKit.label(desc, 17)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(d)
	var f := UiKit.label(foot, 16, UiKit.C_WARN)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(f)
	return b


func _build() -> void:
	var db: ContentDB = Game.db
	UiKit.clear(_box)
	_edit(_row("Name"), "name", "Your name")
	_edit(_row("Stage name"), "stage_name", "What the host will call you")
	var r2 := _row("Gender")
	for gid in ["male", "female"]:
		var g: Dictionary = db.genders.get(gid, {"label": gid.capitalize()})
		var gid_c: String = gid
		r2.add_child(UiKit.option(str(g["label"]), setup["gender"] == gid, func(): _pick("gender", gid_c)))
	for e in [["skin", "Skin"], ["hair", "Hair color"], ["outfit", "Top color"]]:
		var part: String = str(e[0])
		var pr := _row(str(e[1]))
		var opts: Array = db.appearance.get(part, [])
		for i in range(opts.size()):
			var idx := i
			pr.add_child(_swatch(Color(str(opts[i])), int(setup["appearance"][part]) == i, "%s %d" % [e[1], i + 1], func(): _pick_appearance(part, idx)))
	for e in [["hair_style", "Hair", CharacterArt.HAIR_STYLES], ["top", "Outfit", CharacterArt.TOPS]]:
		var part: String = str(e[0])
		var pr := _row(str(e[1]))
		for i in range((e[2] as Array).size()):
			var idx := i
			pr.add_child(UiKit.option(str(e[2][i]), int(setup["appearance"].get(part, 0)) == i, func(): _pick_appearance(part, idx)))
	_box.add_child(UiKit.title("Where you come from", 26, UiKit.C_ACCENT))
	_cards(db.backgrounds, "background", func(b: Dictionary) -> String:
		var bits: Array = []
		for k in b.get("skills", {}):
			bits.append("%s +%d" % [str(k).replace("_", " "), int(b["skills"][k])])
		if b.has("confidence"):
			bits.append("confidence +%d" % int(b["confidence"]))
		return "Starts with " + ", ".join(PackedStringArray(bits)))
	_box.add_child(UiKit.title("How you're funny", 26, UiKit.C_ACCENT))
	_cards(db.styles, "style", func(st: Dictionary) -> String:
		for a in db.show.get("approaches", []):
			if (a.get("styles", {}) as Dictionary).has(str(st["id"])):
				return "Naturally good at: %s" % str(a["label"]).to_lower()
		return "")
	_refresh_model()


func _cards(src: Dictionary, key: String, foot: Callable) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	_box.add_child(g)
	for id in src:
		var it: Dictionary = src[id]
		var id_c: String = str(id)
		g.add_child(_card(str(it["name"]), str(it["desc"]), foot.call(it), setup[key] == id, func(): _pick(key, id_c)))


func _pick(key: String, v: String) -> void:
	setup[key] = v
	if key == "gender":
		setup["appearance"]["hair_style"] = 2 if v == "female" else 0
	_build()


func _pick_appearance(part: String, idx: int) -> void:
	setup["appearance"][part] = idx
	_build()


func _start() -> void:
	var n := str(setup["name"]).strip_edges()
	if n == "":
		ui.info("One thing first", "Give yourself a name.")
		return
	setup["name"] = n
	if str(setup["stage_name"]).strip_edges() == "":
		setup["stage_name"] = n
	Game.start_new_game(setup)
