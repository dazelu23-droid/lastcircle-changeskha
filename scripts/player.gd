# The local player: input → move, aim, shoot. Only the owning peer runs
# input; everyone else sees this body through _sync_state.
extends BaseCharacter

enum CameraMode { FIRST_PERSON, THIRD_PERSON }

const MOUSE_SENS := 0.0025
const LOCAL_BODY_LAYER := 5
const EYE_HEIGHT := 1.58
const THIRD_PIVOT_HEIGHT := 1.75      # shoulder height — level pivot keeps the horizon straight
const THIRD_SIDE_ANGLE := 0.0           # directly behind the player (no shoulder tilt)
const THIRD_SPRING_LENGTH := 4.5
const AIM_SPRING_LENGTH := 2.0
const NORMAL_FOV := 75.0
const AIM_FOV := 50.0
const AIM_BLEND_SPEED := 10.0
const THIRD_PITCH := -0.12                # slight downward look at the character
const THIRD_SIDE_OFFSET := 0.0          # centered — no sideways skew

var weapon := Weapon.new()
var _head: Node3D
var _spring_side: Node3D
var _spring: SpringArm3D
var _camera: Camera3D
var _camera_mode := CameraMode.THIRD_PERSON
var _body_layer_bit := 0
var _aiming := false
var _now := 0.0

func _ready() -> void:
	super()
	display_name = "Player %s" % name.trim_prefix("Player_")
	get_node("NameLabel").text = display_name
	_apply_loadout()
	if is_multiplayer_authority():
		_build_camera_rig()
		get_node("NameLabel").visible = false
		_set_camera_mode(CameraMode.THIRD_PERSON)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		health.changed.connect(func(hp): get_tree().call_group("hud", "set_hp", hp))
		health.died.connect(_on_local_death)

func _apply_loadout() -> void:
	var peer_id := int(name.trim_prefix("Player_"))
	if is_multiplayer_authority():
		PlayerCustomization.apply_to(self)
		call_deferred("_send_loadout")
	elif PlayerCustomization.remote_loadouts.has(peer_id):
		PlayerCustomization.apply_loadout_to(self,
			PlayerCustomization.remote_loadouts[peer_id])

func _send_loadout() -> void:
	if not is_multiplayer_authority():
		return
	var peer_id := multiplayer.get_unique_id()
	PlayerCustomization.broadcast_loadout.rpc(peer_id, PlayerCustomization.get_loadout())
	if multiplayer.multiplayer_peer:
		multiplayer.peer_connected.connect(_on_peer_connected_resend_loadout)

func _on_peer_connected_resend_loadout(peer_id: int) -> void:
	if is_multiplayer_authority():
		PlayerCustomization.broadcast_loadout.rpc_id(peer_id,
			multiplayer.get_unique_id(), PlayerCustomization.get_loadout())

func _build_camera_rig() -> void:
	_body_layer_bit = 1 << (LOCAL_BODY_LAYER - 1)
	_set_model_render_layer(get_node("Model"), _body_layer_bit)

	_head = Node3D.new()
	_head.name = "CameraHead"
	add_child(_head)

	_spring_side = Node3D.new()
	_spring_side.name = "SpringSide"
	_head.add_child(_spring_side)

	_spring = SpringArm3D.new()
	_spring.collision_mask = 1
	_spring_side.add_child(_spring)

	_camera = Camera3D.new()
	_camera.rotation = Vector3.ZERO          # keep the view level — no roll
	_camera.fov = NORMAL_FOV
	_camera.current = true
	_spring.add_child(_camera)
	_refresh_self_body_visibility()

func _set_camera_mode(mode: CameraMode) -> void:
	_camera_mode = mode
	_head.rotation.z = 0.0
	_spring_side.rotation.x = 0.0
	_spring_side.rotation.z = 0.0
	match mode:
		CameraMode.FIRST_PERSON:
			_head.position.y = EYE_HEIGHT
			_head.position.x = 0.0
			_spring_side.rotation.y = 0.0
			_spring.spring_length = 0.0
			_head.rotation.x = 0.0
		CameraMode.THIRD_PERSON:
			_head.position.y = THIRD_PIVOT_HEIGHT
			_head.position.x = THIRD_SIDE_OFFSET
			_spring_side.rotation.y = THIRD_SIDE_ANGLE
			_spring.spring_length = THIRD_SPRING_LENGTH
			_head.rotation.x = THIRD_PITCH
	_refresh_self_body_visibility()
	_camera.rotation = Vector3.ZERO

func _set_model_render_layer(node: Node, layer_bit: int) -> void:
	# Local body lives on layer 5 only — other players' cameras still see it.
	if node is VisualInstance3D:
		node.layers = layer_bit
	for child in node.get_children():
		_set_model_render_layer(child, layer_bit)

func _refresh_self_body_visibility() -> void:
	if _camera == null:
		return
	# First person + aiming: hide body so the head never blocks the screen.
	# Third person (not aiming): show body so you can see your character.
	var show_body := (_camera_mode == CameraMode.THIRD_PERSON and not _aiming)
	if show_body:
		_camera.cull_mask |= _body_layer_bit
	else:
		_camera.cull_mask &= ~_body_layer_bit

func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotation.y -= event.relative.x * MOUSE_SENS
		var pitch_min := -1.1 if _camera_mode == CameraMode.FIRST_PERSON else -0.8
		var pitch_max := 0.5 if _camera_mode == CameraMode.FIRST_PERSON else 0.45
		_head.rotation.x = clampf(
			_head.rotation.x - event.relative.y * MOUSE_SENS, pitch_min, pitch_max)
		_head.rotation.z = 0.0
	elif event.is_action_pressed("toggle_camera"):
		var next := (CameraMode.FIRST_PERSON if _camera_mode == CameraMode.THIRD_PERSON
			else CameraMode.THIRD_PERSON)
		_set_camera_mode(next)
	elif event.is_action_pressed("toggle_mouse"):
		Input.mouse_mode = (Input.MOUSE_MODE_VISIBLE
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
			else Input.MOUSE_MODE_CAPTURED)

func _physics_process(delta: float) -> void:
	_now += delta
	if is_multiplayer_authority() and not is_dead():
		weapon.update(_now)
		_update_aim_camera(delta)
		_handle_move(delta)
		if Input.is_action_pressed("shoot") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_try_shoot()
		if Input.is_action_just_pressed("reload"):
			weapon.start_reload(_now)
		get_tree().call_group("hud", "set_ammo", weapon.ammo,
			weapon.is_reloading(_now))
	super(delta)

func _update_aim_camera(delta: float) -> void:
	var wants_aim := (Input.is_action_pressed("aim")
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	if _aiming != wants_aim:
		_aiming = wants_aim
		get_tree().call_group("hud", "set_aiming", _aiming)
		_refresh_self_body_visibility()

	var blend := clampf(AIM_BLEND_SPEED * delta, 0.0, 1.0)
	if _camera_mode == CameraMode.THIRD_PERSON:
		var target_len := AIM_SPRING_LENGTH if _aiming else THIRD_SPRING_LENGTH
		_spring.spring_length = lerpf(_spring.spring_length, target_len, blend)
		var target_height := THIRD_PIVOT_HEIGHT + (0.45 if _aiming else 0.0)
		_head.position.y = lerpf(_head.position.y, target_height, blend)
	var target_fov := AIM_FOV if _aiming else NORMAL_FOV
	_camera.fov = lerpf(_camera.fov, target_fov, blend)

func _handle_move(_delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right",
		"move_forward", "move_back")
	var direction := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_SPEED

func _try_shoot() -> void:
	if not weapon.fire(_now):
		return
	flash_muzzle()
	var hit := _raycast_from_crosshair()
	var collider: Object = hit.get("collider") if not hit.is_empty() else null
	var target := _find_character(collider as Node)
	if target and not target.is_dead():
		if target == self:
			return
		get_node("/root/Game").request_hit.rpc_id(
			1, target.get_path(), Weapon.DAMAGE)
		get_tree().call_group("hud", "show_hit_marker")

func _raycast_from_crosshair() -> Dictionary:
	var center := get_viewport().get_visible_rect().size * 0.5
	var from := _camera.project_ray_origin(center)
	var to := from + _camera.project_ray_normal(center) * 100.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 0b11)
	query.exclude = [self.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)

func _find_character(node: Node) -> BaseCharacter:
	if node == null:
		return null
	# A ray may hit an inner mesh/collision child; walk up to the owning body.
	var current := node
	while current:
		if current is BaseCharacter:
			return current
		current = current.get_parent()
	return null

func _on_local_death() -> void:
	# Spectate: detach the camera high above the arena, level horizon.
	var pivot := Node3D.new()
	get_node("/root/Game").add_child(pivot)
	pivot.position = Vector3(0, 45, 0)
	_head.reparent(pivot)
	_head.rotation = Vector3(-0.85, 0.0, 0.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().call_group("hud", "show_death")
