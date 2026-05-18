extends Node

const CONTENT_DIR := "res://data/content"
const MANIFEST_DIR := "res://data/manifests"

var constants: Dictionary = {}
var buildings_by_id: Dictionary = {}
var relics_by_id: Dictionary = {}
var consumables_by_id: Dictionary = {}
var heroes_by_id: Dictionary = {}
var levels: Array = []
var role_passive_relic_ids: Dictionary = {}
var new_relic_ids: Dictionary = {}
var hero_starting_blueprints_by_id: Dictionary = {}
var audio_by_id: Dictionary = {}
var building_assets_by_id: Dictionary = {}
var asset_manifest: Dictionary = {}
var tutorial: Dictionary = {}
var world_map: Dictionary = {}

func load_all() -> bool:
	constants = _load_json("%s/constants.json" % CONTENT_DIR, {})
	buildings_by_id = _index_by_id(_load_json("%s/buildings.json" % CONTENT_DIR, []))
	relics_by_id = _index_by_id(_load_json("%s/relics.json" % CONTENT_DIR, []))
	consumables_by_id = _index_by_id(_load_json("%s/consumables.json" % CONTENT_DIR, []))
	heroes_by_id = _index_by_id(_load_json("%s/heroes.json" % CONTENT_DIR, []))
	levels = _load_json("%s/levels.json" % CONTENT_DIR, [])
	role_passive_relic_ids = _load_json("%s/role_passive_relic_ids.json" % CONTENT_DIR, {})
	new_relic_ids = _load_json("%s/new_relic_ids.json" % CONTENT_DIR, {})
	hero_starting_blueprints_by_id = _load_json("%s/hero_starting_blueprints.json" % CONTENT_DIR, {})
	tutorial = _load_json("%s/tutorial.json" % CONTENT_DIR, {})
	world_map = _load_json("%s/world_map.json" % CONTENT_DIR, {})
	audio_by_id = _load_json("%s/audio_manifest.json" % MANIFEST_DIR, {})
	building_assets_by_id = _load_json("%s/buildings_manifest.json" % MANIFEST_DIR, {})
	asset_manifest = _load_json("%s/asset_manifest.json" % MANIFEST_DIR, {})
	return validate_required_content()

func validate_required_content() -> bool:
	var ok := true
	for hero_id in ["MAYOR"]:
		if not heroes_by_id.has(hero_id):
			push_error("Missing hero id: %s" % hero_id)
			ok = false
	for building_id in ["DRAFT_STALL", "BBQ"]:
		if not buildings_by_id.has(building_id):
			push_error("Missing building id: %s" % building_id)
			ok = false
	if levels.is_empty():
		push_error("No levels loaded.")
		ok = false
	if world_map.is_empty():
		push_error("World map content is missing.")
		ok = false
	return ok

func _load_json(path: String, fallback: Variant) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("Missing JSON file: %s" % path)
		return fallback
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_error("Invalid JSON file: %s" % path)
		return fallback
	return parsed

func _index_by_id(items: Array) -> Dictionary:
	var result: Dictionary = {}
	for item: Dictionary in items:
		var id: String = str(item.get("id", ""))
		if id == "":
			push_warning("Content item without id: %s" % [item])
			continue
		if result.has(id):
			push_error("Duplicate content id: %s" % id)
		result[id] = item
	return result

func building(id: String) -> Dictionary:
	if not buildings_by_id.has(id):
		push_error("Missing building id: %s" % id)
		return {}
	return buildings_by_id[id]

func relic(id: String) -> Dictionary:
	if not relics_by_id.has(id):
		push_error("Missing relic id: %s" % id)
		return {}
	return relics_by_id[id]

func consumable(id: String) -> Dictionary:
	if not consumables_by_id.has(id):
		push_error("Missing consumable id: %s" % id)
		return {}
	return consumables_by_id[id]

func hero(id: String) -> Dictionary:
	if not heroes_by_id.has(id):
		push_error("Missing hero id: %s" % id)
		return {}
	return heroes_by_id[id]

func all_heroes() -> Array:
	return heroes_by_id.values()

func level_for_day(day: int, endless: bool) -> Dictionary:
	if levels.is_empty():
		return {}
	var index: int = (day - 1) % levels.size() if endless else min(day - 1, levels.size() - 1)
	var level: Dictionary = levels[max(index, 0)].duplicate(true)
	if endless:
		level["id"] = "ENDLESS_%s" % level.get("id", "LEVEL")
	return level

func all_building_ids() -> Array:
	return buildings_by_id.keys()

func all_relic_ids() -> Array:
	return relics_by_id.keys()

func all_consumable_ids() -> Array:
	return consumables_by_id.keys()

func role_passive_relic_id(hero_id: String) -> String:
	return str(role_passive_relic_ids.get(hero_id, ""))

func hero_starting_blueprints(hero_id: String) -> Dictionary:
	return hero_starting_blueprints_by_id.get(hero_id, {}).duplicate(true)

func starting_gold_for_hero(hero_id: String) -> int:
	return 50 if role_passive_relic_id(hero_id) == "ROLE_MAYOR_GRANT" else 30

func quota_for_day(day: int) -> int:
	var quotas: Array = constants.get("quota_by_day", [])
	if day > 0 and day <= quotas.size():
		return int(quotas[day - 1])
	return 1000

func level_ticks(level: Dictionary) -> int:
	var total_ticks: int = int(constants.get("total_ticks", 60))
	var modifier: float = float(level.get("timeModifier", level.get("time_modifier", 1.0)))
	return max(20, int(round(float(total_ticks) * modifier)))

func building_count() -> int:
	return buildings_by_id.size()

func hero_count() -> int:
	return heroes_by_id.size()

func level_count() -> int:
	return levels.size()

func world_map_content() -> Dictionary:
	return world_map.duplicate(true)

func world_map_constants() -> Dictionary:
	return world_map.get("constants", {}).duplicate(true)

func world_tile_info(type_id: String) -> Dictionary:
	return world_map.get("tile_type_info", {}).get(type_id, {}).duplicate(true)

func world_region(region_id: String) -> Dictionary:
	return world_map.get("regions", {}).get(region_id, {}).duplicate(true)

func world_map_asset_path(id_contains: String = "") -> String:
	var entries: Array = asset_manifest.get("world_map", [])
	for entry: Dictionary in entries:
		var path: String = str(entry.get("path", ""))
		var id: String = str(entry.get("id", ""))
		if id_contains == "" or id == id_contains:
			if path != "" and ResourceLoader.exists(path):
				return path
	for entry: Dictionary in entries:
		var path: String = str(entry.get("path", ""))
		var id: String = str(entry.get("id", ""))
		if id_contains == "" or id.contains(id_contains) or path.contains(id_contains):
			if path != "" and ResourceLoader.exists(path):
				return path
	return ""

func ui_asset_path(id_contains: String = "") -> String:
	return _asset_path("ui", id_contains)

func effect_asset_path(id_contains: String = "") -> String:
	return _asset_path("effects", id_contains)

func hero_asset_path(hero_id: String, fullbody: bool = false) -> String:
	var stem := hero_id.to_lower()
	var preferred := "%s-fullbody" % stem if fullbody else stem
	var path := _asset_path("heroes", preferred)
	if path != "":
		return path
	return _asset_path("heroes", stem)

func relic_asset_path(relic_id: String) -> String:
	return _asset_path("relics", relic_id.to_lower().replace("_", "-"))

func consumable_asset_path(item_id: String) -> String:
	var ids := {
		"WALLET": "wallet",
		"STAMP": "golden-stamp",
		"CLOCK": "hourglass",
		"FLYER": "flyer",
	}
	return _asset_path("relics", str(ids.get(item_id, item_id.to_lower().replace("_", "-"))))

func building_asset_path(id: String, variant: String = "tile") -> String:
	var entry: Dictionary = building_assets_by_id.get(id, {})
	var path: String = str(entry.get(variant, ""))
	if path != "" and ResourceLoader.exists(path):
		return path
	if variant != "tile":
		var tile_path: String = str(entry.get("tile", ""))
		if tile_path != "" and ResourceLoader.exists(tile_path):
			return tile_path
	var fallback: String = _first_asset_path("tiles")
	return fallback if fallback != "" and ResourceLoader.exists(fallback) else ""

func _asset_path(category: String, id_contains: String = "") -> String:
	var entries: Array = asset_manifest.get(category, [])
	for entry: Dictionary in entries:
		var path: String = str(entry.get("path", ""))
		var id: String = str(entry.get("id", ""))
		if id_contains == "" or id == id_contains:
			if path != "" and ResourceLoader.exists(path):
				return path
	for entry: Dictionary in entries:
		var path: String = str(entry.get("path", ""))
		var id: String = str(entry.get("id", ""))
		if id_contains == "" or id == id_contains or id.contains(id_contains) or path.contains(id_contains):
			if path != "" and ResourceLoader.exists(path):
				return path
	return ""

func _first_asset_path(category: String) -> String:
	var entries: Array = asset_manifest.get(category, [])
	for entry: Dictionary in entries:
		var path: String = str(entry.get("path", ""))
		if path != "":
			return path
	return ""
