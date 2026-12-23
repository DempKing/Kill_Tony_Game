extends Control
## Title screen: an empty mic in a full room, and the menu.

var ui: UiLayer
var _menu: VBoxContainer
var _stage: Stage3D


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = GameSettings.theme
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage = Stage3D.new()
	_stage.stage = {"style": "dive", "sign": "", "backdrop": "#2a1a10", "light": "#ffcf8a", "floor": "#1a1008"}
	_stage.show_performer = false
	_stage.show_light = false
	_stage.audience_size = 34
	_stage.reduced = GameSettings.reduced_motion()
	add_child(_stage)
	_stage.shot("title", true)
	var fade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.02, 0.02, 0.92))
	g.set_color(1, Color(0.03, 0.02, 0.02, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	fade.texture = gt
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.anchor_bottom = 1.0
	fade.anchor_right = 0.62
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	_menu = UiKit.vbox(10)
	_menu.anchor_bottom = 1.0
	_menu.offset_left = 90
	_menu.offset_right = 560
	_menu.offset_top = 60
	_menu.offset_bottom = -50
	_menu.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_menu)
	ui = UiLayer.new()
	add_child(ui)
	_build()
	Sfx.play_music("room_loop")
	if not Game.db.errors.is_empty():
		ui.info("Content warnings", "Some content failed validation:\n" + "\n".join(PackedStringArray(Game.db.errors.slice(0, 8))))


func _build() -> void:
	UiKit.clear(_menu)
	var full: String = str(ProjectSettings.get_setting("application/config/name", "Kill Tony: The Game"))
	var bits := full.split(":")
	var t := UiKit.title(str(bits[0]).strip_edges().to_upper(), 132)
	t.add_theme_constant_override("line_spacing", -20)
	var head := UiKit.vbox(-34)
	head.add_child(t)
	_menu.add_child(head)
	if bits.size() > 1:
		head.add_child(UiKit.title(str(bits[1]).strip_edges().to_upper(), 46, UiKit.C_ACCENT))
	_menu.add_child(UiKit.label("A comedy career in Austin, Texas. One bus ticket, one bad joke, one minute.", 21, UiKit.C_TEXT))
	_menu.add_child(UiKit.spacer(18))
	var latest: String = SaveManager.latest_slot()
	if latest != "":
		_menu.add_child(UiKit.primary("Continue", func(): _load(latest)))
		_menu.add_child(UiKit.label(str(SaveManager.slot_info(latest).get("summary", latest)), 17, UiKit.C_DIM))
		_menu.add_child(UiKit.with_icon(UiKit.button("New career", func(): Game.goto(Game.SCENE_CREATE)), "bus"))
	else:
		_menu.add_child(UiKit.primary("New career", func(): Game.goto(Game.SCENE_CREATE)))
	_menu.add_child(UiKit.with_icon(UiKit.button("Load", func(): ui.open(SaveUI.new().setup(ui, false), 860)), "save"))
	_menu.add_child(UiKit.with_icon(UiKit.button("Settings", func(): ui.open(SettingsUI.new().setup(ui), 940)), "gear"))
	if not OS.has_feature("web"):
		_menu.add_child(UiKit.with_icon(UiKit.button("Quit", func(): get_tree().quit()), "door"))
	else:
		_menu.add_child(UiKit.label("Progress saves automatically in this browser. Click the game once to turn on sound.", 16, UiKit.C_DIM))
	_menu.add_child(UiKit.spacer(14))
	_menu.add_child(UiKit.label("Prototype. Art, audio and characters are placeholders pending partner approval.", 15, UiKit.C_DIM))
	UiKit.focus_first(_menu)


func _load(slot: String) -> void:
	var res := Game.load_slot(slot)
	if not bool(res.get("ok", false)):
		ui.info("Couldn't load", str(res.get("reason", "")))
