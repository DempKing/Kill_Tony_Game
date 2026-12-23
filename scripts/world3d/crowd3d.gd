class_name Crowd3D
extends Node3D
## A live audience: low-poly people (baked from the CC0 Quaternius bodies by
## tools/bake_crowd.gd) drawn as a few MultiMeshes, so a packed house costs a
## handful of draw calls. Faces -Z (toward the stage). All motion happens in
## the shader; `reaction` (-1..1) makes them rock, bounce and lean in.

const DIR := "res://assets/models/quaternius/crowd/"
const SIT := ["m_sit_a", "f_sit_a", "m_sit_b", "f_sit_b"]
const STAND := ["m_stand", "f_stand"]
const TOPS := ["#7c3640", "#35566b", "#5d6b78", "#44604a", "#604a70", "#8c3a24", "#2b3b52", "#9aa0a6", "#3d6d70", "#34343c"]
const SKINS := ["#f1d2b6", "#d9a77f", "#b07a52", "#7d4f32", "#e0b090", "#4b2e1f"]
const HAIRS := ["#1d1a18", "#5a3a22", "#a8743d", "#2a2420", "#8a8680", "#7a2f1c"]

static var _shader: Shader

var reaction: float = 0.0
var reduced: bool = false
var _mats: Array = []
var _shown_reaction: float = 0.0
var _parts: Array = []       # [MultiMesh, Array of spot indices]
var _chairs: MultiMesh
var _total: int = 0


## `rim_col` is the stage light spilling back over the first rows.
func setup(spots: Array, _body_col: Color, rim_col: Color, seated: bool = true, chairs: bool = true) -> Crowd3D:
	reduced = GameSettings.reduced_motion()
	_total = spots.size()
	var kinds: Array = SIT if seated else STAND
	var groups: Array = []
	for k in kinds:
		groups.append([])
	for i in range(spots.size()):
		groups[(i * 7 + i / 5) % kinds.size()].append(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4117
	for k in range(kinds.size()):
		var mesh: Mesh = load(DIR + str(kinds[k]) + ".res")
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = groups[k].size()
		for j in range(groups[k].size()):
			var i: int = groups[k][j]
			var size := rng.randf_range(0.93, 1.05)
			var p: Vector3 = spots[i] + Vector3(rng.randf_range(-0.09, 0.09), 0, rng.randf_range(-0.09, 0.09))
			mm.set_instance_transform(j, Transform3D(Basis(Vector3.UP, PI + rng.randf_range(-0.25, 0.25)).scaled(Vector3.ONE * size), p))
			mm.set_instance_color(j, Color(TOPS[rng.randi() % TOPS.size()]))
			mm.set_instance_custom_data(j, Color(float(rng.randi() % SKINS.size()), float(rng.randi() % HAIRS.size()), rng.randf(), rng.randf()))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var mat := _material(rim_col)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_mats.append(mat)
		_parts.append([mm, groups[k]])
	if seated and chairs:
		_build_chairs(spots)
	return self


static func _material(rim: Color) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		var skins := ""
		var hairs := ""
		for c in SKINS:
			var sc := Color(str(c)).srgb_to_linear()
			skins += "vec3(%f,%f,%f)," % [sc.r, sc.g, sc.b]
		for c in HAIRS:
			var hc := Color(str(c)).srgb_to_linear()
			hairs += "vec3(%f,%f,%f)," % [hc.r, hc.g, hc.b]
		_shader.code = """
shader_type spatial;
render_mode cull_back;
uniform vec4 rim : source_color = vec4(1.0);
uniform float react = 0.0;
uniform float still = 0.0;
varying vec3 tint;
varying float rough;
const vec3 SKINS[6] = {%s};
const vec3 HAIRS[6] = {%s};
void vertex() {
	int region = int(UV.x + 0.5);
	vec4 seed = INSTANCE_CUSTOM;
	vec3 top = pow(COLOR.rgb, vec3(1.7));
	if (region == 0) tint = SKINS[int(seed.x + 0.5)] * 0.8;
	else if (region == 1) tint = top;
	else if (region == 2) tint = mix(vec3(0.02, 0.025, 0.04), vec3(0.06, 0.05, 0.045), seed.z);
	else tint = HAIRS[int(seed.y + 0.5)];
	rough = region == 0 ? 0.6 : 0.95;
	// Upper body moves, feet stay planted.
	float up = smoothstep(0.45, 1.3, VERTEX.y);
	float ph = seed.z * 40.0;
	float live = 1.0 - still;
	float laugh = max(react, 0.0);
	VERTEX.x += sin(TIME * (0.5 + seed.w * 0.5) + ph) * 0.025 * up * live;
	VERTEX.z += sin(TIME * 0.7 + ph * 1.7) * 0.012 * up * live;
	// Laughing: rock back and forth, shoulders shaking, each on their own beat.
	float joins = step(seed.w, 0.25 + laugh);
	VERTEX.z -= (0.10 + 0.10 * sin(TIME * (6.0 + seed.w * 3.0) + ph)) * up * laugh * joins * live;
	VERTEX.y += abs(sin(TIME * (9.0 + seed.z * 4.0) + ph)) * 0.05 * up * laugh * joins * live;
	// A dead room slumps.
	VERTEX.z += 0.08 * up * max(-react, 0.0);
}
void fragment() {
	ALBEDO = tint;
	ROUGHNESS = rough;
	SPECULAR = 0.2;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim.rgb * f * 0.16;
}
""" % [skins.trim_suffix(","), hairs.trim_suffix(",")]
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("rim", rim)
	m.set_shader_parameter("still", 1.0 if GameSettings.reduced_motion() else 0.0)
	return m


func _build_chairs(spots: Array) -> void:
	var st := SurfaceTool.new()
	for b in [[Vector3(0, 0.42, 0), Vector3(0.44, 0.05, 0.44)], [Vector3(0, 0.72, 0.22), Vector3(0.42, 0.34, 0.04)], [Vector3(-0.19, 0.4, 0.21), Vector3(0.03, 0.8, 0.03)], [Vector3(0.19, 0.4, 0.21), Vector3(0.03, 0.8, 0.03)], [Vector3(-0.19, 0.2, -0.19), Vector3(0.03, 0.42, 0.03)], [Vector3(0.19, 0.2, -0.19), Vector3(0.03, 0.42, 0.03)]]:
		var bm := BoxMesh.new()
		bm.size = b[1]
		st.append_from(bm, 0, Transform3D(Basis(), b[0]))
	_chairs = MultiMesh.new()
	_chairs.transform_format = MultiMesh.TRANSFORM_3D
	_chairs.mesh = st.commit()
	_chairs.instance_count = spots.size()
	for i in range(spots.size()):
		_chairs.set_instance_transform(i, Transform3D(Basis(), spots[i] + Vector3(0, 0, 0.1)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _chairs
	mi.material_override = Mat3D.color(Color("#1b1512"), 0.55)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Shows the first `n` seats as taken (chairs stay).
func set_count(n: int) -> void:
	for p in _parts:
		var c := 0
		for i in p[1]:
			if int(i) < n:
				c += 1
		(p[0] as MultiMesh).visible_instance_count = c


func _process(delta: float) -> void:
	reaction = move_toward(reaction, 0.0, delta * 0.3)
	_shown_reaction = lerpf(_shown_reaction, reaction, 1.0 - exp(-delta * 8.0))
	for m in _mats:
		(m as ShaderMaterial).set_shader_parameter("react", _shown_reaction)
