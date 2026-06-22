# Autoload — stores the local player's accessory loadout and syncs it in multiplayer.
extends Node

const SAVE_PATH := "user://loadout.cfg"

const DEFAULT_LOADOUT := {
	"hat": "none",
	"armor": "none",
	"gear": "none",
}

var selections: Dictionary = DEFAULT_LOADOUT.duplicate()
var remote_loadouts: Dictionary = {}

signal selections_changed


func _ready() -> void:
	load_selections()


func get_categories() -> Array:
	return [
		{"id": "hat", "label": "Hats"},
		{"id": "armor", "label": "Armor"},
		{"id": "gear", "label": "Gear"},
	]


func get_items(category: String) -> Array:
	return CharacterAccessories.CATALOG.get(category, [])


func get_selection(category: String) -> String:
	return str(selections.get(category, "none"))


func set_selection(category: String, item_id: String) -> void:
	if not selections.has(category):
		return
	selections[category] = item_id
	save_selections()
	selections_changed.emit()


func get_loadout() -> Dictionary:
	return selections.duplicate()


func apply_to(character: Node3D) -> void:
	var model := character.get_node_or_null("Model")
	if model == null:
		return
	CharacterAccessories.apply_to_model(model, selections)


func apply_loadout_to(character: Node3D, loadout: Dictionary) -> void:
	var model := character.get_node_or_null("Model")
	if model == null:
		return
	var merged := DEFAULT_LOADOUT.duplicate()
	for key in merged:
		if loadout.has(key):
			merged[key] = str(loadout[key])
	CharacterAccessories.apply_to_model(model, merged)


func save_selections() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(selections))
		file.close()


func load_selections() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		for key in DEFAULT_LOADOUT:
			if parsed.has(key):
				selections[key] = str(parsed[key])


func item_name(category: String, item_id: String) -> String:
	for item in get_items(category):
		if item["id"] == item_id:
			return item["name"]
	return item_id


@rpc("any_peer", "call_local", "reliable")
func broadcast_loadout(peer_id: int, loadout: Dictionary) -> void:
	remote_loadouts[peer_id] = loadout.duplicate()
	var game := get_tree().root.get_node_or_null("Game")
	if game == null:
		return
	var body := game.get_node_or_null("Players/Player_%d" % peer_id)
	if body:
		apply_loadout_to(body, loadout)
