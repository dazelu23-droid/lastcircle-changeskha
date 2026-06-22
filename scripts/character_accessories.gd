# Procedural hats, armor, and gear — bone-attached, hides base model pieces that clash.
class_name CharacterAccessories
extends RefCounted

const CATALOG := {
	"hat": [
		{"id": "none", "name": "None", "desc": "Show the character's default look"},
		{"id": "combat_helm", "name": "Combat Helm", "desc": "Ridged steel helmet with visor slit"},
		{"id": "beanie", "name": "Beanie", "desc": "Knit wool cap with folded brim"},
		{"id": "cowboy_hat", "name": "Cowboy Hat", "desc": "Weathered leather ranger hat"},
		{"id": "cap", "name": "Tactical Cap", "desc": "Camo field cap with curved bill"},
		{"id": "crown", "name": "Victory Crown", "desc": "Jeweled gold crown"},
	],
	"armor": [
		{"id": "none", "name": "None", "desc": "Keep the character's built-in armor"},
		{"id": "light_vest", "name": "Light Vest", "desc": "Olive tactical vest with magazine pouches"},
		{"id": "heavy_plate", "name": "Heavy Plate", "desc": "Layered steel chest and shoulder plates"},
		{"id": "riot_gear", "name": "Riot Gear", "desc": "Black composite vest with ID panel"},
		{"id": "medic_vest", "name": "Medic Vest", "desc": "White EMS vest with red cross"},
	],
	"gear": [
		{"id": "none", "name": "None", "desc": "No extra equipment"},
		{"id": "backpack", "name": "Backpack", "desc": "Canvas rucksack with bedroll"},
		{"id": "quiver", "name": "Quiver", "desc": "Leather arrow quiver on the hip"},
		{"id": "scarf", "name": "Scarf", "desc": "Wrapped wool scarf"},
		{"id": "cape", "name": "Shoulder Cape", "desc": "Flowing cloth battle cape"},
		{"id": "goggles", "name": "Goggles", "desc": "Tinted tactical goggles"},
	],
}

const _HAT_HIDE := ["Knight_Helmet"]
const _ARMOR_HIDE := [
	"Knight_Body", "Knight_ArmLeft", "Knight_ArmRight",
	"Rogue_Body", "Rogue_ArmLeft", "Rogue_ArmRight",
]
const _BACK_HIDE := ["Knight_Cape", "Rogue_Cape"]

static var _material_cache: Dictionary = {}


static func apply_to_model(model: Node3D, loadout: Dictionary) -> void:
	clear_from_model(model)
	_restore_base_parts(model)
	_hide_conflicting_parts(model, loadout)
	_build_attached(model, loadout)


static func build(loadout: Dictionary) -> Node3D:
	# Legacy entry — builds a detached accessory root (preview fallback).
	var root := Node3D.new()
	root.name = "Accessories"
	_build_hat(root, loadout.get("hat", "none"), null)
	_build_armor(root, loadout.get("armor", "none"), null)
	_build_gear(root, loadout.get("gear", "none"), null)
	return root


static func clear_from_model(model: Node3D) -> void:
	var existing := model.get_node_or_null("Accessories")
	if existing:
		existing.queue_free()
	var skeleton := _find_skeleton(model)
	if skeleton:
		for child in skeleton.get_children():
			if child.name.begins_with("AccAttach_"):
				child.queue_free()


static func _build_attached(model: Node3D, loadout: Dictionary) -> void:
	var skeleton := _find_skeleton(model)
	_build_hat(model, loadout.get("hat", "none"), skeleton)
	_build_armor(model, loadout.get("armor", "none"), skeleton)
	_build_gear(model, loadout.get("gear", "none"), skeleton)


static func _restore_base_parts(model: Node3D) -> void:
	for part_name in _HAT_HIDE + _ARMOR_HIDE + _BACK_HIDE:
		var part := model.find_child(part_name, true, false)
		if part is Node3D:
			part.visible = true


static func _hide_conflicting_parts(model: Node3D, loadout: Dictionary) -> void:
	if str(loadout.get("hat", "none")) != "none":
		_set_parts_visible(model, _HAT_HIDE, false)
	if str(loadout.get("armor", "none")) != "none":
		_set_parts_visible(model, _ARMOR_HIDE, false)
	var gear_id := str(loadout.get("gear", "none"))
	if gear_id in ["backpack", "quiver", "cape"]:
		_set_parts_visible(model, _BACK_HIDE, false)


static func _set_parts_visible(model: Node3D, names: Array, visible: bool) -> void:
	for part_name in names:
		var part := model.find_child(part_name, true, false)
		if part is Node3D:
			part.visible = visible


static func _find_skeleton(model: Node3D) -> Skeleton3D:
	return model.find_child("Skeleton3D", true, false) as Skeleton3D


static func _attach(skeleton: Skeleton3D, bone: String,
		local_pos: Vector3, local_rot: Vector3 = Vector3.ZERO) -> BoneAttachment3D:
	var slot := BoneAttachment3D.new()
	slot.name = "AccAttach_%s_%d" % [bone, skeleton.get_child_count()]
	slot.bone_name = bone
	slot.position = local_pos
	slot.rotation = local_rot
	skeleton.add_child(slot)
	return slot


static func _add_mesh(parent: Node3D, pos: Vector3, size: Vector3,
		material: StandardMaterial3D, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	mesh.mesh = box
	mesh.position = pos
	mesh.rotation_degrees = rot_deg
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mesh.material_override = material
	parent.add_child(mesh)
	return mesh


static func _add_sphere(parent: Node3D, pos: Vector3, radius: float,
		material: StandardMaterial3D, scale := Vector3.ONE) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.material = material
	mesh.mesh = sphere
	mesh.position = pos
	mesh.scale = scale
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mesh)
	return mesh


static func _add_cylinder(parent: Node3D, pos: Vector3, radius: float,
		height: float, material: StandardMaterial3D,
		rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.material = material
	mesh.mesh = cyl
	mesh.position = pos
	mesh.rotation_degrees = rot_deg
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mesh)
	return mesh


static func _mat(key: String, color: Color, metallic := 0.0,
		roughness := 0.85, noise_seed := 0, normal_strength := 0.2) -> StandardMaterial3D:
	if _material_cache.has(key):
		return _material_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	mat.render_priority = 1
	if noise_seed > 0:
		mat.albedo_texture = _noise_texture(noise_seed, 0.08, false)
		mat.normal_enabled = true
		mat.normal_texture = _noise_texture(noise_seed + 3, 0.14, true)
		mat.normal_scale = normal_strength
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
	_material_cache[key] = mat
	return mat


static func _noise_texture(seed: int, frequency: float,
		as_normal: bool) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = frequency
	noise.fractal_octaves = 4 if as_normal else 3
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.as_normal_map = as_normal
	if as_normal:
		tex.bump_strength = 2.0
	return tex


static func _slot(_parent: Node3D, skeleton: Skeleton3D, bone: String,
		pos: Vector3, rot := Vector3.ZERO) -> Node3D:
	if skeleton:
		return _attach(skeleton, bone, pos, rot)
	var anchor := Node3D.new()
	anchor.position = pos
	anchor.rotation = rot
	_parent.add_child(anchor)
	return anchor


static func _build_hat(parent: Node3D, hat_id: String, skeleton: Skeleton3D) -> void:
	if hat_id == "none":
		return
	var slot := _slot(parent, skeleton, "head", Vector3(0, 0.14, 0))
	match hat_id:
		"combat_helm":
			var steel := _mat("helm_steel", Color(0.48, 0.50, 0.54), 0.72, 0.38, 41)
			var dark := _mat("helm_dark", Color(0.14, 0.15, 0.17), 0.5, 0.45, 42)
			_add_mesh(slot, Vector3(0, 0.06, 0), Vector3(0.34, 0.26, 0.34), steel)
			_add_mesh(slot, Vector3(0, 0.18, 0), Vector3(0.28, 0.08, 0.28), steel)
			_add_mesh(slot, Vector3(0, 0.02, -0.1), Vector3(0.26, 0.1, 0.14), dark)
			_add_mesh(slot, Vector3(0, -0.02, 0), Vector3(0.36, 0.05, 0.36),
				_mat("helm_rim", Color(0.38, 0.40, 0.44), 0.65, 0.42, 43))
		"beanie":
			var wool := _mat("beanie_wool", Color(0.52, 0.20, 0.16), 0.0, 0.98, 51)
			var fold := _mat("beanie_fold", Color(0.42, 0.16, 0.12), 0.0, 0.95, 52)
			_add_sphere(slot, Vector3(0, 0.1, 0), 0.17, wool, Vector3(1.0, 0.62, 1.0))
			_add_cylinder(slot, Vector3(0, 0.02, 0), 0.19, 0.06, fold)
			_add_mesh(slot, Vector3(0, 0.16, 0), Vector3(0.05, 0.1, 0.05), wool)
		"cowboy_hat":
			var leather := _mat("cowboy_leather", Color(0.45, 0.30, 0.16), 0.05, 0.88, 61)
			_add_cylinder(slot, Vector3(0, 0.04, 0), 0.16, 0.14, leather)
			_add_cylinder(slot, Vector3(0, -0.01, 0), 0.30, 0.025, leather)
			_add_mesh(slot, Vector3(0, 0.1, 0), Vector3(0.24, 0.06, 0.24), leather)
		"cap":
			var fabric := _mat("cap_fabric", Color(0.20, 0.28, 0.22), 0.0, 0.92, 71)
			_add_sphere(slot, Vector3(0, 0.08, -0.01), 0.16, fabric, Vector3(1.0, 0.55, 1.0))
			_add_mesh(slot, Vector3(0, 0.02, -0.14), Vector3(0.2, 0.025, 0.12), fabric,
				Vector3(-18, 0, 0))
			_add_mesh(slot, Vector3(0, 0.1, 0), Vector3(0.05, 0.04, 0.05),
				_mat("cap_button", Color(0.15, 0.18, 0.14), 0.0, 0.9))
		"crown":
			var gold := _mat("crown_gold", Color(0.92, 0.76, 0.22), 0.82, 0.32, 81)
			_add_cylinder(slot, Vector3(0, 0.02, 0), 0.17, 0.05, gold)
			for index in 6:
				var angle := TAU * float(index) / 6.0
				_add_mesh(slot,
					Vector3(cos(angle) * 0.14, 0.12, sin(angle) * 0.14),
					Vector3(0.04, 0.12, 0.04), gold, Vector3(0, rad_to_deg(angle), 0))
			for index in 6:
				var angle := TAU * float(index) / 6.0 + PI / 6.0
				_add_sphere(slot,
					Vector3(cos(angle) * 0.15, 0.16, sin(angle) * 0.15),
					0.025, _mat("gem", Color(0.75, 0.1, 0.15), 0.2, 0.2))


static func _build_armor(parent: Node3D, armor_id: String, skeleton: Skeleton3D) -> void:
	if armor_id == "none":
		return
	var chest := _slot(parent, skeleton, "chest", Vector3(0, 0.02, 0.06))
	match armor_id:
		"light_vest":
			var vest := _mat("vest_olive", Color(0.30, 0.36, 0.24), 0.0, 0.94, 91)
			var pouch := _mat("vest_pouch", Color(0.22, 0.26, 0.18), 0.0, 0.9, 92)
			_add_mesh(chest, Vector3(0, 0.0, 0), Vector3(0.42, 0.38, 0.22), vest)
			_add_mesh(chest, Vector3(0, 0.12, 0.08), Vector3(0.28, 0.1, 0.06), vest)
			for side in [-1, 1]:
				_add_mesh(chest, Vector3(side * 0.14, -0.06, 0.08),
					Vector3(0.08, 0.12, 0.05), pouch)
				_add_mesh(chest, Vector3(side * 0.14, -0.16, 0.08),
					Vector3(0.08, 0.1, 0.05), pouch)
		"heavy_plate":
			var plate := _mat("plate_steel", Color(0.50, 0.52, 0.56), 0.78, 0.35, 101)
			_add_mesh(chest, Vector3(0, 0.0, 0), Vector3(0.46, 0.42, 0.26), plate)
			_add_mesh(chest, Vector3(0, 0.16, 0.04), Vector3(0.34, 0.1, 0.18), plate)
			for side in [-1, 1]:
				var shoulder := _slot(parent, skeleton, "upperarm.%s" % ("l" if side < 0 else "r"),
					Vector3(0, -0.04, 0.04))
				_add_mesh(shoulder, Vector3(0, 0, 0), Vector3(0.14, 0.12, 0.14), plate)
				_add_mesh(shoulder, Vector3(0, 0.06, 0), Vector3(0.1, 0.06, 0.1), plate)
		"riot_gear":
			var black := _mat("riot_black", Color(0.12, 0.13, 0.15), 0.15, 0.92, 111)
			var panel := _mat("riot_panel", Color(0.88, 0.78, 0.2), 0.0, 0.8)
			_add_mesh(chest, Vector3(0, 0.0, 0), Vector3(0.44, 0.4, 0.24), black)
			_add_mesh(chest, Vector3(0, 0.08, 0.1), Vector3(0.18, 0.08, 0.03), panel)
			_add_mesh(chest, Vector3(0, -0.1, 0.1), Vector3(0.3, 0.06, 0.03), black)
			for side in [-1, 1]:
				_add_mesh(chest, Vector3(side * 0.2, 0.1, 0.06),
					Vector3(0.06, 0.14, 0.08), black)
		"medic_vest":
			var white := _mat("medic_white", Color(0.93, 0.93, 0.95), 0.0, 0.86, 121)
			var red := _mat("medic_red", Color(0.82, 0.12, 0.1), 0.0, 0.75)
			_add_mesh(chest, Vector3(0, 0.0, 0), Vector3(0.42, 0.38, 0.22), white)
			_add_mesh(chest, Vector3(0, 0.04, 0.1), Vector3(0.14, 0.14, 0.03), red)
			_add_mesh(chest, Vector3(0, 0.04, 0.1), Vector3(0.04, 0.18, 0.04), white)


static func _build_gear(parent: Node3D, gear_id: String, skeleton: Skeleton3D) -> void:
	if gear_id == "none":
		return
	match gear_id:
		"backpack":
			var spine := _slot(parent, skeleton, "spine", Vector3(0, 0.04, 0.16))
			var canvas := _mat("pack_canvas", Color(0.28, 0.30, 0.20), 0.0, 0.95, 131)
			var strap := _mat("pack_strap", Color(0.18, 0.14, 0.10), 0.0, 0.9)
			_add_mesh(spine, Vector3(0, 0.0, 0), Vector3(0.28, 0.34, 0.16), canvas)
			_add_mesh(spine, Vector3(0, 0.2, -0.02), Vector3(0.24, 0.08, 0.14), canvas)
			_add_cylinder(spine, Vector3(0, 0.24, 0.02), 0.06, 0.2, strap)
			for side in [-1, 1]:
				_add_mesh(spine, Vector3(side * 0.1, 0.08, -0.06),
					Vector3(0.04, 0.28, 0.03), strap)
		"quiver":
			var hip := _slot(parent, skeleton, "hips", Vector3(0.14, 0.02, 0.1))
			var leather := _mat("quiver_leather", Color(0.38, 0.26, 0.14), 0.0, 0.9, 141)
			_add_cylinder(hip, Vector3(0, 0.0, 0.04), 0.07, 0.36, leather,
				Vector3(12, 0, -18))
			for index in 4:
				_add_mesh(hip, Vector3(0.02, -0.04 + index * 0.08, 0.1),
					Vector3(0.02, 0.2, 0.02),
					_mat("arrow", Color(0.55, 0.42, 0.24), 0.0, 0.85))
		"scarf":
			var neck := _slot(parent, skeleton, "head", Vector3(0, -0.06, 0.04))
			var wool := _mat("scarf_wool", Color(0.72, 0.14, 0.12), 0.0, 0.96, 151)
			_add_mesh(neck, Vector3(0, 0, 0), Vector3(0.28, 0.06, 0.24), wool)
			_add_mesh(neck, Vector3(0.12, -0.1, 0.06), Vector3(0.06, 0.2, 0.06), wool)
			_add_mesh(neck, Vector3(-0.1, -0.06, 0.04), Vector3(0.05, 0.14, 0.05), wool)
		"cape":
			var spine := _slot(parent, skeleton, "spine", Vector3(0, 0.06, 0.1))
			var cloth := _mat("cape_cloth", Color(0.20, 0.16, 0.38), 0.0, 0.93, 161)
			_add_mesh(spine, Vector3(0, -0.04, 0.06), Vector3(0.5, 0.48, 0.04), cloth)
			_add_mesh(spine, Vector3(-0.18, 0.02, 0.04), Vector3(0.1, 0.36, 0.03), cloth)
			_add_mesh(spine, Vector3(0.18, 0.02, 0.04), Vector3(0.1, 0.36, 0.03), cloth)
			_add_mesh(spine, Vector3(0, 0.14, 0.02), Vector3(0.34, 0.08, 0.06), cloth)
		"goggles":
			var face := _slot(parent, skeleton, "head", Vector3(0, 0.05, 0.1))
			var frame := _mat("goggle_frame", Color(0.14, 0.15, 0.17), 0.55, 0.4, 171)
			var lens := _mat("goggle_lens", Color(0.22, 0.32, 0.38), 0.35, 0.15)
			lens.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			lens.albedo_color.a = 0.75
			for side in [-1, 1]:
				_add_mesh(face, Vector3(side * 0.07, 0, 0), Vector3(0.1, 0.07, 0.05), frame)
				_add_mesh(face, Vector3(side * 0.07, 0, 0.02), Vector3(0.08, 0.05, 0.02), lens)
			_add_mesh(face, Vector3(0, 0, 0), Vector3(0.06, 0.03, 0.03), frame)
			_add_mesh(face, Vector3(0, 0.05, -0.02), Vector3(0.22, 0.02, 0.02), frame)
