class_name Portrait
extends TextureRect
## Head-and-shoulders picture of any Character3D look. Rendered once in a tiny
## viewport, then cached as a texture.

static var _cache: Dictionary = {}

var _look: Dictionary = {}
var _bg: Color = Color("#3a2e28")


func setup(look: Dictionary, size_px: int = 56, bg: Color = Color("#4a3a30")) -> Portrait:
	_look = look
	_bg = bg
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	custom_minimum_size = Vector2(size_px, size_px)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = _round()
	material = m
	return self


## The look a named person has everywhere in the game.
static func npc_look(db: ContentDB, id: String) -> Dictionary:
	if db.npcs.has(id):
		var n: Dictionary = db.npcs[id]
		return StreetNpc.look_for(id, n)
	var pc: Dictionary = db.partner.get("characters", {}).get(id, {})
	var l: Dictionary = pc.get("look", {})
	if l.is_empty():
		return CharacterArt.npc_look("#6b5a4a", false, id.length())
	return {"skin": Color(str(l["skin"])), "hair": Color(str(l["hair"])), "outfit": Color(str(l["outfit"])), "pants": Color(str(l["pants"])), "accent": Color(str(l["accent"])), "hair_style": int(l["hair_style"]), "long_hair": false, "top": 0}


static func _round() -> Shader:
	if not _cache.has("_round"):
		var s := Shader.new()
		s.code = "shader_type canvas_item;\nvoid fragment(){ vec4 c = texture(TEXTURE, UV); float d = distance(UV, vec2(0.5)); c.a *= 1.0 - smoothstep(0.485, 0.5, d); COLOR = c; }"
		_cache["_round"] = s
	return _cache["_round"]


func _ready() -> void:
	var key := str(_look) + _bg.to_html()
	if _cache.has(key):
		texture = _cache[key]
		return
	if DisplayServer.get_name() == "headless":
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(160, 160)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var root := Node3D.new()
	vp.add_child(root)
	var env := StageFx.room_environment(root, _bg, Color.WHITE, 0.75)
	env.glow_enabled = false
	var key_l := DirectionalLight3D.new()
	key_l.rotation_degrees = Vector3(-30, 35, 0)
	key_l.light_energy = 1.1
	key_l.light_color = Color("#fff0dc")
	root.add_child(key_l)
	var c := Character3D.create(_look)
	c.rotation.y = 0.35
	root.add_child(c)
	var cam := Camera3D.new()
	cam.fov = 22
	cam.position = Vector3(0, 1.68, 1.75)
	root.add_child(cam)
	cam.look_at(Vector3(0, 1.6, 0))
	texture = vp.get_texture()
	for i in range(3):
		await get_tree().process_frame
		if not is_inside_tree():
			return
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	var tex := ImageTexture.create_from_image(vp.get_texture().get_image())
	_cache[key] = tex
	texture = tex
	vp.queue_free()
