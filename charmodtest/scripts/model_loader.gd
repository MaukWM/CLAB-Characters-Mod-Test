# Swaps Cirno's body for a character's own model, keeping Cirno's skeleton and animations.
#
# characters/<id>/model.glb is loaded at runtime (the shipped game has no importer) and its meshes
# are skinned onto Cirno's skeleton, so they play Cirno's animations. This only looks right when the
# model was rigged on Cirno's rig: same rest pose. Bones Cirno does not have follow their nearest
# parent that she does have.
#
# The meshes get Cirno's look: her two-sided unshaded material, with characters/<id>/texture.png or
# else the texture inside the glb.
extends RefCounted

const MODEL_FILE := "model.glb"
const TEXTURE_FILE := "texture.png"
# Cirno's own material: unshaded, sharp pixels, fades out when the camera gets very close.
const LOOK_TEMPLATE := "res://models/src/Cirno/material_cirno_nocull.tres"


static func apply(player: Node, dir: String) -> void:
	var path := dir + MODEL_FILE
	if dir.is_empty() or not FileAccess.file_exists(path):
		return

	var skeleton := player.get_node_or_null("%Skin/Armature/Skeleton3D") as Skeleton3D
	if skeleton == null:
		push_warning("CharModTest Model: Cirno's skeleton not found, keeping Cirno")
		return

	var state := GLTFState.new()
	var gltf := GLTFDocument.new()
	if gltf.append_from_file(path, state) != OK:
		push_warning("CharModTest Model: cannot read %s, keeping Cirno" % path)
		return
	var model := gltf.generate_scene(state)
	if model == null:
		push_warning("CharModTest Model: %s has no scene, keeping Cirno" % path)
		return

	var meshes: Array[MeshInstance3D] = []
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null:
			push_warning("CharModTest Model: %s is not skinned to the armature, skipped" % mesh.name)
		else:
			meshes.append(mesh)
	if meshes.is_empty():
		push_warning("CharModTest Model: %s has no skinned meshes, keeping Cirno" % path)
		model.free()
		return

	# Blender exports DEF_Bicep.L as DEF_Bicep_L, while the game's skeleton kept the dots.
	var bone_names := {}
	for i in skeleton.get_bone_count():
		bone_names[_key(skeleton.get_bone_name(i))] = skeleton.get_bone_name(i)

	# Cirno's meshes sit on render layer 2, which the blob shadow and footprint decals skip.
	var layers := 2
	for child in skeleton.get_children():
		if child is MeshInstance3D:
			layers = child.layers
			child.visible = false

	var bound := {}   # the model's Skin -> a copy bound to Cirno's bones by name
	for mesh in meshes:
		if not bound.has(mesh.skin):
			var model_skeleton := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
			bound[mesh.skin] = _bind_to_cirno(mesh.skin, model_skeleton, skeleton, bone_names)
		mesh.skin = bound[mesh.skin]
		mesh.reparent(skeleton, false)
		mesh.skeleton = NodePath("..")
		mesh.layers = layers

	model.free()
	_apply_look(meshes, _load_texture(dir + TEXTURE_FILE))
	print("CharModTest Model: loaded %s (%d meshes)" % [path, meshes.size()])


# The loader binds each vertex group by bone index into the model's own skeleton. Cirno's skeleton
# orders its bones differently, so every bind is pointed at Cirno's bone by name instead.
static func _bind_to_cirno(skin: Skin, model_skeleton: Skeleton3D, skeleton: Skeleton3D, bone_names: Dictionary) -> Skin:
	var copy := skin.duplicate() as Skin
	var off_rig: Array[String] = []
	for i in copy.get_bind_count():
		var bone := str(copy.get_bind_name(i))
		if bone.is_empty() and model_skeleton != null:
			bone = model_skeleton.get_bone_name(copy.get_bind_bone(i))
		var key := _key(bone)
		if bone_names.has(key):
			copy.set_bind_name(i, bone_names[key])
			if model_skeleton != null and not _same_rest(model_skeleton, bone, skeleton, bone_names[key]):
				off_rig.append(bone)
			continue

		# Cirno lacks this bone: glue it to its nearest parent she does have, by giving it that
		# parent's rest pose, so this part of the mesh moves rigidly with the parent.
		var parent := model_skeleton.find_bone(bone) if model_skeleton != null else -1
		while parent >= 0 and not bone_names.has(_key(model_skeleton.get_bone_name(parent))):
			parent = model_skeleton.get_bone_parent(parent)
		if parent < 0:
			push_warning("CharModTest Model: Cirno has no bone %s or any parent of it" % bone)
			copy.set_bind_name(i, bone)
			continue
		var parent_name := model_skeleton.get_bone_name(parent)
		print("CharModTest Model: Cirno has no bone %s, it follows %s" % [bone, parent_name])
		copy.set_bind_name(i, bone_names[_key(parent_name)])
		copy.set_bind_pose(i, model_skeleton.get_bone_global_rest(parent).affine_inverse())

	if not off_rig.is_empty():
		push_warning("CharModTest Model: %d bones rest somewhere else than Cirno's (first: %s), the model will look distorted" % [off_rig.size(), off_rig[0]])
	return copy


# True when the bone rests in the same place on both rigs, within a millimetre and half a degree.
static func _same_rest(model_skeleton: Skeleton3D, model_bone: String, skeleton: Skeleton3D, cirno_bone: String) -> bool:
	var a := model_skeleton.get_bone_global_rest(model_skeleton.find_bone(model_bone))
	var b := skeleton.get_bone_global_rest(skeleton.find_bone(cirno_bone))
	var diff := a.affine_inverse() * b
	return diff.origin.length() < 0.001 and diff.basis.get_euler().length() < 0.01


# Every surface gets a copy of Cirno's material with texture.png, or with the texture the glb gives
# that surface. A surface with neither keeps the glb's own material.
static func _apply_look(meshes: Array[MeshInstance3D], texture: Texture2D) -> void:
	var template := load(LOOK_TEMPLATE) as BaseMaterial3D
	if template == null:
		push_warning("CharModTest Model: Cirno's material not found, the model keeps its own")
		return
	var looks := {}   # texture -> Cirno's material using it
	for mesh in meshes:
		for s in mesh.mesh.get_surface_count():
			var tex := texture
			if tex == null:
				var own := mesh.get_active_material(s) as BaseMaterial3D
				tex = own.albedo_texture if own != null else null
			if tex == null:
				continue
			if not looks.has(tex):
				var look := template.duplicate() as BaseMaterial3D
				look.albedo_texture = tex
				looks[tex] = look
			mesh.set_surface_override_material(s, looks[tex])


# Loose PNGs go through the Image API: load() only finds what Godot's importer produced, and the
# shipped game has no importer.
static func _load_texture(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var image := Image.load_from_file(path)
	if image == null:
		push_warning("CharModTest Model: cannot read %s" % path)
		return null
	return ImageTexture.create_from_image(image)


static func _key(bone_name: String) -> String:
	return bone_name.replace(".", "_")
