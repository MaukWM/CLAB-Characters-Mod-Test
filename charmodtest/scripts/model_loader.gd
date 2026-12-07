# Swaps Cirno's body for a character's own model, keeping Cirno's skeleton and animations.
#
# characters/<id>/model.glb is loaded at runtime (the shipped game has no importer) and its meshes
# are skinned onto Cirno's skeleton, so they play Cirno's animations. This only looks right when the
# model was rigged on Cirno's rig: same bones, same rest pose.
extends RefCounted

const MODEL_FILE := "model.glb"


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

	for child in skeleton.get_children():
		if child is MeshInstance3D:
			child.visible = false

	var bound := {}   # the model's Skin -> a copy bound to Cirno's bones by name
	for mesh in meshes:
		if not bound.has(mesh.skin):
			var model_skeleton := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
			bound[mesh.skin] = _bind_to_cirno(mesh.skin, model_skeleton, bone_names)
		mesh.skin = bound[mesh.skin]
		mesh.reparent(skeleton, false)
		mesh.skeleton = NodePath("..")

	model.free()
	print("CharModTest Model: loaded %s (%d meshes)" % [path, meshes.size()])


# The loader binds each vertex group by bone index into the model's own skeleton. Cirno's skeleton
# orders its bones differently, so every bind is pointed at Cirno's bone by name instead.
static func _bind_to_cirno(skin: Skin, model_skeleton: Skeleton3D, bone_names: Dictionary) -> Skin:
	var copy := skin.duplicate() as Skin
	for i in copy.get_bind_count():
		var bone := str(copy.get_bind_name(i))
		if bone.is_empty() and model_skeleton != null:
			bone = model_skeleton.get_bone_name(copy.get_bind_bone(i))
		var key := _key(bone)
		if not bone_names.has(key):
			push_warning("CharModTest Model: Cirno has no bone %s" % bone)
		copy.set_bind_name(i, bone_names.get(key, bone))
	return copy


static func _key(bone_name: String) -> String:
	return bone_name.replace(".", "_")
