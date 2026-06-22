# Procedural cover buildings — walls, roofs, trim, and windows instead of flat boxes.
class_name ArenaBuilding
extends RefCounted

static var _material_cache: Dictionary = {}

static func spawn(parent: Node3D, center: Vector3, size: Vector3,
		style: int, rng: RandomNumberGenerator) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = center
	parent.add_child(body)

	var width := size.x
	var height := size.y
	var depth := size.z
	var wall_mat := _wall_material(style)
	var roof_mat := _roof_material(style)
	var trim_mat := _trim_material()

	# Foundation slab — slightly wider than the walls.
	_add_mesh(body, Vector3(0, -height * 0.5 + 0.1, 0),
		Vector3(width + 0.35, 0.2, depth + 0.35), trim_mat)

	var wall_height := height * 0.82
	var wall_center_y := -height * 0.5 + 0.2 + wall_height * 0.5
	_add_mesh(body, Vector3(0, wall_center_y, 0),
		Vector3(width, wall_height, depth), wall_mat)

	# Roof cap with a small overhang.
	var roof_style := style % 3
	if roof_style == 1:
		_add_gable_roof(body, width, depth, height, roof_mat)
	else:
		_add_mesh(body, Vector3(0, height * 0.5 - 0.14, 0),
			Vector3(width + 0.55, 0.28, depth + 0.55), roof_mat)
		if roof_style == 0:
			var lip := _trim_material().duplicate()
			_add_mesh(body, Vector3(0, height * 0.5 + 0.02, 0),
				Vector3(width + 0.2, 0.18, depth + 0.2), lip)

	_add_windows(body, Vector3(width, wall_height, depth), wall_center_y, rng)
	_add_door(body, width, depth, wall_height, wall_center_y, rng)

	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)


static func spawn_ground(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = center
	parent.add_child(body)
	_add_mesh(body, Vector3.ZERO, size, _ground_material())
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)


static func spawn_wall(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = center
	parent.add_child(body)
	_add_mesh(body, Vector3.ZERO, size, _wall_material(0))
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)


static func _add_mesh(parent: Node3D, local_pos: Vector3, size: Vector3,
		material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	mesh.mesh = box
	mesh.position = local_pos
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mesh)


static func _add_gable_roof(parent: Node3D, width: float, depth: float,
		height: float, material: Material) -> void:
	var ridge_y := height * 0.5 + 0.15
	var panel := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width + 0.6, 0.18, depth * 0.55)
	box.material = material
	panel.mesh = box
	panel.position = Vector3(0, ridge_y, -depth * 0.14)
	panel.rotation_degrees.x = -28.0
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(panel)

	var panel_b := panel.duplicate()
	panel_b.position = Vector3(0, ridge_y, depth * 0.14)
	panel_b.rotation_degrees.x = 28.0
	parent.add_child(panel_b)


static func _add_windows(parent: Node3D, body_size: Vector3, center_y: float,
		rng: RandomNumberGenerator) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.12, 0.16, 0.22)
	glass.roughness = 0.15
	glass.metallic = 0.35

	var rows := clampi(int(body_size.y / 1.35), 1, 3)
	var cols := clampi(int(body_size.x / 1.25), 1, 3)
	var win_w := clampf(body_size.x / float(cols + 1) * 0.55, 0.35, 0.9)
	var win_h := clampf(body_size.y / float(rows + 1) * 0.65, 0.45, 1.1)

	for row in rows:
		for col in cols:
			if rng.randf() < 0.28:
				continue
			var offset_x := (col - (cols - 1) * 0.5) * (body_size.x / float(cols + 1))
			var offset_up := (row - (rows - 1) * 0.5) * (body_size.y / float(rows + 1))
			var y := center_y + offset_up
			_add_mesh(parent, Vector3(offset_x, y, body_size.z * 0.5 + 0.04),
				Vector3(win_w, win_h, 0.06), glass)
			if body_size.x > 2.8:
				_add_mesh(parent, Vector3(body_size.x * 0.5 + 0.04, y, offset_x),
					Vector3(0.06, win_h, win_w * 0.85), glass)


static func _add_door(parent: Node3D, width: float, depth: float,
		wall_height: float, center_y: float, rng: RandomNumberGenerator) -> void:
	var door_mat := StandardMaterial3D.new()
	door_mat.albedo_color = Color(0.18, 0.14, 0.11)
	door_mat.roughness = 0.75

	var door_w := clampf(width * 0.28, 0.7, 1.1)
	var door_h := clampf(wall_height * 0.55, 1.2, 2.0)
	var side := 1.0 if rng.randf() > 0.5 else -1.0
	var face := 0 if width >= depth else 1
	var pos := Vector3.ZERO
	if face == 0:
		pos = Vector3(side * width * 0.22, center_y - wall_height * 0.18,
			depth * 0.5 + 0.05)
	else:
		pos = Vector3(width * 0.5 + 0.05, center_y - wall_height * 0.18,
			side * depth * 0.22)
	_add_mesh(parent, pos, Vector3(door_w, door_h, 0.08), door_mat)


static func _wall_material(style: int) -> StandardMaterial3D:
	var key := "wall_%d" % style
	if _material_cache.has(key):
		return _material_cache[key]

	var mat := StandardMaterial3D.new()
	var base: Color
	var roughness := 0.9
	var metallic := 0.0
	match style % 3:
		0:
			base = Color(0.62, 0.59, 0.54)       # weathered concrete
		1:
			base = Color(0.56, 0.40, 0.32)       # red brick
			roughness = 0.95
		2:
			base = Color(0.50, 0.52, 0.56)       # corrugated metal
			metallic = 0.18
			roughness = 0.72

	mat.albedo_color = base
	mat.roughness = roughness
	mat.metallic = metallic
	mat.albedo_texture = _noise_texture(style * 31 + 7, 0.06, false)
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	mat.normal_enabled = true
	mat.normal_texture = _noise_texture(style * 31 + 11, 0.12, true)
	mat.normal_scale = 0.35 if style % 3 == 1 else 0.22
	_material_cache[key] = mat
	return mat


static func _roof_material(style: int) -> StandardMaterial3D:
	var key := "roof_%d" % (style % 3)
	if _material_cache.has(key):
		return _material_cache[key]

	var mat := StandardMaterial3D.new()
	match style % 3:
		0:
			mat.albedo_color = Color(0.28, 0.30, 0.32)   # flat tar/gravel
		1:
			mat.albedo_color = Color(0.38, 0.30, 0.24)   # clay shingles
		2:
			mat.albedo_color = Color(0.42, 0.44, 0.46)   # metal roof
			mat.metallic = 0.25
	mat.roughness = 0.82
	mat.albedo_texture = _noise_texture(style * 19 + 3, 0.1, false)
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
	_material_cache[key] = mat
	return mat


static func _trim_material() -> StandardMaterial3D:
	if _material_cache.has("trim"):
		return _material_cache["trim"]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.34, 0.33, 0.31)
	mat.roughness = 0.98
	_material_cache["trim"] = mat
	return mat


static func _ground_material() -> StandardMaterial3D:
	if _material_cache.has("ground"):
		return _material_cache["ground"]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.46, 0.30)
	mat.roughness = 1.0
	mat.albedo_texture = _noise_texture(101, 0.04, false)
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.08, 0.08, 0.08)
	_material_cache["ground"] = mat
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
		tex.bump_strength = 2.5
	return tex
