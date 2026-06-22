# Character customization screen — pick hats, armor, and gear with a 3D preview.
class_name CustomizationMenu
extends Control

const NAVY := Color("0f1d33")
const NAVY_CARD := Color("1b2e4d")
const ORANGE := Color("f97316")
const SKY := Color("38bdf8")

signal closed

var _preview_root: Node3D
var _preview_pivot: Node3D
var _active_category := "hat"
var _item_list: VBoxContainer
var _desc_label: Label
var _category_buttons: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	_build_preview()
	_refresh_items()
	PlayerCustomization.selections_changed.connect(_on_selections_changed)


func _process(delta: float) -> void:
	if _preview_pivot:
		_preview_pivot.rotate_y(delta * 0.45)


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = NAVY
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 20)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(root)

	# Left column — categories + item list
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(320, 0)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	root.add_child(left)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	left.add_child(header)

	var back := _button("← Back", _close)
	back.custom_minimum_size = Vector2(110, 40)
	header.add_child(back)

	var title := Label.new()
	title.text = "CUSTOMIZE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color.WHITE)
	header.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Pick hats, armor, and gear for your fighter"
	subtitle.add_theme_color_override("font_color", SKY)
	left.add_child(subtitle)

	left.add_child(_spacer(8))

	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 8)
	left.add_child(cat_row)
	for category in PlayerCustomization.get_categories():
		var button := _button(category["label"],
			func(): _select_category(category["id"]))
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(0, 38)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cat_row.add_child(button)
		_category_buttons[category["id"]] = button

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)

	_item_list = VBoxContainer.new()
	_item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_item_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_item_list)

	_desc_label = Label.new()
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.add_theme_font_size_override("font_size", 14)
	_desc_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	left.add_child(_desc_label)

	_select_category("hat")

	# Right column — 3D preview
	var preview_panel := PanelContainer.new()
	preview_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_panel(preview_panel)
	root.add_child(preview_panel)

	var preview_vbox := VBoxContainer.new()
	preview_vbox.add_theme_constant_override("separation", 8)
	preview_panel.add_child(preview_vbox)

	var preview_title := Label.new()
	preview_title.text = "Preview"
	preview_title.add_theme_font_size_override("font_size", 20)
	preview_title.add_theme_color_override("font_color", Color.WHITE)
	preview_vbox.add_child(preview_title)

	var viewport_container := SubViewportContainer.new()
	viewport_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	viewport_container.stretch = true
	viewport_container.custom_minimum_size = Vector2(400, 400)
	preview_vbox.add_child(viewport_container)

	var viewport := SubViewport.new()
	viewport.size = Vector2i(640, 640)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	viewport_container.add_child(viewport)

	_preview_root = Node3D.new()
	viewport.add_child(_preview_root)

	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.12, 0.18, 0.28)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.5, 0.58)
	env.ambient_light_energy = 0.6
	world_env.environment = env
	_preview_root.add_child(world_env)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -30, 0)
	key.light_energy = 1.1
	key.shadow_enabled = true
	_preview_root.add_child(key)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 120, 0)
	fill.light_energy = 0.35
	_preview_root.add_child(fill)

	_preview_pivot = Node3D.new()
	_preview_root.add_child(_preview_pivot)

	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.55, 3.4)
	cam.rotation_degrees = Vector3(-8, 0, 0)
	cam.fov = 42.0
	_preview_root.add_child(cam)

	var floor := MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(4, 4)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.22, 0.26, 0.32)
	floor_mat.roughness = 0.95
	floor_mesh.material = floor_mat
	floor.mesh = floor_mesh
	floor.position.y = -0.01
	_preview_pivot.add_child(floor)


func _build_preview() -> void:
	for child in _preview_pivot.get_children():
		if child is MeshInstance3D:
			continue
		child.queue_free()

	var model_scene: PackedScene = load("res://assets/characters/Knight.glb")
	if model_scene:
		var model: Node3D = model_scene.instantiate()
		model.name = "PreviewModel"
		model.rotation.y = PI
		_preview_pivot.add_child(model)
		_refresh_preview_accessories()
	else:
		var placeholder := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.35
		capsule.height = 1.6
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.58, 0.62)
		capsule.material = mat
		placeholder.mesh = capsule
		placeholder.position.y = 0.9
		_preview_pivot.add_child(placeholder)


func _refresh_preview_accessories() -> void:
	var model := _preview_pivot.get_node_or_null("PreviewModel")
	if model == null:
		for child in _preview_pivot.get_children():
			if child is MeshInstance3D:
				continue
			model = child
			break
	if model == null:
		return
	CharacterAccessories.apply_to_model(model, PlayerCustomization.get_loadout())


func _select_category(category_id: String) -> void:
	_active_category = category_id
	for id in _category_buttons:
		_category_buttons[id].button_pressed = (id == category_id)
	_refresh_items()


func _refresh_items() -> void:
	if _item_list == null:
		return
	for child in _item_list.get_children():
		child.queue_free()

	var selected := PlayerCustomization.get_selection(_active_category)
	for item in PlayerCustomization.get_items(_active_category):
		var row := _item_button(item, item["id"] == selected)
		_item_list.add_child(row)

	_update_desc()


func _item_button(item: Dictionary, selected: bool) -> Button:
	var button := Button.new()
	button.text = item["name"]
	if selected:
		button.text += "  ✓"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 42)
	button.add_theme_font_size_override("font_size", 16)
	var base := ORANGE.darkened(0.25) if selected else NAVY_CARD
	_style_box(button, "normal", base)
	_style_box(button, "hover", base.lightened(0.12))
	_style_box(button, "pressed", base.darkened(0.15))
	button.pressed.connect(func():
		PlayerCustomization.set_selection(_active_category, item["id"])
		_refresh_items()
		_refresh_preview_accessories()
	)
	return button


func _update_desc() -> void:
	if _desc_label == null:
		return
	var selected_id := PlayerCustomization.get_selection(_active_category)
	for item in PlayerCustomization.get_items(_active_category):
		if item["id"] == selected_id:
			_desc_label.text = item["desc"]
			return
	_desc_label.text = ""


func _on_selections_changed() -> void:
	_refresh_items()
	_refresh_preview_accessories()


func _close() -> void:
	closed.emit()
	queue_free()


func _spacer(height: float) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, height)
	return spacer


func _style_box(control: Control, state: String, fill: Color,
		border := Color.TRANSPARENT) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	if border.a > 0:
		style.set_border_width_all(1)
		style.border_color = border
	control.add_theme_stylebox_override(state, style)


func _style_panel(panel: PanelContainer) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = NAVY_CARD.darkened(0.15)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)


func _button(text: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	_style_box(button, "normal", NAVY_CARD)
	_style_box(button, "hover", NAVY_CARD.lightened(0.12))
	_style_box(button, "pressed", NAVY_CARD.darkened(0.18))
	button.pressed.connect(on_press)
	return button
