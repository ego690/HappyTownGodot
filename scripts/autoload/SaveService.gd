extends Node

const MetaProgressLib := preload("res://scripts/rules/MetaProgress.gd")
const SAVE_PATH := "user://save.json"
const SCHEMA_VERSION := 1

var save_data: Dictionary = {}

func default_save() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"meta_currency": 0,
		"unlocked_building_ids": MetaProgressLib.default_unlocked_building_ids(),
		"unlocked_relic_ids": MetaProgressLib.default_unlocked_relic_ids(),
		"menu_settings": {
			"music_volume": 1.0,
			"sfx_volume": 1.0,
			"motion_enabled": true,
		},
		"tutorial": {
			"first_run_completed": false,
			"skip_in_debug": false,
		},
	}

func load_save() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		save_data = default_save()
		GameState.apply_save(save_data)
		save_now()
		return true
	var text: String = FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Save file is corrupt. Loading defaults.")
		_backup_corrupt_save(text)
		save_data = default_save()
		GameState.apply_save(save_data)
		return false
	save_data = _merge_defaults(parsed, default_save())
	save_data = MetaProgressLib.merge_default_unlocks(save_data)
	GameState.apply_save(save_data)
	return true

func save_now() -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Could not open save path for writing: %s" % SAVE_PATH)
		return false
	file.store_string(JSON.stringify(save_data, "\t"))
	return true

func reset_save() -> bool:
	save_data = default_save()
	GameState.apply_save(save_data)
	return save_now()

func _merge_defaults(source: Dictionary, defaults: Dictionary) -> Dictionary:
	var merged: Dictionary = defaults.duplicate(true)
	for key in source.keys():
		if typeof(source[key]) == TYPE_DICTIONARY and typeof(merged.get(key)) == TYPE_DICTIONARY:
			merged[key] = _merge_defaults_nested(source[key], merged[key])
		else:
			merged[key] = source[key]
	merged["schema_version"] = SCHEMA_VERSION
	return merged

func _merge_defaults_nested(source: Dictionary, defaults: Dictionary) -> Dictionary:
	var merged: Dictionary = defaults.duplicate(true)
	for key in source.keys():
		if key == "schema_version":
			continue
		if typeof(source[key]) == TYPE_DICTIONARY and typeof(merged.get(key)) == TYPE_DICTIONARY:
			merged[key] = _merge_defaults_nested(source[key], merged[key])
		else:
			merged[key] = source[key]
	return merged

func _backup_corrupt_save(text: String) -> void:
	var backup_path: String = "user://save.corrupt.%d.json" % Time.get_unix_time_from_system()
	var file := FileAccess.open(backup_path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not back up corrupt save to %s" % backup_path)
		return
	file.store_string(text)
