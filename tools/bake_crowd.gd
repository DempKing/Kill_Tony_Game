extends SceneTree
## Dev tool. Bakes low-poly seated and standing audience members from the CC0
## Quaternius bodies: poses the skeleton, skins on the CPU, adds hair and
## decimates. Output: assets/models/quaternius/crowd/*.res (one ArrayMesh each;
## UV.x marks the region: 0 skin, 1 top, 2 pants, 3 hair).
##   godot --headless --path . -s res://tools/bake_crowd.gd

const DIR := "res://assets/models/quaternius/"
const VARIANTS := [
	["m_sit_a", "Male", "Hair_SimpleParted", "Sitting_Idle", 0.3, 1300],
	["m_sit_b", "Male", "Hair_Buzzed", "Sitting_Talking", 1.2, 1300],
	["f_sit_a", "Female", "Hair_Long", "Sitting_Idle", 0.8, 1300],
	["f_sit_b", "Female", "Hair_SimpleParted", "Sitting_Talking", 2.1, 1300],
	["m_stand", "Male", "Hair_SimpleParted", "Idle", 0.5, 420],
	["f_stand", "Female", "Hair_Long", "Idle", 1.5, 420],
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "crowd"))
	for v in VARIANTS:
		_bake(v)
	quit()


func _bake(v: Array) -> void:
	var body: Node3D = (load(DIR + "characters/Superhero_%s_FullBody.gltf" % v[1]) as PackedScene).instantiate()
	root.add_child(body)
	var skel: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var anim: Animation = (load(DIR + "animations/ual_basic.res") as AnimationLibrary).get_animation(v[3])
	for t in range(anim.get_track_count()):
		var bone := skel.find_bone(str(anim.track_get_path(t).get_concatenated_subnames()))
		if bone < 0:
			continue
		match anim.track_get_type(t):
			Animation.TYPE_POSITION_3D:
				skel.set_bone_pose_position(bone, anim.position_track_interpolate(t, v[4]))
			Animation.TYPE_ROTATION_3D:
				skel.set_bone_pose_rotation(bone, anim.rotation_track_interpolate(t, v[4]))
	var mask: Image = (load(DIR + "characters/T_%s_ClothesMask.png" % v[1]) as Texture2D).get_image()
	if mask.is_compressed():
		mask.decompress()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for mi in skel.find_children("*", "MeshInstance3D", true, false):
		if str(mi.name) in ["Eyes", "Eyebrows"]:
			continue
		var arr: Array = mi.mesh.surface_get_arrays(0)
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var per := bones.size() / pos.size()
		var skin: Skin = mi.skin
		var mats: Array = []
		for b in range(skin.get_bind_count()):
			var bi := skin.get_bind_bone(b)
			if bi < 0:
				bi = skel.find_bone(skin.get_bind_name(b))
			mats.append(skel.get_bone_global_pose(bi) * skin.get_bind_pose(b))
		# Cull triangles nobody sees from the stage or the back row: fingers stay, inner mouth goes with decimation.
		var map := PackedInt32Array()
		map.resize(pos.size())
		for i in range(pos.size()):
			var p := Vector3.ZERO
			var n := Vector3.ZERO
			for k in range(per):
				var w := weights[i * per + k]
				if w > 0.0:
					var m: Transform3D = mats[bones[i * per + k]]
					p += (m * pos[i]) * w
					n += (m.basis * nrm[i]) * w
			var c := mask.get_pixelv(Vector2i((uv[i] * Vector2(mask.get_size())).clamp(Vector2.ZERO, Vector2(mask.get_size()) - Vector2.ONE)))
			var region := 1.0 if c.r > 0.5 else (2.0 if maxf(c.g, c.b) > 0.5 else 0.0)
			n = n.normalized()
			# Paint the scalp hair-colored so decimated hair never shows bald patches.
			if region == 0.0 and absf(pos[i].x) < 0.12 and (pos[i].y > 1.72 or (pos[i].y > 1.58 and pos[i].z < 0.0)):
				region = 3.0
			if region > 0.0:
				p += n * 0.018
			st.set_normal(n)
			st.set_uv(Vector2(region, 0))
			st.add_vertex(p)
		for i in idx:
			st.add_index(count + i)
		count += pos.size()
	# Hair rides the head bone.
	var hair: Node3D = (load(DIR + "hair/%s.gltf" % v[2]) as PackedScene).instantiate()
	var head := skel.find_bone("Head")
	var hx := skel.get_bone_global_pose(head) * skel.get_bone_global_rest(head).affine_inverse()
	for mi in hair.find_children("*", "MeshInstance3D", true, false):
		var arr: Array = mi.mesh.surface_get_arrays(0)
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for i in range(pos.size()):
			st.set_normal((hx.basis * nrm[i]).normalized())
			st.set_uv(Vector2(3.0, 0))
			st.add_vertex(hx * pos[i])
		for i in (arr[Mesh.ARRAY_INDEX] as PackedInt32Array):
			st.add_index(count + i)
		count += pos.size()
	# Weld UV/normal seams (they block decimation), decimate, then keep only the
	# vertices still in use.
	var raw := st.commit_to_arrays()
	var weld := SurfaceTool.new()
	weld.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seen: Dictionary = {}
	var to := PackedInt32Array()
	to.resize(raw[Mesh.ARRAY_VERTEX].size())
	for i in range(to.size()):
		var key := [Vector3i((raw[Mesh.ARRAY_VERTEX][i] * 700.0).round()), int(raw[Mesh.ARRAY_TEX_UV][i].x)]
		if not seen.has(key):
			seen[key] = seen.size()
			weld.set_normal(raw[Mesh.ARRAY_NORMAL][i])
			weld.set_uv(raw[Mesh.ARRAY_TEX_UV][i])
			weld.add_vertex(raw[Mesh.ARRAY_VERTEX][i])
		to[i] = seen[key]
	for i in raw[Mesh.ARRAY_INDEX]:
		weld.add_index(to[i])
	var lod := weld.generate_lod(1.0, int(v[5]) * 3)
	var full := weld.commit_to_arrays()
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var remap: Dictionary = {}
	for i in lod:
		if not remap.has(i):
			remap[i] = remap.size()
			out.set_normal(full[Mesh.ARRAY_NORMAL][i])
			out.set_uv(full[Mesh.ARRAY_TEX_UV][i])
			out.add_vertex(full[Mesh.ARRAY_VERTEX][i])
	for i in lod:
		out.add_index(remap[i])
	var mesh := out.commit()
	print(v[0], " tris=", lod.size() / 3, " verts=", remap.size(), " aabb=", mesh.get_aabb())
	ResourceSaver.save(mesh, DIR + "crowd/%s.res" % v[0], ResourceSaver.FLAG_COMPRESS)
	hair.free()
	body.free()
