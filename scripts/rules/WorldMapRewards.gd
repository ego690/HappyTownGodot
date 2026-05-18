extends RefCounted

const WorldRules := preload("res://scripts/rules/WorldMapRules.gd")

static func reward_for_tile(tile: Dictionary, world_map: Dictionary = {}) -> Dictionary:
	var content := ContentDB.world_map_content()
	var type := str(tile.get("type", ""))
	var chapter := int(tile.get("chapter", world_map.get("chapter", 1)))
	var reward: Dictionary = content.get("tile_rewards", {}).get(type, {"mapGold": 0, "packCount": 0, "label": "No reward"}).duplicate(true)
	if type == WorldRules.TILE_CHEST:
		var variant := tile_variant(tile)
		if variant.has("reward"):
			reward = variant.get("reward", {}).duplicate(true)
			reward["label"] = variant.get("label", variant.get("title", "Chest reward"))
			reward["variant_id"] = variant.get("id", "")
			reward["title"] = variant.get("title", "")
	var multipliers: Dictionary = content.get("chapter_reward_multipliers", {}).get(str(chapter), content.get("chapter_reward_multipliers", {}).get(chapter, {"mapGold": 1, "packCount": 1}))
	var base_map_gold := float(reward.get("mapGold", reward.get("map_gold", 0)))
	var map_gold_multiplier := float(multipliers.get("mapGold", multipliers.get("map_gold", 1)))
	var base_pack_count := float(reward.get("packCount", reward.get("pack_count", 0)))
	var pack_count_multiplier := float(multipliers.get("packCount", multipliers.get("pack_count", 1)))
	var map_gold := int(round(base_map_gold * map_gold_multiplier))
	var pack_count := int(round(base_pack_count * pack_count_multiplier))
	reward["mapGold"] = map_gold
	reward["packCount"] = max(0, pack_count)
	return reward

static func trigger_kind(tile_type: String) -> String:
	if [WorldRules.TILE_NORMAL, WorldRules.TILE_ELITE, WorldRules.TILE_BOSS].has(tile_type):
		return "ENCOUNTER"
	if [WorldRules.TILE_EMPTY, WorldRules.TILE_CHEST, WorldRules.TILE_LOOKOUT, WorldRules.TILE_EVENT, WorldRules.TILE_REST, WorldRules.TILE_SHOP].has(tile_type):
		return "INSTANT"
	return "NONE"

static func tile_variant(tile: Dictionary) -> Dictionary:
	if tile.is_empty():
		return {}
	var type := str(tile.get("type", ""))
	var bucket := ""
	if type == WorldRules.TILE_EVENT:
		bucket = "event"
	elif type == WorldRules.TILE_REST:
		bucket = "rest"
	elif type == WorldRules.TILE_CHEST:
		bucket = "chest"
	elif type == WorldRules.TILE_LOOKOUT:
		bucket = "lookout"
	elif type == WorldRules.TILE_SHOP:
		bucket = "shop"
	elif type == WorldRules.TILE_EMPTY:
		bucket = "empty"
	if bucket == "":
		return {}
	var variants: Dictionary = ContentDB.world_map_content().get("variants", {}).get(bucket, {})
	var values := variants.values()
	if values.is_empty():
		return {}
	var key := str(tile.get("content_id", tile.get("id", "")))
	return values[_hash_string(key) % values.size()]

static func apply_reward(world_map: Dictionary, tile: Dictionary, reward: Dictionary) -> Dictionary:
	var next := world_map.duplicate(true)
	var gold_delta := int(reward.get("mapGold", reward.get("map_gold", 0)))
	if gold_delta != 0:
		next["map_gold"] = max(0, int(next.get("map_gold", 0)) + gold_delta)
	var blueprint_source: Variant = reward.get("packCount", reward.get("pack_count", 0))
	if blueprint_source == 0:
		blueprint_source = reward.get("blueprintCount", reward.get("blueprint_count", 0))
	var blueprint_count := int(blueprint_source)
	if blueprint_count > 0:
		var inventory: Dictionary = next.get("reward_blueprints", {}).duplicate(true)
		var picks := create_blueprint_rewards(blueprint_count, next.get("unlocked_building_ids", []), {
			"chapter": int(next.get("chapter", 1)),
			"tile_type": str(tile.get("type", "")),
		})
		for building_id: String in picks:
			inventory[building_id] = int(inventory.get(building_id, 0)) + 1
		next["reward_blueprints"] = inventory
	if int(reward.get("rollerProgress", reward.get("roller_progress", 0))) != 0:
		next = WorldRules.apply_roller_progress_delta(next, int(reward.get("rollerProgress", reward.get("roller_progress", 0))))
	next["last_reward"] = reward
	return next

static func create_blueprint_rewards(count: int = 1, unlocked_building_ids: Array = [], context: Dictionary = {}) -> Array[String]:
	var unlocked := {}
	for id in unlocked_building_ids:
		unlocked[str(id)] = true
	var candidates: Array = []
	for building: Dictionary in ContentDB.buildings_by_id.values():
		if str(building.get("draft_pack_name", building.get("draftPackName", ""))) == "":
			continue
		if bool(building.get("not_in_packs", building.get("notInPacks", false))):
			continue
		if not unlocked.is_empty() and not unlocked.has(str(building.get("id", ""))):
			continue
		candidates.append(building)
	if candidates.is_empty():
		return []
	var weights := _blueprint_rarity_weights(context)
	var result: Array[String] = []
	for _idx in range(count):
		var entries: Array = []
		for building: Dictionary in candidates:
			entries.append({
				"value": str(building.get("id", "")),
				"weight": int(weights.get(str(building.get("rarity", "COMMON")), 1)),
			})
		result.append(str(_weighted_pick(entries)))
	return result

static func choice_for_tile(tile: Dictionary, context: Dictionary = {}) -> Dictionary:
	var type := str(tile.get("type", ""))
	var variant := tile_variant(tile)
	var map_gold := int(context.get("map_gold", 0))
	var base := {
		"tile_id": str(tile.get("id", "")),
		"content_id": str(tile.get("content_id", "")),
		"title": "Map Event",
		"body": "Choose a route action.",
		"options": [],
	}
	if type == WorldRules.TILE_EVENT:
		base["title"] = str(variant.get("title", "Roadside Commission"))
		base["body"] = str(variant.get("body", "A local offer appears beside the road."))
		base["options"] = [
			{"id": "event_gold", "label": "Take short work", "desc": "Gain 25 supplies.", "result": {"mapGold": 25}},
			{"id": "event_blueprint", "label": "Trade for blueprint", "desc": "Gain 1 blueprint and advance pressure.", "result": {"blueprintCount": 1, "rollerProgress": 1}},
			{"id": "event_scout", "label": "Buy intel", "desc": "Spend 15 supplies to reveal farther.", "cost": 15, "disabled": map_gold < 15, "disabledReason": "Not enough supplies", "result": {"mapGold": -15, "revealLookout": true}},
		]
	elif type == WorldRules.TILE_REST:
		base["title"] = str(variant.get("title", "Temporary Camp"))
		base["body"] = str(variant.get("body", "The team can regroup before the next route."))
		base["options"] = [
			{"id": "rest_pressure", "label": "Slow the crew", "desc": "Move the roller front back.", "result": {"rollerProgress": -1}},
			{"id": "rest_skill", "label": "Restore hero skill", "desc": "Restore one hero skill charge.", "result": {"restoreSkill": true}},
			{"id": "rest_blueprint", "label": "Sort blueprints", "desc": "Gain 1 blueprint.", "result": {"blueprintCount": 1}},
		]
	elif type == WorldRules.TILE_SHOP:
		base["title"] = str(variant.get("title", "Mobile Caravan"))
		base["body"] = str(variant.get("body", "A caravan offers route supplies."))
		base["options"] = [
			{"id": "shop_blueprints", "label": "Buy blueprint pack", "desc": "Spend 30 supplies for 2 blueprints.", "cost": 30, "disabled": map_gold < 30, "disabledReason": "Not enough supplies", "result": {"mapGold": -30, "blueprintCount": 2}},
			{"id": "shop_tip", "label": "Buy route intel", "desc": "Reveal farther.", "cost": 15, "disabled": map_gold < 15, "disabledReason": "Not enough supplies", "result": {"mapGold": -15, "revealLookout": true}},
			{"id": "shop_leave", "label": "Leave", "desc": "Keep moving.", "result": {}},
		]
	return base

static func apply_choice_result(world_map: Dictionary, tile: Dictionary, result: Dictionary) -> Dictionary:
	var next := apply_reward(world_map, tile, result)
	if bool(result.get("revealLookout", result.get("reveal_lookout", false))):
		next = WorldRules.reveal_lookout(next, next.get("player_pos", {}))
	if bool(result.get("revealSmall", result.get("reveal_small", false))):
		next = WorldRules.reveal_around(next, next.get("player_pos", {}), 2)
	if bool(result.get("revealSpecials", result.get("reveal_specials", false))):
		next = WorldRules.reveal_specials(next, next.get("player_pos", {}))
	if bool(result.get("restoreSkill", result.get("restore_skill", false))):
		next["restore_skill_pending"] = true
	return next

static func _blueprint_rarity_weights(context: Dictionary) -> Dictionary:
	var content := ContentDB.world_map_content()
	var chapter := int(context.get("chapter", 1))
	var base: Dictionary = content.get("blueprint_rarity_weights_by_chapter", {}).get(str(chapter), content.get("blueprint_rarity_weights_by_chapter", {}).get(chapter, {"COMMON": 68, "RARE": 26, "EPIC": 6, "LEGENDARY": 0}))
	var bonuses: Dictionary = content.get("blueprint_source_bonuses", {}).get(str(context.get("tile_type", "")), {})
	var result := {}
	for rarity in base.keys():
		result[str(rarity)] = max(0, int(base[rarity]) + int(bonuses.get(str(rarity), 0)))
	return result

static func _weighted_pick(entries: Array) -> Variant:
	var total := 0
	for entry: Dictionary in entries:
		total += int(entry.get("weight", 0))
	var roll := RngService.randi_range(1, max(1, total))
	for entry: Dictionary in entries:
		roll -= int(entry.get("weight", 0))
		if roll <= 0:
			return entry.get("value", "")
	return entries.back().get("value", "")

static func _hash_string(value: String) -> int:
	var hash := 2166136261
	for index in range(value.length()):
		hash = int(hash ^ value.unicode_at(index))
		hash = int((hash * 16777619) & 0xffffffff)
	return hash
