extends RefCounted

const TILE_START := "START"
const TILE_EMPTY := "EMPTY"
const TILE_NORMAL := "NORMAL"
const TILE_ELITE := "ELITE"
const TILE_EVENT := "EVENT"
const TILE_REST := "REST"
const TILE_SHOP := "SHOP"
const TILE_CHEST := "CHEST"
const TILE_LOOKOUT := "LOOKOUT"
const TILE_OBSTACLE := "OBSTACLE"
const TILE_BOSS := "BOSS"

const DEFAULT_SIZE := 9
const DEFAULT_REVEAL_RADIUS := 3
const DEFAULT_LOOKOUT_RADIUS := 5

static func cell_id(row: int, col: int) -> String:
	return "%d:%d" % [row, col]

static func parse_cell_id(id: String) -> Vector2i:
	var parts := id.split(":")
	if parts.size() != 2:
		return Vector2i.ZERO
	return Vector2i(int(parts[1]), int(parts[0]))

static func get_cell(world_map: Dictionary, row: int, col: int) -> Dictionary:
	for cell: Dictionary in world_map.get("cells", []):
		if int(cell.get("row", -1)) == row and int(cell.get("col", -1)) == col:
			return cell
	return {}

static func get_cell_by_id(world_map: Dictionary, id: String) -> Dictionary:
	var pos := parse_cell_id(id)
	return get_cell(world_map, pos.y, pos.x)

static func cell_progress(row: int, col: int, size: int) -> int:
	return col + (size - 1 - row)

static func distance(a: Variant, b: Variant) -> int:
	var ar := int(a.get("row", 0)) if typeof(a) == TYPE_DICTIONARY else int(a.y)
	var ac := int(a.get("col", 0)) if typeof(a) == TYPE_DICTIONARY else int(a.x)
	var br := int(b.get("row", 0)) if typeof(b) == TYPE_DICTIONARY else int(b.y)
	var bc := int(b.get("col", 0)) if typeof(b) == TYPE_DICTIONARY else int(b.x)
	return abs(ar - br) + abs(ac - bc)

static func adjacent_cells(world_map: Dictionary, pos: Dictionary = {}) -> Array:
	var origin: Dictionary = pos if not pos.is_empty() else world_map.get("player_pos", world_map.get("playerPos", {}))
	var offsets := [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	var result: Array = []
	for offset: Vector2i in offsets:
		var cell := get_cell(world_map, int(origin.get("row", 0)) + offset.y, int(origin.get("col", 0)) + offset.x)
		if not cell.is_empty():
			result.append(cell)
	return result

static func is_revealed(world_map: Dictionary, cell: Dictionary) -> bool:
	return bool(world_map.get("revealed", {}).get(str(cell.get("id", "")), false))

static func is_visited(world_map: Dictionary, cell: Dictionary) -> bool:
	return bool(world_map.get("visited", {}).get(str(cell.get("id", "")), false))

static func is_completed(world_map: Dictionary, cell: Dictionary) -> bool:
	return bool(world_map.get("completed", {}).get(str(cell.get("id", "")), false))

static func is_reward_claimed(world_map: Dictionary, cell: Dictionary) -> bool:
	return bool(world_map.get("reward_claimed", {}).get(str(cell.get("id", "")), false))

static func is_destroyed(world_map: Dictionary, cell: Dictionary) -> bool:
	return bool(world_map.get("destroyed", {}).get(str(cell.get("id", "")), false))

static func roller_mark_turns(world_map: Dictionary, cell: Dictionary) -> int:
	return int(world_map.get("roller_marks", {}).get(str(cell.get("id", "")), 0))

static func can_move_to(world_map: Dictionary, cell: Dictionary) -> bool:
	if cell.is_empty() or not bool(cell.get("walkable", false)):
		return false
	if str(cell.get("type", "")) == TILE_OBSTACLE:
		return false
	if not is_revealed(world_map, cell):
		return false
	return distance(world_map.get("player_pos", {}), cell) == 1

static func reveal_around(world_map: Dictionary, pos: Dictionary, radius: int = DEFAULT_REVEAL_RADIUS) -> Dictionary:
	var next := world_map.duplicate(true)
	var revealed: Dictionary = next.get("revealed", {}).duplicate(true)
	for cell: Dictionary in next.get("cells", []):
		if distance(pos, cell) <= radius:
			revealed[str(cell.get("id", ""))] = true
	next["revealed"] = revealed
	return next

static func reveal_lookout(world_map: Dictionary, pos: Dictionary) -> Dictionary:
	return reveal_around(world_map, pos, DEFAULT_LOOKOUT_RADIUS)

static func reveal_specials(world_map: Dictionary, pos: Dictionary, radius: int = DEFAULT_LOOKOUT_RADIUS) -> Dictionary:
	var next := world_map.duplicate(true)
	var revealed: Dictionary = next.get("revealed", {}).duplicate(true)
	for cell: Dictionary in next.get("cells", []):
		if distance(pos, cell) <= radius and [TILE_CHEST, TILE_SHOP, TILE_BOSS, TILE_ELITE].has(str(cell.get("type", ""))):
			revealed[str(cell.get("id", ""))] = true
	next["revealed"] = revealed
	return next

static func get_roller_rules(world_map: Dictionary) -> Dictionary:
	var content: Dictionary = ContentDB.world_map_content()
	var roller_rules: Dictionary = content.get("roller_rules", {})
	var chapter := int(world_map.get("chapter", 1))
	var chapter_rules: Dictionary = roller_rules.get("chapterRules", roller_rules.get("chapter_rules", {})).get(str(chapter), {})
	if chapter_rules.is_empty():
		chapter_rules = roller_rules.get("chapterRules", roller_rules.get("chapter_rules", {})).get(chapter, {})
	var hero_trait: Dictionary = content.get("hero_map_traits", {}).get(str(world_map.get("hero_id", "")), {})
	var delay_turns := int(chapter_rules.get("delayTurns", chapter_rules.get("delay_turns", 3))) + int(hero_trait.get("rollerDelayBonus", hero_trait.get("roller_delay_bonus", 0)))
	var progress_per_turn := int(chapter_rules.get("progressPerTurn", chapter_rules.get("progress_per_turn", 1)))
	var safe_distance := int(roller_rules.get("safeDistance", roller_rules.get("safe_distance", 3))) + int(hero_trait.get("safeDistanceBonus", hero_trait.get("safe_distance_bonus", 0)))
	return {
		"delay_turns": max(0, delay_turns),
		"progress_per_turn": max(1, progress_per_turn),
		"safe_distance": max(1, safe_distance),
		"min_progress": int(roller_rules.get("minProgress", roller_rules.get("min_progress", -1))),
		"mark_time_penalty_per_turn": int(roller_rules.get("markTimePenaltyPerTurn", roller_rules.get("mark_time_penalty_per_turn", 5))),
		"min_level_ticks_after_marks": int(roller_rules.get("minLevelTicksAfterMarks", roller_rules.get("min_level_ticks_after_marks", 10))),
	}

static func roller_pressure(world_map: Dictionary, pos: Dictionary = {}) -> int:
	var target: Dictionary = pos if not pos.is_empty() else world_map.get("player_pos", {})
	var player_progress := cell_progress(int(target.get("row", 0)), int(target.get("col", 0)), int(world_map.get("size", DEFAULT_SIZE)))
	var rules := get_roller_rules(world_map)
	return max(0, int(world_map.get("roller", {}).get("progress", -1)) - player_progress + int(rules.get("safe_distance", 3)))

static func cell_time_penalty(world_map: Dictionary, cell: Dictionary) -> int:
	return roller_mark_turns(world_map, cell) * int(get_roller_rules(world_map).get("mark_time_penalty_per_turn", 5))

static func merge_level_effect(level: Dictionary, effect: Dictionary) -> Dictionary:
	if effect.is_empty():
		return level
	var next := level.duplicate(true)
	if effect.has("tagIncomeBonus"):
		next["tagIncomeBonus"] = _merge_flat_bonus(next.get("tagIncomeBonus", next.get("tag_income_bonus", {})), effect.get("tagIncomeBonus", {}))
	if effect.has("tag_income_bonus"):
		next["tag_income_bonus"] = _merge_flat_bonus(next.get("tag_income_bonus", next.get("tagIncomeBonus", {})), effect.get("tag_income_bonus", {}))
	if effect.has("tagIncomeModifiers"):
		next["tagIncomeModifiers"] = _merge_multipliers(next.get("tagIncomeModifiers", next.get("tag_income_modifiers", {})), effect.get("tagIncomeModifiers", {}))
	if effect.has("tag_income_modifiers"):
		next["tag_income_modifiers"] = _merge_multipliers(next.get("tag_income_modifiers", next.get("tagIncomeModifiers", {})), effect.get("tag_income_modifiers", {}))
	if effect.has("tagCostModifiers"):
		next["tagCostModifiers"] = _merge_multipliers(next.get("tagCostModifiers", next.get("tag_cost_modifiers", {})), effect.get("tagCostModifiers", {}))
	if effect.has("tag_cost_modifiers"):
		next["tag_cost_modifiers"] = _merge_multipliers(next.get("tag_cost_modifiers", next.get("tagCostModifiers", {})), effect.get("tag_cost_modifiers", {}))
	if effect.has("expansionDiscount"):
		next["expansionDiscount"] = float(next.get("expansionDiscount", next.get("expansion_discount", 1.0))) * float(effect.get("expansionDiscount", 1.0))
	if effect.has("expansion_discount"):
		next["expansion_discount"] = float(next.get("expansion_discount", next.get("expansionDiscount", 1.0))) * float(effect.get("expansion_discount", 1.0))
	if str(effect.get("type", "")) != "" and str(effect.get("type", "")) != "MODIFIERS":
		var scenario_effects: Array = next.get("scenarioEffects", next.get("scenario_effects", []))
		scenario_effects.append(effect)
		next["scenarioEffects"] = scenario_effects
		next["scenarioEffect"] = scenario_effects[0]
	return next

static func compose_encounter_level(base_level: Dictionary, world_map: Dictionary, tile: Dictionary) -> Dictionary:
	if tile.is_empty():
		return base_level
	var content := ContentDB.world_map_content()
	var next := base_level.duplicate(true)
	var region: Dictionary = content.get("regions", {}).get(str(tile.get("region_id", "")), {})
	next["scenarioEffect"] = null
	next["scenarioEffects"] = []
	next["name"] = "%s Route %s" % [str(region.get("shortName", region.get("short_name", "Expedition"))), str(base_level.get("name", "Town"))]
	next["desc"] = str(region.get("desc", base_level.get("desc", "")))
	for effect: Dictionary in region.get("effects", []):
		next = merge_level_effect(next, effect)
	if str(tile.get("type", "")) == TILE_ELITE and str(tile.get("elite_effect_id", "")) != "":
		var elite: Dictionary = content.get("elite_effects", {}).get(str(tile.get("elite_effect_id", "")), {})
		for effect: Dictionary in elite.get("effects", []):
			next = merge_level_effect(next, effect)
	if str(tile.get("type", "")) == TILE_BOSS:
		var boss: Dictionary = _boss_for_tile(world_map, tile)
		for effect: Dictionary in boss.get("effects", []):
			next = merge_level_effect(next, effect)
		for effect: Dictionary in boss.get("regionSynergy", boss.get("region_synergy", {})).get(str(tile.get("region_id", "")), []):
			next = merge_level_effect(next, effect)
		var chapter := int(world_map.get("chapter", 1))
		var difficulty: Dictionary = content.get("boss_difficulty_by_chapter", {}).get(str(chapter), content.get("boss_difficulty_by_chapter", {}).get(chapter, {}))
		next["rollerEarlyTicks"] = int(next.get("rollerEarlyTicks", next.get("roller_early_ticks", 0))) + int(difficulty.get("rollerEarlyTicks", difficulty.get("roller_early_ticks", 0)))
		next["pressureTimePenalty"] = int(next.get("pressureTimePenalty", next.get("pressure_time_penalty", 0))) + int(difficulty.get("pressureTimePenalty", difficulty.get("pressure_time_penalty", 0)))
		next["quotaMultiplier"] = float(next.get("quotaMultiplier", next.get("quota_multiplier", 1.0))) * float(difficulty.get("quotaMultiplier", difficulty.get("quota_multiplier", 1.0)))
		next["blockedPlotCount"] = int(next.get("blockedPlotCount", next.get("blocked_plot_count", 0))) + int(difficulty.get("blockedPlotCount", difficulty.get("blocked_plot_count", 0)))
		next["bossDifficulty"] = difficulty
	var pressure := roller_pressure(world_map)
	var tile_penalty := cell_time_penalty(world_map, tile)
	var economy: Dictionary = content.get("chapter_economy", {}).get(str(world_map.get("chapter", 1)), content.get("chapter_economy", {}).get(int(world_map.get("chapter", 1)), {}))
	next["worldPressure"] = pressure
	next["tileRollerMarkTurns"] = roller_mark_turns(world_map, tile)
	next["tileTimePenalty"] = tile_penalty
	next["timeModifier"] = float(next.get("timeModifier", next.get("time_modifier", 1.0))) * max(0.35, 1.0 - float(tile_penalty) / 60.0 - float(pressure) * 0.04)
	next["incomeModifier"] = float(next.get("incomeModifier", next.get("income_modifier", 1.0))) * float(economy.get("incomeMultiplier", economy.get("income_multiplier", 1.0)))
	next["expansionDiscount"] = float(next.get("expansionDiscount", next.get("expansion_discount", 1.0))) * float(economy.get("costMultiplier", economy.get("cost_multiplier", 1.0)))
	next["quotaMultiplier"] = float(next.get("quotaMultiplier", next.get("quota_multiplier", 1.0))) * (1.0 + float(pressure) * 0.06)
	return next

static func _merge_flat_bonus(base: Dictionary, addition: Dictionary) -> Dictionary:
	var next := base.duplicate(true)
	for key in addition.keys():
		next[key] = int(next.get(key, 0)) + int(addition[key])
	return next

static func _merge_multipliers(base: Dictionary, addition: Dictionary) -> Dictionary:
	var next := base.duplicate(true)
	for key in addition.keys():
		next[key] = float(next.get(key, 1.0)) * float(addition[key])
	return next

static func _boss_for_tile(world_map: Dictionary, tile: Dictionary) -> Dictionary:
	var bosses: Dictionary = ContentDB.world_map_content().get("bosses", {})
	for boss: Dictionary in bosses.values():
		if str(boss.get("id", "")) == str(tile.get("boss_id", "")):
			return boss
	var chapter := int(world_map.get("chapter", 1))
	return bosses.get(str(chapter), bosses.get(chapter, {}))

static func _should_roller_mark(cell: Dictionary) -> bool:
	return not [TILE_BOSS, TILE_OBSTACLE, TILE_START].has(str(cell.get("type", "")))

static func _add_roller_marks_up_to_progress(world_map: Dictionary, progress: int, roller_marks: Dictionary = {}) -> Dictionary:
	var next := roller_marks.duplicate(true)
	for cell: Dictionary in world_map.get("cells", []):
		if not _should_roller_mark(cell):
			continue
		var cell_progress_value := cell_progress(int(cell.get("row", 0)), int(cell.get("col", 0)), int(world_map.get("size", DEFAULT_SIZE)))
		if cell_progress_value <= progress:
			var id := str(cell.get("id", ""))
			next[id] = int(next.get(id, 0)) + 1
	return next

static func apply_roller_progress_delta(world_map: Dictionary, delta: int = 0) -> Dictionary:
	if delta == 0:
		return world_map
	var next := world_map.duplicate(true)
	var roller: Dictionary = next.get("roller", {}).duplicate(true)
	var progress: int = max(-1, int(roller.get("progress", -1)) + delta)
	roller["progress"] = progress
	var marks: Dictionary = next.get("roller_marks", {}).duplicate(true)
	if delta > 0:
		marks = _add_roller_marks_up_to_progress(next, progress, marks)
	next["roller_marks"] = marks
	roller["pressure"] = roller_pressure({"cells": next.get("cells", []), "size": next.get("size", DEFAULT_SIZE), "chapter": next.get("chapter", 1), "hero_id": next.get("hero_id", ""), "player_pos": next.get("player_pos", {}), "roller": roller, "roller_marks": marks})
	roller["caught_player"] = false
	next["roller"] = roller
	return next

static func advance_roller(world_map: Dictionary) -> Dictionary:
	var next := world_map.duplicate(true)
	var rules := get_roller_rules(next)
	var roller: Dictionary = next.get("roller", {}).duplicate(true)
	roller["turn"] = int(roller.get("turn", 0)) + 1
	var marks: Dictionary = next.get("roller_marks", {}).duplicate(true)
	if int(roller.get("turn", 0)) > int(roller.get("delay_turns", rules.get("delay_turns", 3))):
		roller["progress"] = int(roller.get("progress", -1)) + int(rules.get("progress_per_turn", 1))
		marks = _add_roller_marks_up_to_progress(next, int(roller.get("progress", -1)), marks)
	next["roller_marks"] = marks
	roller["pressure"] = roller_pressure({"cells": next.get("cells", []), "size": next.get("size", DEFAULT_SIZE), "chapter": next.get("chapter", 1), "hero_id": next.get("hero_id", ""), "player_pos": next.get("player_pos", {}), "roller": roller, "roller_marks": marks})
	roller["caught_player"] = false
	next["roller"] = roller
	return next

static func move_player(world_map: Dictionary, target_cell: Dictionary) -> Dictionary:
	var next := world_map.duplicate(true)
	next["selected_move_mode"] = false
	next["player_pos"] = {"row": int(target_cell.get("row", 0)), "col": int(target_cell.get("col", 0))}
	var visited: Dictionary = next.get("visited", {}).duplicate(true)
	visited[str(target_cell.get("id", ""))] = true
	next["visited"] = visited
	next = reveal_around(next, next["player_pos"])
	next = advance_roller(next)
	return next

static func mark_completed(world_map: Dictionary, cell: Dictionary, reward_claimed: bool = false) -> Dictionary:
	var next := world_map.duplicate(true)
	var visited: Dictionary = next.get("visited", {}).duplicate(true)
	var completed: Dictionary = next.get("completed", {}).duplicate(true)
	var claimed: Dictionary = next.get("reward_claimed", {}).duplicate(true)
	var id := str(cell.get("id", ""))
	visited[id] = true
	completed[id] = true
	if reward_claimed:
		claimed[id] = true
	next["visited"] = visited
	next["completed"] = completed
	next["reward_claimed"] = claimed
	return next

static func status_label(world_map: Dictionary, cell: Dictionary) -> String:
	if not is_revealed(world_map, cell):
		return "Unknown"
	if is_destroyed(world_map, cell):
		return "Destroyed"
	if roller_mark_turns(world_map, cell) > 0:
		return "Pressure x%d" % roller_mark_turns(world_map, cell)
	if is_reward_claimed(world_map, cell):
		return "Claimed"
	if is_completed(world_map, cell):
		return "Complete"
	if is_visited(world_map, cell):
		return "Visited"
	if can_move_to(world_map, cell):
		return "Move target"
	if not bool(cell.get("walkable", false)):
		return "Blocked"
	return "Unvisited"
