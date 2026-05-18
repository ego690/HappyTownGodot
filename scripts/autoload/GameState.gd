extends Node

const Rules := preload("res://scripts/rules/TownRules.gd")
const ShopRulesLib := preload("res://scripts/rules/ShopRules.gd")
const MetaProgressLib := preload("res://scripts/rules/MetaProgress.gd")
const RelicEffectsLib := preload("res://scripts/rules/RelicEffects.gd")
const WorldMapGenerationLib := preload("res://scripts/rules/WorldMapGeneration.gd")
const WorldMapRulesLib := preload("res://scripts/rules/WorldMapRules.gd")
const WorldMapRewardsLib := preload("res://scripts/rules/WorldMapRewards.gd")
const CellStateLib := preload("res://scripts/logic/CellState.gd")

signal run_started(run_state: Dictionary)
signal run_changed(run_state: Dictionary)
signal grid_changed(grid: Array)
signal gold_changed(gold: int)
signal inventory_changed(inventory: Dictionary)
signal selected_blueprint_changed(building_id: String)
signal expansion_changed(info: Dictionary)
signal demolition_changed(info: Dictionary)
signal shop_changed(shop_state: Dictionary)
signal held_items_changed(items: Array)
signal service_progress_changed(progress: Dictionary)
signal settlement_ready(settlement: Dictionary)
signal save_changed(save_data: Dictionary)
signal settings_changed(settings: Dictionary)
signal tutorial_changed(tutorial_state: Dictionary)
signal world_map_changed(world_map: Dictionary)
signal world_tile_resolved(result: Dictionary)

var profile: Dictionary = {}
var run_state: Dictionary = {}
var selected_blueprint_id: String = ""
var selected_tool_id: String = ""
var world_map_state: Dictionary = {}

func apply_save(save_data: Dictionary) -> void:
	profile = MetaProgressLib.merge_default_unlocks(save_data)
	save_changed.emit(profile)
	settings_changed.emit(profile.get("menu_settings", {}))
	tutorial_changed.emit(profile.get("tutorial", {}))

func start_run(hero_id: String) -> void:
	var hero: Dictionary = ContentDB.hero(hero_id)
	if hero.is_empty():
		hero_id = "MAYOR"
	var role_relic_id: String = ContentDB.role_passive_relic_id(hero_id)
	var day: int = 1
	var level: Dictionary = ContentDB.level_for_day(day, false)
	var owned_relic_ids: Array = [role_relic_id] if role_relic_id != "" else []
	var starting_gold: int = ContentDB.starting_gold_for_hero(hero_id)
	if owned_relic_ids.has("CRUMPLED_RED_ENVELOPE"):
		starting_gold += 20
	run_state = {
		"hero_id": hero_id,
		"day": day,
		"gold": starting_gold,
		"owned_relic_ids": owned_relic_ids,
		"held_items": [],
		"inventory": ContentDB.hero_starting_blueprints(hero_id),
		"grid": Rules.create_grid(level),
		"phase": "PREP",
		"settlement": {},
		"service": {},
		"shop": {},
		"skill_uses": int(ContentDB.hero(hero_id).get("maxUses", ContentDB.hero(hero_id).get("max_uses", 1))),
	}
	world_map_state = {}
	selected_blueprint_id = _first_available_blueprint()
	run_started.emit(run_state)
	run_changed.emit(run_state)
	grid_changed.emit(run_state["grid"])
	gold_changed.emit(int(run_state["gold"]))
	inventory_changed.emit(run_state["inventory"])
	selected_blueprint_changed.emit(selected_blueprint_id)

func start_day() -> void:
	if run_state.is_empty():
		return
	var level: Dictionary = run_state.get("level", ContentDB.level_for_day(int(run_state.get("day", 1)), false))
	run_state["grid"] = Rules.create_grid(level)
	run_state["phase"] = "PREP"
	run_state["settlement"] = {}
	run_state["service"] = {}
	run_state["shop"] = {}
	run_state["skill_uses"] = int(ContentDB.hero(str(run_state.get("hero_id", "MAYOR"))).get("maxUses", ContentDB.hero(str(run_state.get("hero_id", "MAYOR"))).get("max_uses", 1)))
	selected_tool_id = ""
	selected_blueprint_id = _first_available_blueprint()
	emit_current_run()

func set_phase(phase: String) -> void:
	if run_state.is_empty():
		return
	run_state["phase"] = phase
	run_changed.emit(run_state)

func select_tool(tool_id: String) -> void:
	selected_tool_id = tool_id
	if tool_id != "BUILDING":
		selected_blueprint_id = ""
		selected_blueprint_changed.emit(selected_blueprint_id)

func get_current_quota() -> int:
	var quota := ContentDB.quota_for_day(int(run_state.get("day", 1)))
	var level: Dictionary = run_state.get("level", {})
	if not level.is_empty():
		quota = int(round(float(quota) * float(level.get("quotaMultiplier", level.get("quota_multiplier", 1.0)))))
	return quota

func get_expansion_cost() -> int:
	var grid: Array = run_state.get("grid", [])
	var level: Dictionary = run_state.get("level", ContentDB.level_for_day(int(run_state.get("day", 1)), false))
	return Rules.get_expansion_cost(grid, level)

func is_cell_expandable(cell_idx: int) -> bool:
	var grid: Array = run_state.get("grid", [])
	return Rules.is_cell_expandable(cell_idx, grid)

func is_grid_fully_unlocked() -> bool:
	var grid: Array = run_state.get("grid", [])
	return Rules.is_grid_fully_unlocked(grid)

func expand_cell(cell_idx: int, emit_signals: bool = true) -> bool:
	if run_state.get("phase", "PREP") != "PREP":
		return false
	if not is_cell_expandable(cell_idx):
		return false
	var cost: int = get_expansion_cost()
	if int(run_state.get("gold", 0)) < cost:
		if emit_signals:
			expansion_changed.emit({
				"expanded": false,
				"cell_idx": cell_idx,
				"cost": cost,
				"reason": "not_enough_gold",
			})
		return false
	var progress_key: String = "EXPAND:%d" % cell_idx
	var tool_progress: Dictionary = run_state.get("tool_progress", {})
	tool_progress[progress_key] = int(tool_progress.get(progress_key, 0)) + 1
	run_state["tool_progress"] = tool_progress
	if int(tool_progress[progress_key]) < CellStateLib.TOOL_PROGRESS_REQUIRED:
		if emit_signals:
			expansion_changed.emit({
				"expanded": false,
				"cell_idx": cell_idx,
				"cost": cost,
				"progress": int(tool_progress[progress_key]),
				"required": CellStateLib.TOOL_PROGRESS_REQUIRED,
				"reason": "in_progress",
			})
			run_changed.emit(run_state)
		return false
	var grid: Array = run_state.get("grid", [])
	grid[cell_idx] = null
	tool_progress.erase(progress_key)
	run_state["tool_progress"] = tool_progress
	run_state["gold"] = int(run_state.get("gold", 0)) - cost
	run_state["grid"] = grid
	if emit_signals:
		grid_changed.emit(grid)
		gold_changed.emit(int(run_state["gold"]))
		expansion_changed.emit({
			"expanded": true,
			"cell_idx": cell_idx,
			"cost": cost,
			"next_cost": get_expansion_cost(),
			"progress": CellStateLib.TOOL_PROGRESS_REQUIRED,
			"required": CellStateLib.TOOL_PROGRESS_REQUIRED,
		})
		run_changed.emit(run_state)
	return true

func demolish_cell(cell_idx: int, emit_signals: bool = true) -> Dictionary:
	var result: Dictionary = {
		"demolished": false,
		"cell_idx": cell_idx,
	}
	if run_state.get("phase", "PREP") != "PREP":
		result["reason"] = "not_prep_phase"
		if emit_signals:
			demolition_changed.emit(result)
		return result
	var grid: Array = run_state.get("grid", [])
	var check: Dictionary = Rules.can_demolish_cell(cell_idx, grid)
	result.merge(check, true)
	if not bool(check.get("ok", false)):
		if emit_signals:
			demolition_changed.emit(result)
		return result
	var gold_delta: int = _demolition_gold_delta(check, grid)
	if int(run_state.get("gold", 0)) + gold_delta < 0:
		result["ok"] = false
		result["reason"] = "not_enough_gold"
		result["gold_delta"] = gold_delta
		if emit_signals:
			demolition_changed.emit(result)
		return result
	var progress_key: String = "DEMOLISH:%d" % int(check.get("origin_idx", cell_idx))
	var tool_progress: Dictionary = run_state.get("tool_progress", {})
	tool_progress[progress_key] = int(tool_progress.get(progress_key, 0)) + 1
	run_state["tool_progress"] = tool_progress
	if int(tool_progress[progress_key]) < CellStateLib.TOOL_PROGRESS_REQUIRED:
		result["reason"] = "in_progress"
		result["progress"] = int(tool_progress[progress_key])
		result["required"] = CellStateLib.TOOL_PROGRESS_REQUIRED
		if emit_signals:
			demolition_changed.emit(result)
			run_changed.emit(run_state)
		return result
	result = Rules.demolish_building_at(cell_idx, grid)
	tool_progress.erase(progress_key)
	run_state["tool_progress"] = tool_progress
	result["cell_idx"] = cell_idx
	result["gold_delta"] = gold_delta
	result["cost"] = max(0, -gold_delta)
	result["refund"] = max(0, gold_delta)
	result["progress"] = CellStateLib.TOOL_PROGRESS_REQUIRED
	result["required"] = CellStateLib.TOOL_PROGRESS_REQUIRED
	run_state["gold"] = int(run_state.get("gold", 0)) + gold_delta
	run_state["grid"] = grid
	if emit_signals:
		grid_changed.emit(grid)
		gold_changed.emit(int(run_state["gold"]))
		demolition_changed.emit(result)
		run_changed.emit(run_state)
	return result

func select_blueprint(building_id: String, emit_signals: bool = true) -> void:
	var inventory: Dictionary = run_state.get("inventory", {})
	if int(inventory.get(building_id, 0)) <= 0:
		return
	selected_blueprint_id = building_id
	if emit_signals:
		selected_blueprint_changed.emit(selected_blueprint_id)

func place_selected_building(cell_idx: int, emit_signals: bool = true) -> bool:
	if selected_blueprint_id == "":
		return false
	if run_state.get("phase", "PREP") != "PREP":
		return false
	var grid: Array = run_state.get("grid", [])
	var inventory: Dictionary = run_state.get("inventory", {})
	var count: int = int(inventory.get(selected_blueprint_id, 0))
	if count <= 0:
		return false
	var building: Dictionary = ContentDB.building(selected_blueprint_id)
	if not Rules.can_place_building_at(building, cell_idx, grid):
		return false
	var cost: int = _adjusted_build_cost(building)
	if int(run_state.get("gold", 0)) < cost and not bool(building.get("can_build_with_debt", false)):
		return false
	if not Rules.place_building_on_grid(selected_blueprint_id, cell_idx, grid, cost):
		return false
	inventory[selected_blueprint_id] = count - 1
	run_state["gold"] = int(run_state.get("gold", 0)) - cost
	run_state["built_this_day"] = int(run_state.get("built_this_day", 0)) + 1
	run_state["grid"] = grid
	run_state["inventory"] = inventory
	_apply_on_build_effects(building)
	if int(inventory.get(selected_blueprint_id, 0)) <= 0:
		selected_blueprint_id = _first_available_blueprint()
	if emit_signals:
		emit_current_run()
	return true

func emit_current_run() -> void:
	grid_changed.emit(run_state.get("grid", []))
	gold_changed.emit(int(run_state.get("gold", 0)))
	inventory_changed.emit(run_state.get("inventory", {}))
	selected_blueprint_changed.emit(selected_blueprint_id)
	run_changed.emit(run_state)

func run_service_phase() -> Dictionary:
	if run_state.is_empty():
		return {}
	if run_state.get("phase", "PREP") != "PREP":
		return {}
	var plan: Dictionary = _create_service_plan()
	if int(plan.get("visitors_served", 0)) <= 0:
		return _finish_service_plan(plan)
	run_state["phase"] = "SIM"
	run_state["service"] = plan
	service_progress_changed.emit(plan)
	run_changed.emit(run_state)
	return {}

func debug_service_plan() -> Dictionary:
	if run_state.is_empty():
		return {}
	if run_state.get("phase", "PREP") != "PREP":
		return {}
	var plan: Dictionary = _create_service_plan()
	return plan

func debug_finish_service_immediate() -> Dictionary:
	if run_state.is_empty():
		return {}
	if run_state.get("phase", "PREP") != "PREP":
		return {}
	var plan: Dictionary = _create_service_plan()
	return _finish_service_plan(plan, false)

func advance_service(delta: float) -> void:
	if run_state.get("phase", "") != "SIM":
		return
	var service: Dictionary = run_state.get("service", {})
	if service.is_empty():
		_finish_service_plan(_create_service_plan())
		return
	var duration: float = max(0.25, float(service.get("duration", 1.6)))
	service["elapsed"] = min(duration, float(service.get("elapsed", 0.0)) + delta)
	var progress: float = float(service["elapsed"]) / duration
	service["progress"] = progress
	run_state["service"] = service
	service_progress_changed.emit(service)
	run_changed.emit(run_state)
	if progress >= 1.0:
		_finish_service_plan(service)

func apply_tick_effects(clock_tick: int) -> Dictionary:
	var patch: Dictionary = Rules.resolve_tick_effects(run_state, clock_tick)
	_apply_blueprint_income_delta_patch(patch)
	run_changed.emit(run_state)
	return patch

func apply_service_tick_effects() -> Dictionary:
	var patch: Dictionary = Rules.resolve_service_tick_effects(run_state)
	_apply_blueprint_income_delta_patch(patch)
	run_changed.emit(run_state)
	return patch

func _apply_blueprint_income_delta_patch(patch: Dictionary) -> void:
	var blueprint_delta: Dictionary = run_state.get("blueprint_income_delta", {})
	for building_id: Variant in patch.get("blueprint_income_delta", {}).keys():
		blueprint_delta[str(building_id)] = int(blueprint_delta.get(str(building_id), 0)) + int(patch["blueprint_income_delta"][building_id])
	run_state["blueprint_income_delta"] = blueprint_delta

func use_hero_skill(emit_signals: bool = true) -> Dictionary:
	if run_state.get("phase", "") != "PREP":
		return {"ok": false, "reason": "not_prep_phase"}
	if int(run_state.get("skill_uses", 0)) <= 0:
		return {"ok": false, "reason": "no_uses"}
	var hero_id: String = str(run_state.get("hero_id", "MAYOR"))
	var result: Dictionary = {"ok": true, "hero_id": hero_id}
	if hero_id == "MAYOR":
		var amount: int = int(floor(float(get_current_quota()) * 0.2))
		run_state["gold"] = int(run_state.get("gold", 0)) + amount
		result["gold_gained"] = amount
	elif hero_id == "PROMOTER":
		var plan: Dictionary = Rules.create_service_plan(run_state)
		var income: int = int(plan.get("income_total", 0))
		run_state["gold"] = int(run_state.get("gold", 0)) + income
		run_state["grid"] = plan.get("grid_after", run_state.get("grid", []))
		result["income"] = income
		result["visitors_served"] = int(plan.get("visitors_served", 0))
	elif hero_id == "ARCHITECT":
		result["buffed_cells"] = _apply_architect_skill()
	elif hero_id == "INVESTOR":
		result["boosted_blueprints"] = _apply_investor_skill()
	else:
		return {"ok": false, "reason": "unsupported_hero"}
	run_state["skill_uses"] = int(run_state.get("skill_uses", 0)) - 1
	if emit_signals:
		grid_changed.emit(run_state.get("grid", []))
		gold_changed.emit(int(run_state.get("gold", 0)))
		run_changed.emit(run_state)
	return result

func _apply_architect_skill() -> Array[int]:
	var grid: Array = run_state.get("grid", [])
	var targets: Array[int] = []
	for idx in range(grid.size()):
		var cell: Variant = grid[idx]
		if not CellStateLib.is_operational(cell):
			continue
		var building: Dictionary = ContentDB.building(str(cell.get("id", "")))
		if bool(building.get("is_buff", building.get("isBuff", false))):
			continue
		targets.append(idx)
		if targets.size() >= 3:
			break
	for idx: int in targets:
		var cell: Dictionary = grid[idx]
		cell["bonusIncome"] = int(cell.get("bonusIncome", 0)) + 5
		grid[idx] = cell
	run_state["grid"] = grid
	return targets

func _apply_investor_skill() -> Array[String]:
	var inventory: Dictionary = run_state.get("inventory", {})
	var blueprint_delta: Dictionary = run_state.get("blueprint_income_delta", {})
	var boosted: Array[String] = []
	for building_id: Variant in inventory.keys():
		if int(inventory.get(building_id, 0)) <= 0:
			continue
		var id: String = str(building_id)
		blueprint_delta[id] = int(blueprint_delta.get(id, 0)) + 8
		boosted.append(id)
	run_state["blueprint_income_delta"] = blueprint_delta
	return boosted

func _create_service_plan() -> Dictionary:
	return Rules.create_service_plan(run_state)

func _finish_service_plan(service: Dictionary, emit_signals: bool = true) -> Dictionary:
	var tick_patch: Dictionary = apply_service_tick_effects()
	var grid: Array = service.get("grid_after", run_state.get("grid", []))
	var income_total: int = int(service.get("income_total", 0))
	var visitors_served: int = int(service.get("visitors_served", 0))
	var day_consume_count: int = int(service.get("day_consume_count", visitors_served))
	run_state["gold"] = int(run_state.get("gold", 0)) + income_total
	run_state["grid"] = grid
	run_state["day_consume_count"] = int(run_state.get("day_consume_count", 0)) + day_consume_count
	var target: int = get_current_quota()
	var success: bool = int(run_state["gold"]) >= target
	var prosperity: Dictionary = Rules.calculate_prosperity_settlement(int(run_state.get("day", 1)), int(run_state["gold"]), target)
	var reward_parts: Array = prosperity.get("parts", []) if success else [{
		"id": "FAILED_ATTEMPT",
		"label": "Attempt reward",
		"value": 5,
	}]
	var base_reward: int = int(prosperity.get("total", 25)) if success else 5
	var tin_coin_box_bonus: int = 12 if run_state.get("owned_relic_ids", []).has("TIN_COIN_BOX") else 0
	if tin_coin_box_bonus > 0:
		reward_parts.append({
			"id": "TIN_COIN_BOX",
			"label": "Tin coin box",
			"value": tin_coin_box_bonus,
		})
	var settlement: Dictionary = {
		"day": int(run_state.get("day", 1)),
		"success": success,
		"final_gold": int(run_state["gold"]),
		"target": target,
		"surplus": int(prosperity.get("surplus", 0)) if success else 0,
		"income": income_total,
		"visitors_served": visitors_served,
		"day_consume_count": day_consume_count,
		"meta_reward_base": base_reward,
		"meta_reward_bonus": tin_coin_box_bonus,
		"meta_reward": base_reward + tin_coin_box_bonus,
		"reward_parts": reward_parts,
		"tick_effects": tick_patch,
	}
	run_state["phase"] = "SETTLEMENT"
	run_state["settlement"] = settlement
	run_state["service"] = service
	if emit_signals:
		grid_changed.emit(grid)
		gold_changed.emit(int(run_state["gold"]))
		settlement_ready.emit(settlement)
		run_changed.emit(run_state)
	return settlement

func confirm_settlement() -> void:
	if run_state.get("phase", "") != "SETTLEMENT":
		return
	var settlement: Dictionary = run_state.get("settlement", {})
	if settlement.is_empty():
		return
	if bool(settlement.get("reward_claimed", false)):
		return
	settlement["reward_claimed"] = true
	run_state["settlement"] = settlement
	profile["meta_currency"] = int(profile.get("meta_currency", 0)) + int(settlement.get("meta_reward", 0))
	SaveService.save_data = profile
	SaveService.save_now()
	save_changed.emit(profile)
	if bool(settlement.get("success", false)) and not Rules.is_campaign_complete_after_day(int(run_state.get("day", 1)), false):
		open_shop()
	else:
		run_state["phase"] = "FINISHED"
		run_state["finish_status"] = "VICTORY" if bool(settlement.get("success", false)) else "GAME_OVER"
		run_changed.emit(run_state)

func open_shop() -> Dictionary:
	if run_state.is_empty():
		return {}
	if run_state.get("phase", "") != "SETTLEMENT":
		return {}
	var settlement: Dictionary = run_state.get("settlement", {})
	if not bool(settlement.get("success", false)):
		return {}
	run_state["shop_refresh_count"] = 0
	run_state["unlocked_building_ids"] = profile.get("unlocked_building_ids", [])
	run_state["unlocked_relic_ids"] = profile.get("unlocked_relic_ids", [])
	var shop_state: Dictionary = ShopRulesLib.create_shop_state(run_state)
	run_state["phase"] = "SHOP"
	run_state["shop"] = shop_state
	shop_changed.emit(shop_state)
	run_changed.emit(run_state)
	return shop_state

func refresh_shop(emit_signals: bool = true) -> Dictionary:
	if run_state.get("phase", "") != "SHOP":
		return {"ok": false, "reason": "not_shop_phase"}
	var shop_state: Dictionary = run_state.get("shop", {})
	if typeof(shop_state.get("opened_pack", {})) == TYPE_DICTIONARY and not shop_state.get("opened_pack", {}).is_empty():
		return {"ok": false, "reason": "unresolved_pack"}
	var cost: int = ShopRulesLib.refresh_cost(run_state)
	if int(run_state.get("gold", 0)) < cost:
		return {"ok": false, "reason": "not_enough_gold", "cost": cost}
	run_state["gold"] = int(run_state.get("gold", 0)) - cost
	run_state["shop_refresh_count"] = int(run_state.get("shop_refresh_count", 0)) + 1
	var next_shop_state: Dictionary = ShopRulesLib.create_shop_state(run_state)
	next_shop_state["feedback_timer"] = 0.0
	run_state["shop"] = next_shop_state
	var result: Dictionary = {
		"ok": true,
		"cost": cost,
		"gold": int(run_state["gold"]),
		"shop": next_shop_state,
	}
	if emit_signals:
		gold_changed.emit(int(run_state["gold"]))
		shop_changed.emit(next_shop_state)
		run_changed.emit(run_state)
	return result

func buy_shop_offer(offer_id: String, emit_signals: bool = true) -> Dictionary:
	var shop_state: Dictionary = run_state.get("shop", {})
	var result: Dictionary = ShopRulesLib.can_buy_offer(shop_state, offer_id, int(run_state.get("gold", 0)))
	if not bool(result.get("ok", false)):
		if emit_signals:
			shop_changed.emit(shop_state)
		return result
	var offer: Dictionary = result.get("offer", {})
	var cost: int = int(offer.get("cost", 0))
	run_state["gold"] = int(run_state.get("gold", 0)) - cost
	var offer_kind: String = str(offer.get("kind", ""))
	if offer_kind == "BLUEPRINT":
		var inventory: Dictionary = run_state.get("inventory", {})
		var building_id: String = str(offer.get("building_id", ""))
		inventory[building_id] = int(inventory.get(building_id, 0)) + int(offer.get("count", 1))
		run_state["inventory"] = inventory
		if selected_blueprint_id == "":
			selected_blueprint_id = building_id
	elif offer_kind == "BLUEPRINT_PACK" or offer_kind == "RELIC_PACK":
		shop_state["opened_pack"] = {
			"offer_id": str(offer.get("id", "")),
			"kind": offer_kind,
			"name": offer.get("name", ""),
			"choices": ShopRulesLib.open_pack_choices(offer),
		}
	elif offer_kind == "CONSUMABLE":
		var held_items: Array = run_state.get("held_items", [])
		held_items.append(str(offer.get("consumable_id", "")))
		run_state["held_items"] = held_items
	var purchased: Array = shop_state.get("purchased_offer_ids", [])
	purchased.append(offer_id)
	shop_state["purchased_offer_ids"] = purchased
	run_state["shop"] = shop_state
	result["gold"] = int(run_state["gold"])
	result["inventory"] = run_state.get("inventory", {})
	result["owned_relic_ids"] = run_state.get("owned_relic_ids", [])
	result["held_items"] = run_state.get("held_items", [])
	if emit_signals:
		gold_changed.emit(int(run_state["gold"]))
		inventory_changed.emit(run_state.get("inventory", {}))
		held_items_changed.emit(run_state.get("held_items", []))
		selected_blueprint_changed.emit(selected_blueprint_id)
		shop_changed.emit(shop_state)
		run_changed.emit(run_state)
	return result

func use_consumable(item_id: String, target_cell_idx: int = -1, emit_signals: bool = true) -> Dictionary:
	if run_state.get("phase", "") != "PREP":
		return {"ok": false, "reason": "not_prep_phase"}
	var held_items: Array = run_state.get("held_items", [])
	var item_index: int = held_items.find(item_id)
	if item_index < 0:
		return {"ok": false, "reason": "missing_item"}
	var result: Dictionary = _apply_consumable_effect(item_id, target_cell_idx)
	if not bool(result.get("ok", false)):
		return result
	held_items.remove_at(item_index)
	run_state["held_items"] = held_items
	result["held_items"] = held_items
	if emit_signals:
		grid_changed.emit(run_state.get("grid", []))
		gold_changed.emit(int(run_state.get("gold", 0)))
		held_items_changed.emit(held_items)
		run_changed.emit(run_state)
	return result

func choose_opened_pack_choice(choice_id: String, emit_signals: bool = true) -> Dictionary:
	var shop_state: Dictionary = run_state.get("shop", {})
	var opened_pack: Dictionary = shop_state.get("opened_pack", {})
	if opened_pack.is_empty():
		return {"ok": false, "reason": "no_opened_pack"}
	var choice: Dictionary = ShopRulesLib.find_pack_choice(opened_pack, choice_id)
	if choice.is_empty():
		return {"ok": false, "reason": "missing_choice"}
	var choice_kind: String = str(choice.get("kind", ""))
	if choice_kind == "BLUEPRINT":
		var inventory: Dictionary = run_state.get("inventory", {})
		var building_id: String = str(choice.get("building_id", ""))
		inventory[building_id] = int(inventory.get(building_id, 0)) + 1
		run_state["inventory"] = inventory
		if selected_blueprint_id == "":
			selected_blueprint_id = building_id
	elif choice_kind == "RELIC":
		var owned_relic_ids: Array = run_state.get("owned_relic_ids", [])
		var relic_id: String = str(choice.get("relic_id", ""))
		if not owned_relic_ids.has(relic_id):
			owned_relic_ids.append(relic_id)
		run_state["owned_relic_ids"] = owned_relic_ids
	shop_state["opened_pack"] = {}
	run_state["shop"] = shop_state
	var result: Dictionary = {
		"ok": true,
		"choice": choice,
		"inventory": run_state.get("inventory", {}),
		"owned_relic_ids": run_state.get("owned_relic_ids", []),
	}
	if emit_signals:
		inventory_changed.emit(run_state.get("inventory", {}))
		selected_blueprint_changed.emit(selected_blueprint_id)
		shop_changed.emit(shop_state)
		run_changed.emit(run_state)
	return result

func recycle_blueprint(building_id: String, emit_signals: bool = true) -> Dictionary:
	if run_state.get("phase", "") != "SHOP":
		return {"ok": false, "reason": "not_shop_phase"}
	var shop_state: Dictionary = run_state.get("shop", {})
	if typeof(shop_state.get("opened_pack", {})) == TYPE_DICTIONARY and not shop_state.get("opened_pack", {}).is_empty():
		return {"ok": false, "reason": "unresolved_pack"}
	var inventory: Dictionary = run_state.get("inventory", {})
	if int(inventory.get(building_id, 0)) <= 0:
		return {"ok": false, "reason": "missing_blueprint"}
	var building: Dictionary = ContentDB.building(building_id)
	if building.is_empty():
		return {"ok": false, "reason": "missing_building"}
	var value: int = ShopRulesLib.blueprint_recycle_value(building)
	inventory[building_id] = max(0, int(inventory.get(building_id, 0)) - 1)
	run_state["inventory"] = inventory
	run_state["gold"] = int(run_state.get("gold", 0)) + value
	if selected_blueprint_id == building_id and int(inventory.get(building_id, 0)) <= 0:
		selected_blueprint_id = _first_available_blueprint()
	var result: Dictionary = {
		"ok": true,
		"building_id": building_id,
		"value": value,
		"gold": int(run_state["gold"]),
		"inventory": inventory,
	}
	if emit_signals:
		gold_changed.emit(int(run_state["gold"]))
		inventory_changed.emit(inventory)
		selected_blueprint_changed.emit(selected_blueprint_id)
		shop_changed.emit(shop_state)
		run_changed.emit(run_state)
	return result

func continue_after_shop() -> bool:
	if run_state.get("phase", "") != "SHOP":
		return false
	var shop_state: Dictionary = run_state.get("shop", {})
	if typeof(shop_state.get("opened_pack", {})) == TYPE_DICTIONARY and not shop_state.get("opened_pack", {}).is_empty():
		return false
	run_state["day"] = int(run_state.get("day", 1)) + 1
	var level: Dictionary = run_state.get("level", ContentDB.level_for_day(int(run_state["day"]), false))
	run_state["grid"] = Rules.create_grid(level)
	run_state["phase"] = "PREP"
	run_state["built_this_day"] = 0
	run_state["extra_service_ticks"] = 0
	run_state["flyer_visitors"] = 0
	run_state["shop_refresh_count"] = 0
	run_state["settlement"] = {}
	run_state["service"] = {}
	run_state["shop"] = {}
	run_state["skill_uses"] = int(ContentDB.hero(str(run_state.get("hero_id", "MAYOR"))).get("maxUses", ContentDB.hero(str(run_state.get("hero_id", "MAYOR"))).get("max_uses", 1)))
	selected_blueprint_id = _first_available_blueprint()
	emit_current_run()
	return true

func start_world_run(hero_id: String = "MAYOR", chapter: int = 1, seed: int = 0) -> Dictionary:
	var resolved_seed := seed
	if resolved_seed == 0:
		resolved_seed = int(Time.get_unix_time_from_system()) % 1000000
	RngService.set_world_map_seed(resolved_seed)
	world_map_state = WorldMapGenerationLib.create_world_map(chapter, resolved_seed, hero_id)
	world_map_state["unlocked_building_ids"] = profile.get("unlocked_building_ids", [])
	world_map_changed.emit(world_map_state)
	return world_map_state

func ensure_world_map() -> Dictionary:
	if world_map_state.is_empty():
		start_world_run(str(run_state.get("hero_id", "MAYOR")), 1)
	return world_map_state

func toggle_world_move_mode() -> void:
	ensure_world_map()
	world_map_state["selected_move_mode"] = not bool(world_map_state.get("selected_move_mode", false))
	world_map_changed.emit(world_map_state)

func can_move_world_to(cell_id: String) -> bool:
	var map := ensure_world_map()
	return WorldMapRulesLib.can_move_to(map, WorldMapRulesLib.get_cell_by_id(map, cell_id))

func move_world_to(cell_id: String) -> Dictionary:
	var map := ensure_world_map()
	var cell := WorldMapRulesLib.get_cell_by_id(map, cell_id)
	if not WorldMapRulesLib.can_move_to(map, cell):
		return {"ok": false, "reason": "invalid_target", "cell_id": cell_id}
	world_map_state = WorldMapRulesLib.move_player(map, cell)
	var result := resolve_current_world_tile()
	world_map_changed.emit(world_map_state)
	return result

func resolve_current_world_tile() -> Dictionary:
	var map := ensure_world_map()
	var pos: Dictionary = map.get("player_pos", {})
	var cell := WorldMapRulesLib.get_cell(map, int(pos.get("row", 0)), int(pos.get("col", 0)))
	if cell.is_empty():
		return {"ok": false, "reason": "missing_cell"}
	return resolve_world_tile(str(cell.get("id", "")))

func resolve_world_tile(cell_id: String) -> Dictionary:
	var map := ensure_world_map()
	var cell := WorldMapRulesLib.get_cell_by_id(map, cell_id)
	if cell.is_empty():
		return {"ok": false, "reason": "missing_cell"}
	var type := str(cell.get("type", ""))
	var result := {"ok": true, "cell": cell, "type": type, "action": "none"}
	if WorldMapRulesLib.is_completed(map, cell):
		result["action"] = "already_completed"
		return result
	if type == WorldMapRulesLib.TILE_START:
		world_map_state = WorldMapRulesLib.mark_completed(map, cell, true)
		result["action"] = "start"
	elif type == WorldMapRulesLib.TILE_EMPTY:
		var variant := WorldMapRewardsLib.tile_variant(cell)
		world_map_state = WorldMapRewardsLib.apply_choice_result(map, cell, variant.get("result", {}))
		world_map_state = WorldMapRulesLib.mark_completed(world_map_state, cell, true)
		result["action"] = "empty"
		result["variant"] = variant
	elif type == WorldMapRulesLib.TILE_CHEST:
		var reward := WorldMapRewardsLib.reward_for_tile(cell, map)
		world_map_state = WorldMapRewardsLib.apply_reward(map, cell, reward)
		world_map_state = WorldMapRulesLib.mark_completed(world_map_state, cell, true)
		result["action"] = "chest"
		result["reward"] = reward
	elif type == WorldMapRulesLib.TILE_LOOKOUT:
		world_map_state = WorldMapRulesLib.reveal_lookout(map, cell)
		world_map_state = WorldMapRulesLib.mark_completed(world_map_state, cell, true)
		result["action"] = "lookout"
	elif [WorldMapRulesLib.TILE_EVENT, WorldMapRulesLib.TILE_REST, WorldMapRulesLib.TILE_SHOP].has(type):
		var choice := WorldMapRewardsLib.choice_for_tile(cell, {"map_gold": int(map.get("map_gold", 0))})
		world_map_state["pending_choice"] = choice
		result["action"] = "choice"
		result["choice"] = choice
	elif [WorldMapRulesLib.TILE_NORMAL, WorldMapRulesLib.TILE_ELITE, WorldMapRulesLib.TILE_BOSS].has(type):
		launch_world_encounter(cell)
		result["action"] = "encounter"
	else:
		result["action"] = "blocked"
	world_tile_resolved.emit(result)
	world_map_changed.emit(world_map_state)
	return result

func choose_world_option(option_id: String) -> Dictionary:
	var map := ensure_world_map()
	var choice: Dictionary = map.get("pending_choice", {})
	if choice.is_empty():
		return {"ok": false, "reason": "no_pending_choice"}
	var selected: Dictionary = {}
	for option: Dictionary in choice.get("options", []):
		if str(option.get("id", "")) == option_id:
			selected = option
			break
	if selected.is_empty():
		return {"ok": false, "reason": "missing_option"}
	if bool(selected.get("disabled", false)):
		return {"ok": false, "reason": "disabled", "disabled_reason": selected.get("disabledReason", "")}
	var tile := WorldMapRulesLib.get_cell_by_id(map, str(choice.get("tile_id", "")))
	world_map_state = WorldMapRewardsLib.apply_choice_result(map, tile, selected.get("result", {}))
	world_map_state = WorldMapRulesLib.mark_completed(world_map_state, tile, true)
	world_map_state["pending_choice"] = {}
	if bool(world_map_state.get("restore_skill_pending", false)):
		run_state["skill_uses"] = int(ContentDB.hero(str(run_state.get("hero_id", "MAYOR"))).get("maxUses", ContentDB.hero(str(run_state.get("hero_id", "MAYOR"))).get("max_uses", 1)))
		world_map_state["restore_skill_pending"] = false
	var result := {"ok": true, "option": selected, "world_map": world_map_state}
	world_tile_resolved.emit(result)
	world_map_changed.emit(world_map_state)
	return result

func launch_world_encounter(cell: Dictionary) -> void:
	var map := ensure_world_map()
	world_map_state["active_tile_id"] = str(cell.get("id", ""))
	world_map_changed.emit(world_map_state)
	var hero_id := str(map.get("hero_id", run_state.get("hero_id", "MAYOR")))
	var day := int(cell.get("chapter", map.get("chapter", 1)))
	var base_level := ContentDB.level_for_day(day, false)
	var level := WorldMapRulesLib.compose_encounter_level(base_level, map, cell)
	var owned_relic_ids: Array = run_state.get("owned_relic_ids", [])
	if owned_relic_ids.is_empty():
		var role_relic_id := ContentDB.role_passive_relic_id(hero_id)
		if role_relic_id != "":
			owned_relic_ids = [role_relic_id]
	run_state = {
		"hero_id": hero_id,
		"day": day,
		"gold": ContentDB.starting_gold_for_hero(hero_id),
		"owned_relic_ids": owned_relic_ids,
		"held_items": run_state.get("held_items", []),
		"inventory": _merged_world_inventory(hero_id),
		"grid": Rules.create_grid(level),
		"level": level,
		"phase": "PREP",
		"settlement": {},
		"service": {},
		"shop": {},
		"skill_uses": int(ContentDB.hero(hero_id).get("maxUses", ContentDB.hero(hero_id).get("max_uses", 1))),
		"world_tile_id": str(cell.get("id", "")),
		"world_tile_type": str(cell.get("type", "")),
	}
	selected_blueprint_id = _first_available_blueprint()
	emit_current_run()

func complete_world_encounter(success: bool = true) -> Dictionary:
	var map := ensure_world_map()
	var tile_id := str(map.get("active_tile_id", run_state.get("world_tile_id", "")))
	var cell := WorldMapRulesLib.get_cell_by_id(map, tile_id)
	if cell.is_empty():
		return {"ok": false, "reason": "missing_active_tile"}
	var reward := {}
	if success:
		reward = WorldMapRewardsLib.reward_for_tile(cell, map)
		world_map_state = WorldMapRewardsLib.apply_reward(map, cell, reward)
		world_map_state = WorldMapRulesLib.mark_completed(world_map_state, cell, true)
		if str(cell.get("type", "")) == WorldMapRulesLib.TILE_BOSS:
			_advance_world_chapter()
	else:
		world_map_state = WorldMapRulesLib.mark_completed(map, cell, false)
	if not bool(world_map_state.get("finished", false)):
		world_map_state["active_tile_id"] = ""
	var result := {"ok": true, "success": success, "tile": cell, "reward": reward, "world_map": world_map_state}
	world_tile_resolved.emit(result)
	world_map_changed.emit(world_map_state)
	return result

func finish_world_run(status: String = "VICTORY") -> void:
	ensure_world_map()
	world_map_state["finished"] = true
	world_map_state["finish_status"] = status
	run_state["phase"] = "FINISHED"
	run_state["finish_status"] = status
	world_map_changed.emit(world_map_state)
	run_changed.emit(run_state)

func finish_run(status: String, settlement_override: Dictionary = {}) -> void:
	if run_state.is_empty():
		return
	run_state["phase"] = "FINISHED"
	run_state["finish_status"] = status
	if not settlement_override.is_empty():
		run_state["settlement"] = settlement_override
	elif run_state.get("settlement", {}).is_empty():
		run_state["settlement"] = {
			"day": int(run_state.get("day", 1)),
			"success": status == "VICTORY",
			"final_gold": int(run_state.get("gold", 0)),
			"target": get_current_quota(),
			"income": 0,
			"visitors_served": 0,
			"meta_reward": 0,
		}
	run_changed.emit(run_state)

func building_unlock_cost(building_id: String) -> int:
	return MetaProgressLib.building_unlock_cost(ContentDB.building(building_id))

func relic_unlock_cost(relic_id: String) -> int:
	return MetaProgressLib.relic_unlock_cost(relic_id)

func unlock_building(building_id: String) -> Dictionary:
	var building: Dictionary = ContentDB.building(building_id)
	if building.is_empty():
		return {"ok": false, "reason": "missing_building"}
	var unlocked: Array = profile.get("unlocked_building_ids", [])
	if unlocked.has(building_id):
		return {"ok": false, "reason": "already_unlocked"}
	var cost: int = MetaProgressLib.building_unlock_cost(building)
	if int(profile.get("meta_currency", 0)) < cost:
		return {"ok": false, "reason": "not_enough_meta", "cost": cost}
	profile["meta_currency"] = int(profile.get("meta_currency", 0)) - cost
	unlocked.append(building_id)
	profile["unlocked_building_ids"] = unlocked
	SaveService.save_data = profile
	SaveService.save_now()
	save_changed.emit(profile)
	return {"ok": true, "type": "building", "id": building_id, "cost": cost, "profile": profile}

func unlock_relic(relic_id: String) -> Dictionary:
	var relic: Dictionary = ContentDB.relic(relic_id)
	if relic.is_empty() or bool(relic.get("isRoleRelic", relic.get("is_role_relic", false))):
		return {"ok": false, "reason": "missing_relic"}
	var unlocked: Array = profile.get("unlocked_relic_ids", [])
	if unlocked.has(relic_id):
		return {"ok": false, "reason": "already_unlocked"}
	var cost: int = MetaProgressLib.relic_unlock_cost(relic_id)
	if int(profile.get("meta_currency", 0)) < cost:
		return {"ok": false, "reason": "not_enough_meta", "cost": cost}
	profile["meta_currency"] = int(profile.get("meta_currency", 0)) - cost
	unlocked.append(relic_id)
	profile["unlocked_relic_ids"] = unlocked
	SaveService.save_data = profile
	SaveService.save_now()
	save_changed.emit(profile)
	return {"ok": true, "type": "relic", "id": relic_id, "cost": cost, "profile": profile}

func unlock_all_meta() -> void:
	profile["unlocked_building_ids"] = MetaProgressLib.all_unlockable_building_ids()
	profile["unlocked_relic_ids"] = MetaProgressLib.all_unlockable_relic_ids()
	SaveService.save_data = profile
	SaveService.save_now()
	save_changed.emit(profile)

func reset_meta_unlocks() -> void:
	profile["unlocked_building_ids"] = MetaProgressLib.default_unlocked_building_ids()
	profile["unlocked_relic_ids"] = MetaProgressLib.default_unlocked_relic_ids()
	SaveService.save_data = profile
	SaveService.save_now()
	save_changed.emit(profile)

func update_menu_settings(patch: Dictionary) -> void:
	var settings: Dictionary = profile.get("menu_settings", {}).duplicate(true)
	for key: Variant in patch.keys():
		settings[str(key)] = patch[key]
	profile["menu_settings"] = settings
	SaveService.save_data = profile
	SaveService.save_now()
	_apply_menu_settings(settings)
	settings_changed.emit(settings)
	save_changed.emit(profile)

func update_tutorial_state(patch: Dictionary) -> void:
	var tutorial: Dictionary = profile.get("tutorial", {}).duplicate(true)
	for key: Variant in patch.keys():
		tutorial[str(key)] = patch[key]
	profile["tutorial"] = tutorial
	SaveService.save_data = profile
	SaveService.save_now()
	tutorial_changed.emit(tutorial)
	save_changed.emit(profile)

func reset_tutorial() -> void:
	update_tutorial_state({
		"first_run_completed": false,
		"current_step_id": "",
	})

func apply_current_menu_settings() -> void:
	_apply_menu_settings(profile.get("menu_settings", {}))

func _apply_menu_settings(settings: Dictionary) -> void:
	AudioService.set_music_volume(float(settings.get("music_volume", 1.0)))
	AudioService.set_sfx_volume(float(settings.get("sfx_volume", 1.0)))

func _has_next_campaign_day() -> bool:
	return not Rules.is_campaign_complete_after_day(int(run_state.get("day", 1)), false)

func _advance_world_chapter() -> void:
	var current := int(world_map_state.get("chapter", 1))
	var max_chapters := int(ContentDB.world_map_constants().get("chapters", 3))
	if current >= max_chapters:
		finish_world_run("VICTORY")
		return
	var hero_id := str(world_map_state.get("hero_id", run_state.get("hero_id", "MAYOR")))
	var seed := int(world_map_state.get("seed", 1)) + 101
	world_map_state = WorldMapGenerationLib.create_world_map(current + 1, seed, hero_id)
	world_map_state["unlocked_building_ids"] = profile.get("unlocked_building_ids", [])

func _merged_world_inventory(hero_id: String) -> Dictionary:
	var inventory := ContentDB.hero_starting_blueprints(hero_id)
	for building_id in world_map_state.get("reward_blueprints", {}).keys():
		inventory[str(building_id)] = int(inventory.get(str(building_id), 0)) + int(world_map_state.get("reward_blueprints", {}).get(building_id, 0))
	return inventory

func _first_available_blueprint() -> String:
	var inventory: Dictionary = run_state.get("inventory", {})
	for id: Variant in inventory.keys():
		if int(inventory[id]) > 0:
			return str(id)
	return ""

func _apply_on_build_effects(building: Dictionary) -> void:
	for effect in building.get("on_build_effects", []):
		if effect.get("type", "") == "GAIN_GOLD":
			var amount: int = int(effect.get("amount", 0))
			if run_state.get("owned_relic_ids", []).has("INSTANT_REBATE"):
				amount = int(floor(float(amount) * 1.3))
			if run_state.get("owned_relic_ids", []).has("BAD_NEIGHBOR_TAX") and bool(building.get("no_demolish", false)):
				amount += 20
			run_state["gold"] = int(run_state.get("gold", 0)) + amount

func _adjusted_build_cost(building: Dictionary) -> int:
	var cost: int = int(building.get("cost", 0))
	return max(1, cost - RelicEffectsLib.build_cost_discount(building, run_state))

func _demolition_gold_delta(check: Dictionary, grid: Array) -> int:
	var origin_idx: int = int(check.get("origin_idx", -1))
	if origin_idx < 0 or origin_idx >= grid.size():
		return -5
	var origin_cell: Variant = grid[origin_idx]
	if typeof(origin_cell) != TYPE_DICTIONARY:
		return -5
	var building_id: String = str(check.get("building_id", origin_cell.get("id", "")))
	var building: Dictionary = ContentDB.building(building_id)
	if run_state.get("owned_relic_ids", []).has("ROLE_ARCHITECT_REUSE"):
		return int(origin_cell.get("buildCost", building.get("cost", 0)))
	return -5

func _apply_consumable_effect(item_id: String, target_cell_idx: int) -> Dictionary:
	if item_id == "WALLET":
		run_state["gold"] = int(run_state.get("gold", 0)) + 30
		return {"ok": true, "item_id": item_id, "gold": int(run_state["gold"])}
	if item_id == "CLOCK":
		run_state["extra_service_ticks"] = int(run_state.get("extra_service_ticks", 0)) + 6
		return {"ok": true, "item_id": item_id, "extra_service_ticks": int(run_state["extra_service_ticks"])}
	if item_id == "STAMP":
		var grid: Array = run_state.get("grid", [])
		if target_cell_idx < 0 or target_cell_idx >= grid.size() or typeof(grid[target_cell_idx]) != TYPE_DICTIONARY:
			return {"ok": false, "reason": "invalid_target"}
		var origin_idx: int = Rules.building_origin_index(target_cell_idx, grid)
		if origin_idx < 0:
			return {"ok": false, "reason": "invalid_target"}
		var cell: Variant = grid[origin_idx]
		if typeof(cell) != TYPE_DICTIONARY:
			return {"ok": false, "reason": "invalid_target"}
		cell["itemBonus"] = int(cell.get("itemBonus", 0)) + 15
		grid[origin_idx] = cell
		run_state["grid"] = grid
		return {"ok": true, "item_id": item_id, "target_cell_idx": origin_idx, "item_bonus": int(cell.get("itemBonus", 0))}
	if item_id == "FLYER":
		run_state["flyer_visitors"] = int(run_state.get("flyer_visitors", 0)) + 3
		return {"ok": true, "item_id": item_id, "flyer_visitors": int(run_state["flyer_visitors"])}
	return {"ok": false, "reason": "unsupported_item"}
