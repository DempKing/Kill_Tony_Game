class_name Character3D
extends Node3D
## A 3D person: Quaternius' CC0 Universal Base Characters (male / female body)
## animated with clips from Quaternius' CC0 Universal Animation Library.
## The base bodies come without clothes, so a shader dresses them: it reads the
## rest-pose position baked by tools/bake_clothing_maps.py, puffs the mesh out
## into loose fabric and draws one of five tops (look.top: tee, flannel, hoodie,
## button-up, jacket), trousers and shoes. Hair hangs off the head bone.
##
## Uses the same `look` dictionaries as the 2D CharacterArt (skin, hair,
## outfit, pants, accent, hair_style, long_hair = female body), so creator
## choices carry over. Feet at the origin; faces +Z.
##
## Pose knobs (set any time): walking, seated, mic_hand, bounce (0..1, laughs),
## anim_override ("Dance", ...). expression is kept for API compatibility;
## the base bodies have no facial rig, so laughs show as body bounce.

const DIR := "res://assets/models/quaternius/"
const ANIMS := DIR + "animations/ual_basic.res"
## Average color of the skin texture, used to re-tint it to any skin tone.
const SKIN_AVG := Color(0.65, 0.465, 0.332)
const HAIR_AVG := 0.56
const FINGER_CURL := 1.1
const HAIR_FILES := {
	"male": ["Hair_SimpleParted", "Hair_SimpleParted", "Hair_Long", "Hair_Buns", "Hair_Buzzed"],
	"female": ["Hair_SimpleParted", "Hair_Buns", "Hair_Long", "Hair_Buns", "Hair_BuzzedFemale"],
}

static var _scenes: Dictionary = {}
static var _lib: AnimationLibrary
static var _body_shader: Shader
static var _hair_shader: Shader
static var _textures: Dictionary = {}

var look: Dictionary = {}
var walking: bool = false
var seated: bool = false
var mic_hand: bool = false
var expression: String = "neutral"
var bounce: float = 0.0
var reduced: bool = false
var anim_override: String = ""

var _body: Node3D
var _skel: Skeleton3D
var _anim: AnimationPlayer
var _label: Label3D
var _mic: Node3D
var _current: String = ""
var _t: float = 0.0
var _spine: int = -1
var _head: int = -1
var _arm: Array = []          # upperarm, lowerarm, hand (the mic arm)
var _fingers: Array = []
var _built: bool = false


static func create(p_look: Dictionary, name_tag: String = "", tag_color: Color = Color.WHITE) -> Character3D:
	var c := Character3D.new()
	c.look = p_look
	c.reduced = GameSettings.reduced_motion()
	c._build()
	if name_tag != "":
		c.set_tag(name_tag, tag_color)
	return c


static func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	return _scenes[path]


static func _tex(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(path)
	return _textures[path]


static func _shaders() -> void:
	if _body_shader != null:
		return
	_body_shader = Shader.new()
	_body_shader.code = """
shader_type spatial;
uniform sampler2D skin_tex : source_color, filter_linear_mipmap;
uniform sampler2D pos_tex : filter_linear;      // rest-pose position, baked per body
uniform vec4 skin_tint : source_color = vec4(1.0);
uniform vec4 shirt : source_color = vec4(0.3, 0.4, 0.6, 1.0);
uniform vec4 accent : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform vec4 pants : source_color = vec4(0.15, 0.15, 0.18, 1.0);
uniform vec4 shoes : source_color = vec4(0.08, 0.08, 0.09, 1.0);
uniform float body_h = 1.8;
uniform int top = 0;   // 0 tee, 1 flannel, 2 hoodie, 3 button-up, 4 jacket
uniform float rim = 0.05;
varying vec3 rest;

vec3 rest_at(vec2 uv) {
	vec3 e = textureLod(pos_tex, uv, 0.0).rgb;
	return vec3(e.r * 1.8 - 0.9, e.g * 1.8, e.b * 0.5 - 0.25);
}
float neck_line(float ax) {
	float base = top == 2 ? 0.838 : 0.822;
	return base + 0.022 * smoothstep(0.035, 0.09, ax);
}
// x = top, y = pants, z = shoes.
vec3 cover(vec3 p) {
	float ax = abs(p.x);
	float yn = p.y / body_h;
	float sleeve = top == 0 ? 0.355 : 0.615;
	float torso = (1.0 - smoothstep(0.17, 0.18, ax)) * step(0.535, yn) * (1.0 - smoothstep(neck_line(ax) - 0.003, neck_line(ax) + 0.003, yn));
	float arm = smoothstep(0.16, 0.17, ax) * (1.0 - smoothstep(sleeve - 0.004, sleeve + 0.004, ax)) * step(0.68, yn);
	float shoe = 1.0 - smoothstep(0.052, 0.058, yn);
	float leg = (1.0 - step(0.535, yn)) * (1.0 - shoe) * (1.0 - step(0.32, ax));
	return vec3(max(torso, arm), leg, shoe);
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	rest = rest_at(UV);
	vec3 c = cover(rest);
	float yn = rest.y / body_h;
	// Loose fabric: the top hangs off the chest, trousers widen toward the hem.
	float bag = c.x * (top == 0 ? 0.012 : (top == 2 ? 0.026 : 0.02));
	bag += c.x * 0.012 * (1.0 - smoothstep(0.53, 0.68, yn)) * (1.0 - step(0.2, abs(rest.x)));
	bag += c.y * mix(0.024, 0.010, smoothstep(0.08, 0.5, yn));
	bag += c.z * 0.008;
	VERTEX += NORMAL * bag;
	// Let the back of a loose top fall straight instead of hugging the waist.
	float drop = c.x * step(rest.z, 0.0) * (1.0 - step(0.18, abs(rest.x)));
	VERTEX -= NORMAL * drop * 0.02 * smoothstep(0.50, 0.53, yn) * (1.0 - smoothstep(0.53, 0.57, yn));
	VERTEX += NORMAL * drop * 0.03 * smoothstep(0.56, 0.62, yn) * (1.0 - smoothstep(0.66, 0.74, yn));
}

void fragment() {
	vec3 p = rest;
	float ax = abs(p.x);
	float yn = p.y / body_h;
	vec3 c = cover(p);
	vec3 skin = texture(skin_tex, UV).rgb * skin_tint.rgb;
	float weave = 0.94 + 0.12 * hash(floor(p.xy * 420.0));
	float front = step(0.0, p.z);
	bool body = ax < 0.17;
	vec3 cloth = shirt.rgb;
	float rough = 0.92;
	if (top == 1) {
		// Flannel: two-way plaid.
		vec2 g = body ? p.xy * 13.0 : vec2(p.x * 13.0, p.z * 13.0 + p.y * 13.0);
		float h1 = step(0.55, fract(g.x));
		float v1 = step(0.55, fract(g.y));
		cloth = mix(shirt.rgb, shirt.rgb * 0.28, 0.5 * h1 + 0.5 * v1);
		float line = max(step(0.93, fract(g.x + 0.25)), step(0.93, fract(g.y + 0.25)));
		cloth = mix(cloth, accent.rgb, line * 0.6);
	} else if (top == 2) {
		// Hoodie: ribbed hem and cuffs, pocket, drawstrings.
		if (yn < 0.56 || ax > 0.585) cloth *= 0.72 + 0.16 * step(0.5, fract(p.x * 90.0 + p.y * 60.0));
		float pk = step(ax, 0.105) * step(0.585, yn) * step(yn, 0.655) * front;
		cloth *= 1.0 - 0.14 * pk;
		cloth *= 1.0 - 0.3 * front * step(abs(yn - 0.655), 0.0022) * step(ax, 0.105);
		if (front > 0.5 && abs(ax - 0.035) < 0.0045 && yn > 0.735) cloth = accent.rgb;
	} else if (top == 3) {
		cloth *= 1.0 - 0.10 * step(0.8, fract((body ? p.x : p.y + p.z) * 34.0));
		if (body && front > 0.5 && ax < 0.017) cloth *= 1.13;
		if (body && front > 0.5 && length(vec2(p.x, (fract(p.y * 11.0) - 0.5) / 11.0)) < 0.0065) cloth = accent.rgb;
		if (yn > 0.80 && body) cloth *= 1.12;
	} else if (top == 0) {
		if (body && front > 0.5 && yn > 0.68 && yn < 0.755) {
			// A little chest print.
			vec2 q = vec2(p.x, p.y - 0.718 * body_h);
			float disc = 1.0 - smoothstep(0.046, 0.049, length(q));
			float bar = step(abs(q.y + q.x * 0.5), 0.011);
			cloth = mix(cloth, accent.rgb, disc * (1.0 - bar));
		}
		if (ax > 0.342) cloth *= 0.85;
	}
	if ((top == 1 || top == 4) && body && front > 0.5) {
		// Worn open over a tee.
		float gap = 0.052 + 0.03 * smoothstep(0.8, 0.55, yn);
		float in_gap = 1.0 - smoothstep(gap - 0.003, gap + 0.003, ax);
		cloth = mix(cloth, top == 4 ? accent.rgb : vec3(0.72, 0.70, 0.66), in_gap);
		cloth *= 1.0 - 0.45 * smoothstep(gap - 0.016, gap, ax) * in_gap;
	}
	if (top == 4) {
		if (yn < 0.565 || ax > 0.59) cloth *= 0.6;
		rough = 0.62;
	}
	vec3 denim = pants.rgb * (0.86 + 0.28 * hash(floor(vec2(p.x + p.z, p.y) * 260.0)));
	denim *= 1.0 + 0.25 * smoothstep(0.1, 0.0, abs(yn - 0.4)) * front;
	denim *= 1.0 - 0.35 * step(yn, 0.066);
	vec3 shoe = mix(shoes.rgb, vec3(0.82, 0.80, 0.76), step(yn, 0.013));
	vec3 col = skin;
	col = mix(col, denim, c.y);
	col = mix(col, cloth * weave, c.x);
	col = mix(col, shoe, c.z);
	// Contact shadow where the top hangs over the waistband.
	col *= 1.0 - 0.45 * c.y * smoothstep(0.515, 0.535, yn);
	ALBEDO = col;
	ROUGHNESS = mix(0.5, rough, max(c.x, max(c.y, c.z)));
	SPECULAR = 0.3;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = col * f * rim * 6.0;
}
"""
	_hair_shader = Shader.new()
	_hair_shader.code = """
shader_type spatial;
uniform sampler2D hair_tex : source_color, filter_linear_mipmap;
uniform vec4 hair_col : source_color = vec4(0.15, 0.1, 0.08, 1.0);
uniform float avg = 0.56;
void fragment() {
	float l = dot(texture(hair_tex, UV).rgb, vec3(0.333));
	ALBEDO = hair_col.rgb * clamp(l / avg, 0.3, 1.8);
	ROUGHNESS = 0.75;
}
"""


func _col(key: String, fallback: Color) -> Color:
	var v: Variant = look.get(key, fallback)
	return v if typeof(v) == TYPE_COLOR else Color(str(v))


func _female() -> bool:
	return bool(look.get("long_hair", false)) or bool(look.get("female", false))


func _build() -> void:
	if _built:
		return
	_built = true
	_shaders()
	var g := "Female" if _female() else "Male"
	var ps := _scene(DIR + "characters/Superhero_%s_FullBody.gltf" % g)
	if ps == null:
		push_error("Character3D: missing Quaternius body")
		return
	_body = ps.instantiate()
	add_child(_body)
	_skel = _body.get_node("Armature/Skeleton3D")
	_spine = _skel.find_bone("spine_03")
	_head = _skel.find_bone("Head")
	_arm = [_skel.find_bone("upperarm_r"), _skel.find_bone("lowerarm_r"), _skel.find_bone("hand_r")]
	for f in ["index", "middle", "ring", "pinky"]:
		for k in range(1, 4):
			_fingers.append(_skel.find_bone("%s_0%d_r" % [f, k]))
	var hair_c := _col("hair", Color("#2a2420"))
	# Body: skin + painted-on outfit.
	var bm := ShaderMaterial.new()
	bm.shader = _body_shader
	var light := "T_Superhero_Female_Light_BaseColor.png" if g == "Female" else "T_Superhero_Male_Ligh.png"
	bm.set_shader_parameter("skin_tex", _tex(DIR + "characters/" + light))
	bm.set_shader_parameter("pos_tex", _tex(DIR + "characters/T_%s_BodyPos.png" % g))
	bm.set_shader_parameter("body_h", 1.775 if g == "Female" else 1.8)
	bm.set_shader_parameter("top", clampi(int(look.get("top", 0)), 0, 4))
	bm.set_shader_parameter("accent", _col("accent", Color("#d8d4c8")))
	var skin := _col("skin", Color("#d9a77f"))
	bm.set_shader_parameter("skin_tint", Color(skin.r / SKIN_AVG.r, skin.g / SKIN_AVG.g, skin.b / SKIN_AVG.b))
	bm.set_shader_parameter("shirt", _col("outfit", Color("#3a5f8f")))
	bm.set_shader_parameter("pants", _col("pants", Color("#23232c")))
	bm.set_shader_parameter("shoes", _col("shoes", Color("#1c1a1d")))
	var hm := ShaderMaterial.new()
	hm.shader = _hair_shader
	hm.set_shader_parameter("hair_tex", _tex(DIR + "hair/T_Hair_1_BaseColor.png"))
	hm.set_shader_parameter("hair_col", hair_c)
	hm.set_shader_parameter("avg", HAIR_AVG)
	for mi in _skel.get_children():
		if mi is MeshInstance3D:
			var n := str(mi.name)
			if n == "Eyebrows":
				mi.material_override = hm
			elif n != "Eyes":
				mi.material_override = bm
	# Hair on the head bone (hair meshes are authored at their rest position).
	var styles: Array = HAIR_FILES["female" if _female() else "male"]
	var hair_id: String = styles[clampi(int(look.get("hair_style", 0)), 0, styles.size() - 1)]
	var hs := _scene(DIR + "hair/%s.gltf" % hair_id)
	if hs != null and _head >= 0:
		var att := BoneAttachment3D.new()
		att.bone_name = "Head"
		_skel.add_child(att)
		var hair: Node3D = hs.instantiate()
		hair.transform = _skel.get_bone_global_rest(_head).affine_inverse()
		att.add_child(hair)
		for mi in hair.find_children("*", "MeshInstance3D", true, false):
			var hm2 := hm.duplicate() as ShaderMaterial
			hm2.set_shader_parameter("hair_tex", _tex(DIR + "hair/T_Hair_%d_BaseColor.png" % (2 if hair_id in ["Hair_Long", "Hair_Buns"] else 1)))
			(mi as MeshInstance3D).material_override = hm2
	# Microphone in the right hand.
	_mic = Node3D.new()
	_skel.add_child(_mic)
	var handle := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.018
	cm.bottom_radius = 0.014
	cm.height = 0.2
	handle.mesh = cm
	handle.material_override = Mat3D.color(Color("#202024"), 0.4, 0.6)
	_mic.add_child(handle)
	var grill := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.035
	sm.height = 0.07
	grill.mesh = sm
	grill.material_override = Mat3D.color(Color("#6a6a74"), 0.3, 0.8)
	grill.position = Vector3(0, 0.11, 0)
	_mic.add_child(grill)
	_mic.visible = false
	# Animation.
	if _lib == null:
		_lib = load(ANIMS)
	_anim = AnimationPlayer.new()
	_body.add_child(_anim)
	_anim.root_node = NodePath("..")
	_anim.add_animation_library("ual", _lib)
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_play(_wanted(), true)


func _wanted() -> String:
	if anim_override != "":
		return anim_override
	if seated:
		return "Sitting_Talking" if bounce > 0.25 else "Sitting_Idle"
	if walking:
		return "Walk"
	if mic_hand:
		return "Idle_Talking"
	return "Idle"


func _play(n: String, instant: bool = false) -> void:
	if n == _current or _anim == null:
		return
	_current = n
	_anim.play("ual/" + n, 0.0 if instant else 0.25)
	if instant:
		# Desync identical clips across a crowd.
		_anim.seek(fmod(absf(position.x * 1.7 + position.z * 0.9 + get_instance_id() % 97 * 0.13), _anim.current_animation_length), true)


func set_tag(text: String, col: Color, height: float = 2.25, size: int = 36) -> void:
	if _label == null:
		_label = Mat3D.label(self, Vector3(0, height, 0), text, size, col, true, 10)
		_label.no_depth_test = true
	_label.position.y = height
	_label.font_size = size
	_label.text = text
	_label.modulate = col


func set_expression(e: String) -> void:
	expression = e


func _process(delta: float) -> void:
	if _anim == null:
		return
	_t += delta
	_play(_wanted())
	_mic.visible = mic_hand
	_anim.advance(0.0 if reduced and not walking else delta)
	if mic_hand:
		_hold_mic()
	# Laughing: a procedural bob of the upper body on top of the clip.
	if bounce > 0.05 and not reduced and _spine >= 0:
		var b := absf(sin(_t * 9.0 + position.x)) * 0.12 * bounce
		var q := _skel.get_bone_pose_rotation(_spine)
		_skel.set_bone_pose_rotation(_spine, q * Quaternion(Vector3.RIGHT, -b))


## Two-bone IK: brings the right hand up so the mic sits at the mouth whatever
## the body clip is doing, curls the fingers and lines the mic up.
func _hold_mic() -> void:
	if _arm.has(-1) or _head < 0:
		return
	var head := _skel.get_bone_global_pose(_head)
	var face := (head.basis * _skel.get_bone_global_rest(_head).basis.inverse()).orthonormalized()
	var mouth := head.origin + face * Vector3(0.0, 0.015, 0.14)
	var target := mouth + face * Vector3(-0.055, -0.15, 0.075)
	var a := _skel.get_bone_global_pose(_arm[0])
	var b := _skel.get_bone_global_pose(_arm[1])
	var c := _skel.get_bone_global_pose(_arm[2])
	var l1 := a.origin.distance_to(b.origin)
	var l2 := b.origin.distance_to(c.origin)
	var to := target - a.origin
	var d := clampf(to.length(), 0.05, (l1 + l2) * 0.995)
	var dir := to.normalized()
	var pole := (Vector3(-0.75, -1.0, 0.1) - dir * Vector3(-0.75, -1.0, 0.1).dot(dir)).normalized()
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var elbow := a.origin + dir * x + pole * sqrt(maxf(0.0, l1 * l1 - x * x))
	_aim_bone(_arm[0], b.origin - a.origin, elbow - a.origin)
	b = _skel.get_bone_global_pose(_arm[1])
	c = _skel.get_bone_global_pose(_arm[2])
	_aim_bone(_arm[1], c.origin - b.origin, target - b.origin)
	for i in range(_fingers.size()):
		if _fingers[i] >= 0:
			var rest := _skel.get_bone_rest(_fingers[i]).basis.get_rotation_quaternion()
			_skel.set_bone_pose_rotation(_fingers[i], rest * Quaternion(Vector3.FORWARD, FINGER_CURL))
	var hand := _skel.get_bone_global_pose(_arm[2])
	var palm := hand.origin + (hand.basis.y.normalized()) * 0.075
	var up := (mouth - palm).normalized()
	var side := up.cross(Vector3.BACK).normalized()
	_mic.transform = Transform3D(Basis(side, up, side.cross(up)), palm + up * 0.04)


func _aim_bone(bone: int, from: Vector3, to: Vector3) -> void:
	var g := _skel.get_bone_global_pose(bone)
	var q := Quaternion(from.normalized(), to.normalized())
	g.basis = Basis(q) * g.basis
	_skel.set_bone_global_pose(bone, g)


## Smaller name tags for close-up rooms.
func set_tag_scale(k: float) -> void:
	if _label != null:
		_label.pixel_size = 0.01 * k
		_label.position.y = 2.02
