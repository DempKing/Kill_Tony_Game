class_name StageFx
extends RefCounted
## Stage lighting helpers shared by the club, tour and Kill Tony stages: soft
## light beams, floating dust, lamp housings, bulb borders and glowing signs.

static var _beam_shader: Shader
static var _glow_tex: Texture2D


static func _make_beam_shader() -> Shader:
	if _beam_shader == null:
		_beam_shader = Shader.new()
		_beam_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 col : source_color = vec4(1.0);
uniform float strength = 0.3;
varying float along;
void vertex() { along = UV.y; }
void fragment() {
	// Bright through the middle, nothing at the silhouette, fading with distance.
	float core = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	float fade = smoothstep(1.0, 0.15, along * 2.0);
	float drift = 0.85 + 0.15 * sin(TIME * 0.6 + along * 14.0);
	ALBEDO = col.rgb;
	ALPHA = core * fade * drift * strength;
}
"""
	return _beam_shader


## A soft cone of light from `from` to `to`. Move it with aim().
static func beam(parent: Node3D, from: Vector3, to: Vector3, radius: float, col: Color, strength: float = 0.3) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = _make_beam_shader()
	mat.set_shader_parameter("col", col)
	mat.set_shader_parameter("strength", strength)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = radius
	cm.height = from.distance_to(to)
	cm.radial_segments = 28
	cm.cap_top = false
	cm.cap_bottom = false
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	aim(mi, from, to)
	return mi


static func aim(mi: Node3D, from: Vector3, to: Vector3) -> void:
	var up := (from - to).normalized()   # cylinder +Y points at the lamp
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5)


## Soft round glow (additive billboard or flat quad).
static func glow_texture() -> Texture2D:
	if _glow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.36))
		g.add_point(0.7, Color(1, 1, 1, 0.06))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 128
		gt.height = 128
		_glow_tex = gt
	return _glow_tex


static func halo(parent: Node3D, pos: Vector3, size: Vector2, col: Color, flat: bool = false, billboard: bool = true) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_fog = true
	m.albedo_texture = glow_texture()
	m.albedo_color = col
	if billboard and not flat:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if flat:
		mi.rotation.x = -PI * 0.5
	parent.add_child(mi)
	return mi


## Slow dust in the light.
static func dust(parent: Node3D, center: Vector3, extents: Vector3, col: Color, amount: int = 60) -> void:
	if GameSettings.reduced_motion():
		return
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.gravity = Vector3(0, -0.01, 0)
	p.direction = Vector3(1, 0.3, 0)
	p.spread = 180.0
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.10
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.03)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = glow_texture()
	m.albedo_color = Color(col, 0.55)
	q.material = m
	p.mesh = q
	p.position = center
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)


## A stage lamp housing with a lit lens, pointed at `target`.
static func par_can(parent: Node3D, pos: Vector3, target: Vector3, col: Color) -> void:
	var n := Node3D.new()
	parent.add_child(n)
	n.look_at_from_position(pos, target, Vector3.UP if absf((target - pos).normalized().y) < 0.98 else Vector3.BACK)
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.13
	cm.bottom_radius = 0.17
	cm.height = 0.34
	cm.radial_segments = 14
	body.mesh = cm
	body.rotation.x = PI * 0.5
	body.material_override = Mat3D.color(Color("#141416"), 0.45, 0.5)
	n.add_child(body)
	var lens := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.14
	lm.bottom_radius = 0.14
	lm.height = 0.02
	lens.mesh = lm
	lens.rotation.x = PI * 0.5
	lens.position.z = -0.18
	lens.material_override = Mat3D.glow(col.lightened(0.4), 2.0)
	n.add_child(lens)
	halo(parent, pos + (target - pos).normalized() * 0.25, Vector2(0.9, 0.9), Color(col, 0.55))


## Rows of light bulbs along a list of segments ([from, to]). Returns the
## bulb material pair holder used by chase().
static func bulbs(parent: Node3D, segments: Array, spacing: float, radius: float) -> MultiMeshInstance3D:
	var pts: Array = []
	for s in segments:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var n := maxi(1, int(a.distance_to(b) / spacing))
		for i in range(n):
			pts.append(a.lerp(b, float(i) / n))
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = sm
	mm.instance_count = pts.size()
	for i in range(pts.size()):
		mm.set_instance_transform(i, Transform3D(Basis(), pts[i]))
		mm.set_instance_custom_data(i, Color(float(i), 0, 0, 0))
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.78, 0.42, 1.0);
uniform float speed = 6.0;
varying float lit;
void vertex() { lit = 0.35 + 0.65 * step(1.0, mod(INSTANCE_CUSTOM.x - floor(TIME * speed), 3.0)); }
void fragment() { ALBEDO = mix(col.rgb * 0.25, col.rgb + vec3(0.25), lit); }
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("speed", 0.0 if GameSettings.reduced_motion() else 5.0)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## A neon sign: bright core, colored tube edge, glow on the wall behind it.
static func neon(parent: Node3D, pos: Vector3, text: String, size: int, col: Color, max_width: float = 100.0) -> Label3D:
	var f := UiKit.display_font()
	var fs := size
	while fs > 24 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.01 > max_width:
		fs -= 4
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.01
	halo(parent, pos + Vector3(0, 0, -0.03), Vector2(w * 1.7, fs * 0.01 * 3.6), Color(col, 0.34), false, false)
	var l := Mat3D.label(parent, pos, text, fs, col.lerp(Color.WHITE, 0.38), false, maxi(6, fs / 9))
	l.font = f
	l.outline_modulate = Color(col, 0.95)
	return l


## Filmic look shared by the indoor scenes.
static func room_environment(parent: Node3D, bg: Color, ambient: Color, energy: float) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = bg
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = energy
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 0.85
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	return env
