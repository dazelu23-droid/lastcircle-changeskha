# Builds a runtime ragdoll from a Skeleton3D and starts physics simulation.
class_name CharacterRagdoll
extends RefCounted

# KayKit Adventurers skeleton — only the main body bones, no IK or utility bones.
const RAGDOLL_BONES: Array[String] = [
	"hips", "spine", "chest", "head",
	"upperarm.l", "lowerarm.l", "upperarm.r", "lowerarm.r",
	"upperleg.l", "lowerleg.l", "upperleg.r", "lowerleg.r",
	"foot.l", "foot.r",
]

const HINGE_BONES: Array[String] = [
	"lowerarm.l", "lowerarm.r", "lowerleg.l", "lowerleg.r",
]

# Keep collision off only at hinge/foot joints to avoid elbow/knee jitter.
const JOINT_COLLISION_EXCLUDE: Array[String] = [
	"lowerarm.l", "lowerarm.r", "lowerleg.l", "lowerleg.r", "foot.l", "foot.r",
]

const RAGDOLL_LAYER_BIT := 1 << 3   # layer 4 — ragdoll bones collide with each other
const WORLD_LAYER_BIT := 1          # layer 1 — arena floor/walls

static func activate(character: CharacterBody3D, impulse: Vector3 = Vector3.ZERO) -> void:
	var model := character.get_node_or_null("Model")
	if model == null:
		return

	var label := character.get_node_or_null("NameLabel")
	if label:
		label.visible = false

	var capsule := character.get_node_or_null("CollisionShape3D")
	if capsule:
		capsule.set_deferred("disabled", true)

	var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim:
		anim.stop()

	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		_fallback_tumble(character, model, impulse)
		return

	var simulator := PhysicalBoneSimulator3D.new()
	simulator.name = "RagdollSimulator"
	simulator.active = true
	skeleton.add_child(simulator)

	var built := _build_physical_bones(skeleton, simulator)
	if built == 0:
		simulator.queue_free()
		_fallback_tumble(character, model, impulse)
		return

	_wire_self_collisions(simulator, skeleton)
	simulator.physical_bones_start_simulation()

	var hips := simulator.get_node_or_null("PhysicalBone_hips") as PhysicalBone3D
	if hips:
		var kick := impulse
		if kick.length_squared() < 0.01:
			kick = Vector3(randf_range(-1.2, 1.2), randf_range(1.0, 2.5), randf_range(-1.2, 1.2))
		hips.apply_central_impulse(kick)
		hips.angular_velocity = Vector3(
			randf_range(-1.2, 1.2), randf_range(-0.4, 0.4), randf_range(-1.2, 1.2))


static func _build_physical_bones(skeleton: Skeleton3D,
		simulator: PhysicalBoneSimulator3D) -> int:
	var built := 0
	for bone_name in RAGDOLL_BONES:
		var bone_idx := skeleton.find_bone(bone_name)
		if bone_idx < 0:
			continue

		var segment := _bone_segment(skeleton, bone_idx)
		var pb := PhysicalBone3D.new()
		pb.name = "PhysicalBone_" + bone_name
		pb.bone_name = bone_name
		pb.collision_layer = RAGDOLL_LAYER_BIT
		pb.collision_mask = RAGDOLL_LAYER_BIT | WORLD_LAYER_BIT
		pb.mass = _bone_mass(bone_name)
		pb.gravity_scale = 1.0
		pb.linear_damp = 0.8
		pb.angular_damp = 1.2
		pb.joint_type = (_joint_type_hinge()
			if bone_name in HINGE_BONES else _joint_type_cone())
		# Let limbs/torso push against each other; only skip at hinge/foot joints.		pb.joint_exclude_nodes_from_collision = bone_name in JOINT_COLLISION_EXCLUDE

		var shape_node := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = _bone_radius(bone_name)
		capsule.height = segment.length
		shape_node.shape = capsule
		shape_node.position = segment.offset
		pb.add_child(shape_node)
		simulator.add_child(pb)
		built += 1
	return built


static func _wire_self_collisions(simulator: PhysicalBoneSimulator3D,
		skeleton: Skeleton3D) -> void:
	var bones: Array[PhysicalBone3D] = []
	for child in simulator.get_children():
		if child is PhysicalBone3D:
			bones.append(child)

	for i in bones.size():
		for j in range(i + 1, bones.size()):
			var a := bones[i]
			var b := bones[j]
			if not _bones_should_collide(a, b, skeleton):
				continue
			a.remove_collision_exception_with(b)
			b.remove_collision_exception_with(a)


static func _bones_should_collide(a: PhysicalBone3D, b: PhysicalBone3D,
		skeleton: Skeleton3D) -> bool:
	var a_idx := skeleton.find_bone(a.bone_name)
	var b_idx := skeleton.find_bone(b.bone_name)
	if a_idx < 0 or b_idx < 0:
		return true

	var child_pb: PhysicalBone3D = a
	if skeleton.get_bone_parent(a_idx) == b_idx:
		child_pb = a
	elif skeleton.get_bone_parent(b_idx) == a_idx:
		child_pb = b
	else:
		return true

	return child_pb.bone_name not in JOINT_COLLISION_EXCLUDE


static func _bone_mass(bone_name: String) -> float:
	match bone_name:
		"hips":
			return 4.5
		"spine", "chest":
			return 3.0
		"head":
			return 1.5
		"upperleg.l", "upperleg.r", "upperarm.l", "upperarm.r":
			return 2.0
		"lowerleg.l", "lowerleg.r", "lowerarm.l", "lowerarm.r":
			return 1.5
		"foot.l", "foot.r":
			return 0.8
		_:
			return 1.0


static func _bone_radius(bone_name: String) -> float:
	match bone_name:
		"head":
			return 0.11
		"hips", "chest":
			return 0.16
		"spine":
			return 0.13
		"upperleg.l", "upperleg.r", "upperarm.l", "upperarm.r":
			return 0.09
		"lowerleg.l", "lowerleg.r", "lowerarm.l", "lowerarm.r":
			return 0.07
		"foot.l", "foot.r":
			return 0.06
		_:
			return 0.08


static func _joint_type_cone() -> PhysicalBone3D.JointType:
	return PhysicalBone3D.JOINT_TYPE_CONE


static func _joint_type_hinge() -> PhysicalBone3D.JointType:
	return PhysicalBone3D.JOINT_TYPE_HINGE


static func _bone_segment(skeleton: Skeleton3D, bone_idx: int) -> Dictionary:
	var child_offset := Vector3.ZERO
	var length := 0.14
	for child_idx in skeleton.get_bone_count():
		if skeleton.get_bone_parent(child_idx) == bone_idx:
			child_offset = skeleton.get_bone_rest(child_idx).origin
			length = maxf(child_offset.length(), 0.08)
			break
	return {
		"offset": child_offset * 0.5,
		"length": length,
	}


static func _fallback_tumble(character: CharacterBody3D, model: Node3D,
		impulse: Vector3) -> void:
	var rb := RigidBody3D.new()
	rb.collision_layer = 1
	rb.collision_mask = 1
	rb.mass = 70.0
	character.get_parent().add_child(rb)
	rb.global_transform = character.global_transform
	model.reparent(rb)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.4
	col.shape = cap
	col.position = Vector3(0, 0.9, 0)
	rb.add_child(col)

	var kick := impulse
	if kick.length_squared() < 0.01:
		kick = Vector3(randf_range(-1.5, 1.5), 2.5, randf_range(-1.5, 1.5))
	rb.apply_central_impulse(kick)
	rb.apply_torque_impulse(Vector3(randf_range(-4.0, 4.0), randf_range(-1.0, 1.0),
		randf_range(-4.0, 4.0)))
	character.queue_free()
