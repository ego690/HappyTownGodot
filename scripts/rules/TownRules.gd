class_name TownRules
extends RefCounted

const GeometryLib := preload("res://scripts/logic/Geometry.gd")
const CellStateLib := preload("res://scripts/logic/CellState.gd")
const CustomerEngineLib := preload("res://scripts/game/CustomerEngine.gd")

static func create_grid(level: Dictionary) -> Array:
	var total_cells: int = GeometryLib.total_cells()
	var grid: Array = []
	var buildable: Array = level_buildable_cells(level)
	var initial: Array = level_initial_cells(level)
	if buildable.is_empty():
		buildable = range(total_cells)
	var buildable_lookup: Dictionary = {}
	var initial_lookup: Dictionary = {}
	for cell_idx: Variant in buildable:
		buildable_lookup[int(cell_idx)] = true
	for cell_idx: Variant in initial:
		initial_lookup[int(cell_idx)] = true
	for idx in range(total_cells):
		if not buildable_lookup.has(idx):
			grid.append("VOID")
		elif initial_lookup.has(idx):
			grid.append(null)
		else:
			grid.append("LOCKED")
	return grid

static func level_initial_cells(level: Dictionary) -> Array:
	var initial: Array = level.get("initialCells", level.get("initial_cells", []))
	if initial.is_empty():
		return [9, 10, 11, 16, 17, 18, 23, 24, 25]
	return initial

static func level_buildable_cells(level: Dictionary) -> Array:
	return level.get("buildableCells", level.get("buildable_cells", []))

static func is_campaign_complete_after_day(day: int, endless_mode: bool = false) -> bool:
	return not endless_mode and day >= int(ContentDB.constants.get("campaign_level_count", ContentDB.level_count()))

static func calculate_prosperity_settlement(day: int, final_gold: int, target: int) -> Dictionary:
	var surplus: int = max(0, final_gold - target)
	var base_reward: int = 25
	var surplus_reward: int = int(floor(sqrt(float(surplus + 1)) * 2.5))
	var parts: Array[Dictionary] = [
		{
			"id": "BASE",
			"label": "Target clear",
			"value": base_reward,
		},
		{
			"id": "SURPLUS",
			"label": "Surplus revenue",
			"value": surplus_reward,
			"note": "Surplus %dG" % surplus,
		},
	]
	return {
		"day": day,
		"final_gold": final_gold,
		"target": target,
		"surplus": surplus,
		"parts": parts,
		"total": base_reward + surplus_reward,
	}

static func get_expansion_cost(grid: Array, level: Dictionary) -> int:
	var initial: Array = level_initial_cells(level)
	var unlocked_count: int = 0
	for cell: Variant in grid:
		if not CellStateLib.is_locked(cell) and not CellStateLib.is_void(cell):
			unlocked_count += 1
	var opened_extra: int = max(0, unlocked_count - initial.size())
	var discount: float = float(level.get("expansionDiscount", level.get("expansion_discount", 1.0)))
	return int(floor(float(100 + opened_extra * 40) * discount))

static func is_cell_expandable(cell_idx: int, grid: Array) -> bool:
	if cell_idx < 0 or cell_idx >= grid.size() or not CellStateLib.is_locked(grid[cell_idx]):
		return false
	for adjacent_idx: int in GeometryLib.nearby_cell_indices(cell_idx, false):
		if adjacent_idx >= grid.size():
			continue
		var adjacent: Variant = grid[adjacent_idx]
		if not CellStateLib.is_locked(adjacent) and not CellStateLib.is_void(adjacent):
			return true
	return false

static func is_grid_fully_unlocked(grid: Array) -> bool:
	for cell: Variant in grid:
		if CellStateLib.is_locked(cell):
			return false
	return true

static func footprint_cells(building: Dictionary, origin_idx: int) -> Array[int]:
	var cells: Array[int] = []
	if not GeometryLib.in_bounds(origin_idx):
		return []
	var origin: Vector2i = GeometryLib.row_col(origin_idx)
	var footprint: Array = building.get("footprint", [[0, 0]])
	if footprint.is_empty():
		footprint = [[0, 0]]
	for offset: Variant in footprint:
		if typeof(offset) != TYPE_ARRAY or offset.size() < 2:
			return []
		var idx: int = GeometryLib.cell_index(origin.x + int(offset[0]), origin.y + int(offset[1]))
		if idx < 0:
			return []
		cells.append(idx)
	return cells

static func can_place_building_at(building: Dictionary, origin_idx: int, grid: Array) -> bool:
	var cells: Array[int] = footprint_cells(building, origin_idx)
	if cells.is_empty():
		return false
	for cell_idx: int in cells:
		if cell_idx < 0 or cell_idx >= grid.size() or not CellStateLib.is_empty(grid[cell_idx]):
			return false
	return true

static func place_building_on_grid(building_id: String, origin_idx: int, grid: Array, build_cost: int = -1) -> bool:
	var building: Dictionary = ContentDB.building(building_id)
	if not can_place_building_at(building, origin_idx, grid):
		return false
	var cells: Array[int] = footprint_cells(building, origin_idx)
	grid[origin_idx] = {
		"id": building_id,
		"uses": 0,
		"buildCost": build_cost if build_cost >= 0 else int(building.get("cost", 0)),
		"footprintOrigin": origin_idx,
		"footprintCells": cells,
	}
	for cell_idx: int in cells:
		if cell_idx == origin_idx:
			continue
		grid[cell_idx] = {
			"id": building_id,
			"isFootprintPart": true,
			"footprintOrigin": origin_idx,
		}
	return true

static func building_origin_index(cell_idx: int, grid: Array) -> int:
	if cell_idx < 0 or cell_idx >= grid.size():
		return -1
	var cell: Variant = grid[cell_idx]
	if not CellStateLib.is_built(cell):
		return -1
	var origin_idx: int = CellStateLib.building_origin(cell, cell_idx)
	if origin_idx < 0 or origin_idx >= grid.size():
		return -1
	return origin_idx

static func occupied_cells_for_origin(origin_idx: int, grid: Array) -> Array[int]:
	var cells: Array[int] = []
	if origin_idx < 0 or origin_idx >= grid.size():
		return cells
	var origin_cell: Variant = grid[origin_idx]
	if not CellStateLib.is_built(origin_cell):
		return cells
	for idx in range(grid.size()):
		var cell: Variant = grid[idx]
		if idx == origin_idx:
			cells.append(idx)
		elif CellStateLib.is_built(cell) and CellStateLib.building_origin(cell, -1) == origin_idx:
			cells.append(idx)
	return cells

static func can_demolish_cell(cell_idx: int, grid: Array) -> Dictionary:
	var origin_idx: int = building_origin_index(cell_idx, grid)
	if origin_idx < 0:
		return {"ok": false, "reason": "empty_or_invalid_cell", "origin_idx": origin_idx}
	var origin_cell: Variant = grid[origin_idx]
	if not CellStateLib.is_built(origin_cell):
		return {"ok": false, "reason": "missing_origin", "origin_idx": origin_idx}
	var building_id: String = str(origin_cell.get("id", ""))
	var building: Dictionary = ContentDB.building(building_id)
	if building.is_empty():
		return {"ok": false, "reason": "missing_building", "origin_idx": origin_idx, "building_id": building_id}
	if bool(building.get("no_demolish", false)):
		return {"ok": false, "reason": "no_demolish", "origin_idx": origin_idx, "building_id": building_id}
	return {
		"ok": true,
		"origin_idx": origin_idx,
		"building_id": building_id,
		"cleared_cells": occupied_cells_for_origin(origin_idx, grid),
	}

static func demolish_building_at(cell_idx: int, grid: Array) -> Dictionary:
	var check: Dictionary = can_demolish_cell(cell_idx, grid)
	if not bool(check.get("ok", false)):
		check["demolished"] = false
		return check
	var origin_idx: int = int(check.get("origin_idx", -1))
	var building_id: String = str(check.get("building_id", ""))
	var building: Dictionary = ContentDB.building(building_id)
	var cleared_cells: Array = check.get("cleared_cells", [])
	for cleared_idx: Variant in cleared_cells:
		var idx: int = int(cleared_idx)
		if idx >= 0 and idx < grid.size():
			grid[idx] = null
	var affected_cells: Array[int] = []
	affected_cells.append_array(apply_on_demolish_buff_effects(origin_idx, building, grid))
	affected_cells.append_array(apply_nearby_demolition_listeners(origin_idx, grid))
	return {
		"ok": true,
		"demolished": true,
		"origin_idx": origin_idx,
		"building_id": building_id,
		"cleared_cells": cleared_cells,
		"affected_cells": unique_ints(affected_cells),
	}

static func apply_on_demolish_buff_effects(origin_idx: int, building: Dictionary, grid: Array) -> Array[int]:
	var affected: Array[int] = []
	for effect: Dictionary in draft_effects_for_building(building):
		if str(effect.get("type", "")) != "ON_DEMOLISH_BUFF_RANGE":
			continue
		var amount: int = int(effect.get("amount", 0))
		var mode: String = str(effect.get("range", "AROUND"))
		for target_idx in range(grid.size()):
			var target_cell: Variant = grid[target_idx]
			if not CellStateLib.is_operational(target_cell):
				continue
			if not is_in_effect_range(origin_idx, target_idx, mode):
				continue
			target_cell["incomeDelta"] = int(target_cell.get("incomeDelta", 0)) + amount
			grid[target_idx] = target_cell
			affected.append(target_idx)
	return affected

static func apply_nearby_demolition_listeners(origin_idx: int, grid: Array) -> Array[int]:
	var affected: Array[int] = []
	for idx in range(grid.size()):
		var cell: Variant = grid[idx]
		if not CellStateLib.is_operational(cell):
			continue
		var building: Dictionary = ContentDB.building(str(cell.get("id", "")))
		for effect: Dictionary in draft_effects_for_building(building):
			if str(effect.get("type", "")) != "LISTEN_NEARBY_DEMOLISH_SELF_INCOME":
				continue
			if not is_in_effect_range(idx, origin_idx, str(effect.get("range", "AROUND"))):
				continue
			cell["nearbyDemolitions"] = int(cell.get("nearbyDemolitions", 0)) + 1
			grid[idx] = cell
			affected.append(idx)
	return affected

static func draft_effects_for_building(building: Dictionary) -> Array:
	var effects: Array = building.get("draft_effects", building.get("effects", []))
	if effects.is_empty():
		var formula: Dictionary = building.get("income_formula", {})
		effects = formula.get("effects", [])
	return effects

static func unique_ints(values: Array[int]) -> Array[int]:
	var seen: Dictionary = {}
	var result: Array[int] = []
	for value: int in values:
		if seen.has(value):
			continue
		seen[value] = true
		result.append(value)
	return result

static func resolve_tick_effects(run_state: Dictionary, clock_tick: int) -> Dictionary:
	var result: Dictionary = {
		"blueprint_income_delta": {},
	}
	var inventory: Dictionary = run_state.get("inventory", {})
	for building_id: Variant in inventory.keys():
		if int(inventory.get(building_id, 0)) <= 0:
			continue
		var building: Dictionary = ContentDB.building(str(building_id))
		var formula: Dictionary = building.get("income_formula", {})
		if str(formula.get("type", "")) != "draft_effects":
			continue
		for effect: Dictionary in formula.get("effects", []):
			if str(effect.get("type", "")) != "HAND_HELD_INCOME_GROWTH":
				continue
			var interval: int = int(effect.get("interval", 0))
			if interval <= 0 or clock_tick % interval != 0:
				continue
			var deltas: Dictionary = result["blueprint_income_delta"]
			var id: String = str(building_id)
			deltas[id] = int(deltas.get(id, 0)) + int(effect.get("amount", 0))
	return result

static func resolve_service_tick_effects(run_state: Dictionary) -> Dictionary:
	var total_ticks: int = service_total_ticks(run_state)
	var result: Dictionary = {
		"blueprint_income_delta": {},
	}
	for clock_tick in range(1, total_ticks + 1):
		var patch: Dictionary = resolve_tick_effects(run_state, clock_tick)
		for building_id: Variant in patch.get("blueprint_income_delta", {}).keys():
			var deltas: Dictionary = result["blueprint_income_delta"]
			var id: String = str(building_id)
			deltas[id] = int(deltas.get(id, 0)) + int(patch["blueprint_income_delta"][building_id])
	return result

static func create_service_plan(run_state: Dictionary) -> Dictionary:
	var grid: Array = run_state.get("grid", []).duplicate(true)
	var total_ticks: int = service_total_ticks(run_state)
	var income_total: int = 0
	var visitors_served: int = 0
	var day_consume_count: int = 0
	var events: Array = []
	var visitors: Array = []
	for idx in range(grid.size()):
		var cell: Variant = grid[idx]
		if not CellStateLib.is_operational(cell):
			continue
		var building: Dictionary = ContentDB.building(str(cell.get("id", "")))
		var tick_rate: int = optional_int(building.get("tick_rate", building.get("tickRate", 0)), 0)
		if tick_rate <= 0:
			continue
		var spawn_multiplier: float = get_building_spawn_rate_multiplier(idx, grid, run_state)
		var visits: int = max(1, int(floor(float(total_ticks) * spawn_multiplier / float(tick_rate))))
		var income_result: Dictionary = calculate_cell_income(idx, grid, run_state)
		var income: int = int(income_result.get("final", 0))
		var cell_income: int = visits * income
		cell["uses"] = int(cell.get("uses", 0)) + visits
		cell["spawnCount"] = int(cell.get("spawnCount", cell.get("spawn_count", 0))) + visits
		grid[idx] = cell
		income_total += cell_income
		visitors_served += visits
		day_consume_count += visits
		var visit_start: int = visitors.size()
		append_visitors_for_event(visitors, idx, str(cell.get("id", "")), visits, income, int(income_result.get("base", 0)), int(income_result.get("bonus", 0)), total_ticks)
		events.append({
			"cell_idx": idx,
			"building_id": str(cell.get("id", "")),
			"visits": visits,
			"income": cell_income,
			"income_per_visit": income,
			"base_income": int(income_result.get("base", 0)),
			"bonus_income": int(income_result.get("bonus", 0)),
			"visitor_start": visit_start,
			"visitor_count": visits,
		})
		var chain_count: int = chain_visit_count(building, visits, run_state)
		if chain_count > 0:
			var chain_targets: Array[int] = chain_targets_for_cell(idx, grid)
			for chain_idx in range(chain_count):
				if chain_targets.is_empty():
					break
				var target_idx: int = chain_targets[chain_idx % chain_targets.size()]
				var target_cell: Variant = grid[target_idx]
				var chain_income_result: Dictionary = calculate_cell_income(target_idx, grid, run_state)
				var chain_income: int = int(chain_income_result.get("final", 0))
				target_cell["uses"] = int(target_cell.get("uses", 0)) + 1
				target_cell["spawnCount"] = int(target_cell.get("spawnCount", target_cell.get("spawn_count", 0))) + 1
				grid[target_idx] = target_cell
				income_total += chain_income
				visitors_served += 1
				day_consume_count += 1
				var chain_start: int = visitors.size()
				append_visitors_for_event(visitors, target_idx, str(target_cell.get("id", "")), 1, chain_income, int(chain_income_result.get("base", 0)), int(chain_income_result.get("bonus", 0)), total_ticks, "CHAIN")
				events.append({
					"cell_idx": target_idx,
					"building_id": str(target_cell.get("id", "")),
					"visits": 1,
					"income": chain_income,
					"income_per_visit": chain_income,
					"base_income": int(chain_income_result.get("base", 0)),
					"bonus_income": int(chain_income_result.get("bonus", 0)),
					"source": "CHAIN",
					"from_cell_idx": idx,
					"visitor_start": chain_start,
					"visitor_count": 1,
				})
	var flyer_visitors: int = int(run_state.get("flyer_visitors", 0))
	if flyer_visitors > 0:
		var serving_indices: Array[int] = []
		for idx in range(grid.size()):
			var cell: Variant = grid[idx]
			if not CellStateLib.is_operational(cell):
				continue
			var building: Dictionary = ContentDB.building(str(cell.get("id", "")))
			if optional_int(building.get("tick_rate", building.get("tickRate", 0)), 0) > 0:
				serving_indices.append(idx)
		for visitor_idx in range(flyer_visitors):
			if serving_indices.is_empty():
				break
			var target_idx: int = serving_indices[visitor_idx % serving_indices.size()]
			var target_cell: Variant = grid[target_idx]
			var income_result: Dictionary = calculate_cell_income(target_idx, grid, run_state)
			var income: int = int(income_result.get("final", 0))
			target_cell["uses"] = int(target_cell.get("uses", 0)) + 1
			target_cell["spawnCount"] = int(target_cell.get("spawnCount", target_cell.get("spawn_count", 0))) + 1
			grid[target_idx] = target_cell
			income_total += income
			visitors_served += 1
			day_consume_count += 1
			var visit_start: int = visitors.size()
			append_visitors_for_event(visitors, target_idx, str(target_cell.get("id", "")), 1, income, int(income_result.get("base", 0)), int(income_result.get("bonus", 0)), total_ticks, "FLYER")
			events.append({
				"cell_idx": target_idx,
				"building_id": str(target_cell.get("id", "")),
				"visits": 1,
				"income": income,
				"income_per_visit": income,
				"base_income": int(income_result.get("base", 0)),
				"bonus_income": int(income_result.get("bonus", 0)),
				"source": "FLYER",
				"visitor_start": visit_start,
				"visitor_count": 1,
			})
	return {
		"elapsed": 0.0,
		"duration": 1.6,
		"progress": 0.0,
		"total_ticks": total_ticks,
		"grid_after": grid,
		"income_total": income_total,
		"visitors_served": visitors_served,
		"day_consume_count": day_consume_count,
		"events": events,
		"visitors": visitors,
	}

static func service_total_ticks(run_state: Dictionary) -> int:
	var level: Dictionary = ContentDB.level_for_day(int(run_state.get("day", 1)), false)
	var total_ticks: int = ContentDB.level_ticks(level)
	var owned_relic_ids: Array = run_state.get("owned_relic_ids", [])
	if owned_relic_ids.has("LONG_DAY"):
		total_ticks += 8
	if owned_relic_ids.has("FLIP_DESK_CALENDAR"):
		total_ticks += 6
	total_ticks += int(run_state.get("extra_service_ticks", 0))
	return max(1, total_ticks)

static func append_visitors_for_event(visitors: Array, cell_idx: int, building_id: String, visits: int, income: int, base_income: int, bonus_income: int, total_ticks: int, source: String = "BUILDING") -> void:
	var safe_ticks: int = max(1, total_ticks)
	var board_rect: Rect2 = _service_board_rect()
	var cell_rect: Rect2 = _service_cell_rect(cell_idx, board_rect)
	for visit_idx in range(visits):
		var ordinal: int = visitors.size()
		var service_tick: int = 1 + int(floor(float(visit_idx) * float(safe_ticks) / float(max(1, visits))))
		var spread_offset: float = float((ordinal % 5) - 2) * 0.01
		var start_time: float = clamp(float(service_tick - 1) / float(safe_ticks) + spread_offset, 0.0, 0.94)
		var walk_duration: float = 0.14 + float(ordinal % 4) * 0.018
		var dwell_duration: float = 0.08
		var arrival_time: float = min(0.97, start_time + walk_duration)
		var leave_time: float = min(1.0, arrival_time + dwell_duration)
		var customer: Dictionary = CustomerEngineLib.create_customer(cell_idx, cell_rect, board_rect, ordinal, {
			"id": "v_%d" % ordinal,
		})
		customer.merge({
			"visitor_id": "v_%d" % ordinal,
			"cell_idx": cell_idx,
			"building_id": building_id,
			"income": income,
			"base_income": base_income,
			"bonus_income": bonus_income,
			"service_tick": service_tick,
			"start_time": start_time,
			"arrival_time": arrival_time,
			"leave_time": leave_time,
			"lane": ordinal % 5,
			"source": source,
		}, true)
		visitors.append(customer)

static func chain_visit_count(building: Dictionary, visits: int, run_state: Dictionary) -> int:
	var chance: float = float(building.get("extra_consume_chance", building.get("extraConsumeChance", 0.0)))
	if run_state.get("owned_relic_ids", []).has("ROLE_PROMOTER_CHAIN"):
		chance += 0.1
	if chance <= 0.0 or visits <= 0:
		return 0
	return int(floor(float(visits) * clampf(chance, 0.0, 1.0)))

static func chain_targets_for_cell(source_idx: int, grid: Array) -> Array[int]:
	var targets: Array[int] = []
	for adjacent_idx: int in GeometryLib.nearby_cell_indices(source_idx, false):
		if adjacent_idx < 0 or adjacent_idx >= grid.size():
			continue
		var cell: Variant = grid[adjacent_idx]
		if not CellStateLib.is_operational(cell):
			continue
		var building: Dictionary = ContentDB.building(str(cell.get("id", "")))
		if optional_int(building.get("tick_rate", building.get("tickRate", 0)), 0) > 0:
			targets.append(adjacent_idx)
	if targets.is_empty():
		for idx in range(grid.size()):
			if idx == source_idx:
				continue
			var cell: Variant = grid[idx]
			if not CellStateLib.is_operational(cell):
				continue
			var building: Dictionary = ContentDB.building(str(cell.get("id", "")))
			if optional_int(building.get("tick_rate", building.get("tickRate", 0)), 0) > 0:
				targets.append(idx)
	return targets

static func _service_board_rect() -> Rect2:
	var rows: int = max(1, int(ContentDB.constants.get("grid_rows", 5)))
	var cols: int = max(1, int(ContentDB.constants.get("grid_cols", 7)))
	var cell_size: float = float(ContentDB.constants.get("cell_size", 80))
	var cell_gap: float = float(ContentDB.constants.get("cell_gap", 8))
	var size := Vector2(
		float(cols) * cell_size + float(cols - 1) * cell_gap,
		float(rows) * cell_size + float(rows - 1) * cell_gap
	)
	return Rect2(Vector2.ZERO, size)

static func _service_cell_rect(cell_idx: int, board_rect: Rect2) -> Rect2:
	var rows: int = max(1, int(ContentDB.constants.get("grid_rows", 5)))
	var cols: int = max(1, int(ContentDB.constants.get("grid_cols", 7)))
	var cell_gap: float = float(ContentDB.constants.get("cell_gap", 8))
	var cell_size: float = min(
		(board_rect.size.x - cell_gap * float(cols - 1)) / float(cols),
		(board_rect.size.y - cell_gap * float(rows - 1)) / float(rows)
	)
	return GeometryLib.cell_rect(cell_idx, board_rect.position, cell_size, cell_gap)

static func calculate_cell_income(cell_idx: int, grid: Array, run_state: Dictionary = {}) -> Dictionary:
	var cell: Variant = grid[cell_idx]
	if not CellStateLib.is_operational(cell):
		return {"base": 0, "bonus": 0, "final": 0}
	if is_cell_temporarily_disabled(cell, run_state):
		return {"base": 0, "bonus": 0, "final": 0}
	var building: Dictionary = ContentDB.building(str(cell.get("id", "")))
	var level: Dictionary = level_for_run_state(run_state)
	var base: int = max(0, calculate_base_income(cell_idx, grid, building, run_state))
	var bonus: int = 0
	for source_idx in range(grid.size()):
		if source_idx == cell_idx:
			continue
		var source_cell: Variant = grid[source_idx]
		if not CellStateLib.is_operational(source_cell):
			continue
		var source_building: Dictionary = ContentDB.building(str(source_cell.get("id", "")))
		for aura: Dictionary in income_auras_for_building(source_building):
			var target_tags: Variant = aura.get("targetTags", aura.get("target_tags", []))
			if is_in_effect_range(source_idx, cell_idx, str(aura.get("mode", "AROUND"))) and building_matches_tags(building, target_tags):
				bonus += int(aura.get("flat", 0))
	var final_value: int = max(0, base + bonus)
	final_value = int(floor(float(final_value) * income_multiplier_for_cell(cell_idx, grid, run_state, building, level)))
	final_value = int(floor(float(final_value) * combo_multiplier(int(run_state.get("combo", 1)), run_state.get("owned_relic_ids", []))))
	if cell_idx == int(run_state.get("day_buff_index", run_state.get("dayBuffIndex", -1))):
		final_value *= 2
	final_value = int(floor(float(final_value) * float(level.get("incomeModifier", level.get("income_modifier", 1.0)))))
	for effect: Dictionary in doom_line_effects_for_cell(cell_idx, level):
		final_value = int(floor(float(final_value) * float(effect.get("incomeMultiplier", effect.get("income_multiplier", 0.5)))))
	return {
		"base": base,
		"bonus": bonus,
		"final": max(0, final_value),
	}

static func income_multiplier_for_cell(cell_idx: int, grid: Array, run_state: Dictionary, target_building: Dictionary, level: Dictionary = {}) -> float:
	var multiplier: float = 1.0
	if level.is_empty():
		level = level_for_run_state(run_state)
	multiplier *= _level_income_multiplier(target_building, level)
	for source_idx in range(grid.size()):
		if source_idx == cell_idx:
			continue
		var source_cell: Variant = grid[source_idx]
		if not CellStateLib.is_operational(source_cell):
			continue
		var source_building: Dictionary = ContentDB.building(str(source_cell.get("id", "")))
		for aura: Dictionary in income_auras_for_building(source_building):
			if not aura.has("multiplier"):
				continue
			if not is_in_effect_range(source_idx, cell_idx, str(aura.get("mode", "AROUND"))):
				continue
			if not building_matches_tags(target_building, aura.get("targetTags", aura.get("target_tags", []))):
				continue
			multiplier *= float(aura.get("multiplier", 1.0))
	if run_state.get("owned_relic_ids", []).has("GLOBAL_INC"):
		multiplier *= 1.2
	return multiplier

static func combo_multiplier(combo: int, owned_relic_ids: Array) -> float:
	if combo <= 1:
		return 1.0
	var base: float = 1.65 if owned_relic_ids.has("CHAIN_COUPON") else 1.5
	return pow(base, combo - 1)

static func level_for_run_state(run_state: Dictionary) -> Dictionary:
	var level: Variant = run_state.get("level", {})
	if typeof(level) == TYPE_DICTIONARY and not level.is_empty():
		return level
	return ContentDB.level_for_day(int(run_state.get("day", 1)), false)

static func is_cell_temporarily_disabled(cell: Variant, run_state: Dictionary) -> bool:
	if not CellStateLib.is_built(cell):
		return false
	if int(cell.get("fireHp", cell.get("fire_hp", 0))) > 0:
		return true
	return int(cell.get("disabledUntilTick", cell.get("disabled_until_tick", -1))) > int(run_state.get("clock_tick", run_state.get("clockTick", 0)))

static func doom_line_effects_for_cell(cell_idx: int, level: Dictionary) -> Array[Dictionary]:
	var effects: Array = level.get("scenarioEffects", level.get("scenario_effects", []))
	if effects.is_empty() and typeof(level.get("scenarioEffect", level.get("scenario_effect", null))) == TYPE_DICTIONARY:
		effects = [level.get("scenarioEffect", level.get("scenario_effect", {}))]
	var result: Array[Dictionary] = []
	for effect: Dictionary in effects:
		if str(effect.get("type", "")) != "DOOM_LINE":
			continue
		if is_cell_on_doom_line(cell_idx, effect):
			result.append(effect)
	return result

static func is_cell_on_doom_line(cell_idx: int, effect: Dictionary) -> bool:
	var coords: Vector2i = GeometryLib.row_col(cell_idx)
	var orientation: String = str(effect.get("orientation", "row"))
	var index: int = int(effect.get("index", -1))
	return coords.x == index if orientation == "row" else coords.y == index

static func _level_income_multiplier(building: Dictionary, level: Dictionary) -> float:
	var multiplier: float = 1.0
	var tag_modifiers: Dictionary = level.get("tagIncomeModifiers", level.get("tag_income_modifiers", {}))
	for tag: String in building_tags(building):
		multiplier *= float(tag_modifiers.get(tag, 1.0))
	var building_modifiers: Dictionary = level.get("buildingIncomeModifiers", level.get("building_income_modifiers", {}))
	multiplier *= float(building_modifiers.get(str(building.get("id", "")), 1.0))
	return multiplier

static func get_building_spawn_rate_multiplier(cell_idx: int, grid: Array, run_state: Dictionary = {}) -> float:
	var target_cell: Variant = grid[cell_idx] if cell_idx >= 0 and cell_idx < grid.size() else null
	if not CellStateLib.is_operational(target_cell):
		return 1.0
	var target_building: Dictionary = ContentDB.building(str(target_cell.get("id", "")))
	var multiplier: float = 1.0
	for source_idx in range(grid.size()):
		if source_idx == cell_idx:
			continue
		var source_cell: Variant = grid[source_idx]
		if not CellStateLib.is_operational(source_cell):
			continue
		var source_building: Dictionary = ContentDB.building(str(source_cell.get("id", "")))
		for aura: Dictionary in speed_auras_for_building(source_building):
			if not is_in_effect_range(source_idx, cell_idx, str(aura.get("mode", "AROUND"))):
				continue
			if not building_matches_tags(target_building, aura.get("targetTags", aura.get("target_tags", []))):
				continue
			var aura_multiplier: float = float(aura.get("multiplier", 1.0))
			if run_state.get("owned_relic_ids", []).has("HASTE_CORE") and aura_multiplier > 1.0:
				aura_multiplier = 1.0 + (aura_multiplier - 1.0) * 1.35
			multiplier *= aura_multiplier
	return multiplier

static func calculate_base_income(cell_idx: int, grid: Array, building: Dictionary, run_state: Dictionary = {}) -> int:
	var formula: Dictionary = building.get("income_formula", {})
	var income_delta: int = cell_income_delta(grid[cell_idx]) + blueprint_income_delta(str(building.get("id", "")), run_state)
	if formula.is_empty():
		return int(building.get("income", 0)) + income_delta
	var context: Dictionary = create_income_context(cell_idx, grid)
	var base: int = int(formula.get("base", building.get("income", 0))) + income_delta
	var formula_type: String = str(formula.get("type", ""))
	if formula_type == "draft_effects":
		return calculate_draft_effect_income(cell_idx, grid, building, formula, context, run_state)
	if formula_type == "decline_per_use_min":
		var uses: int = cell_uses(grid[cell_idx])
		return max(int(formula.get("min", 0)), base - uses * int(formula.get("amount", 0)))
	if formula_type == "decline_per_use":
		var uses: int = cell_uses(grid[cell_idx])
		return base - uses * int(formula.get("amount", 0))
	if formula_type == "base_plus_uses":
		return base + cell_uses(grid[cell_idx]) * int(formula.get("per_use", 0))
	if formula_type == "base_plus_cross_identical":
		return base + int(context.get("cross_identical", 0)) * int(formula.get("per_cross_identical", 0))
	if formula_type == "base_plus_neighbor_tag":
		return base + tag_count(context.get("neighbor_tags", {}), str(formula.get("tag", ""))) * int(formula.get("per_neighbor", 0))
	if formula_type == "base_minus_neighbor_tag_min":
		var neighbor_count: int = tag_count(context.get("neighbor_tags", {}), str(formula.get("tag", "")))
		return max(int(formula.get("min", 0)), base - neighbor_count * int(formula.get("per_neighbor", 0)))
	if formula_type == "base_plus_global_tag_count":
		return base + tag_count(context.get("global_tags", {}), str(formula.get("tag", ""))) * int(formula.get("per_global", 0))
	if formula_type == "base_plus_cross_tag_count":
		return base + tag_count(context.get("cross_tags", {}), str(formula.get("tag", ""))) * int(formula.get("per_cross", 0))
	if formula_type == "base_plus_direction_buildings":
		var direction_counts: Dictionary = context.get("direction_counts", {})
		return base + int(direction_counts.get(str(formula.get("direction", "")), 0)) * int(formula.get("per_building", 0))
	if formula_type == "neighbor_tag_expression":
		var total: int = base
		for term: Dictionary in formula.get("terms", []):
			total += formula_term_count(context, term) * int(term.get("amount", 0))
		return total
	return int(building.get("income", 0))

static func calculate_draft_effect_income(cell_idx: int, grid: Array, building: Dictionary, formula: Dictionary, context: Dictionary, run_state: Dictionary) -> int:
	var value: int = int(formula.get("base", building.get("income", 0)))
	for effect: Dictionary in formula.get("effects", []):
		var effect_type: String = str(effect.get("type", ""))
		var amount: int = int(effect.get("amount", 0))
		if effect_type == "SELF_INCOME_PER_USE":
			value += cell_uses(grid[cell_idx]) * amount
		elif effect_type == "DECAY_PER_USE":
			value -= cell_uses(grid[cell_idx]) * amount
		elif effect_type == "SELF_INCOME_PER_EMPTY_NEIGHBOR":
			value += count_empty_in_range(cell_idx, grid, str(effect.get("range", "AROUND"))) * amount
		elif effect_type == "SELF_INCOME_PER_NEIGHBOR_BUILDING":
			value += count_buildings_in_range(cell_idx, grid, str(effect.get("range", "AROUND"))) * amount
		elif effect_type == "SELF_INCOME_PER_SAME_BUILDING":
			var include_self: bool = bool(effect.get("include_self", effect.get("includeSelf", false)))
			value += count_same_building(grid, str(building.get("id", "")), cell_idx, include_self) * amount
		elif effect_type == "SELF_INCOME_PER_GOLD":
			var per_gold: int = max(1, int(effect.get("per_gold", effect.get("perGold", 1))))
			value += int(floor(float(max(0, int(run_state.get("gold", 0)))) / float(per_gold))) * amount
		elif effect_type == "SELF_INCOME_PER_TAG_NEIGHBOR":
			var scope: String = "cross" if str(effect.get("range", "AROUND")) == "CROSS" else "neighbor"
			value += scoped_tag_count(context, scope, str(effect.get("tag", ""))) * amount
		elif effect_type == "SELF_INCOME_PER_CROSS_TAG":
			value += scoped_tag_count(context, "cross", str(effect.get("tag", ""))) * amount
		elif effect_type == "NEGATIVE_AURA_TO_SELF_INCOME":
			value += count_buildings_in_range(cell_idx, grid, "AROUND") * amount
		elif effect_type == "SELF_INCOME_BY_NEARBY_DEMOLITIONS":
			if CellStateLib.is_built(grid[cell_idx]):
				value += int(grid[cell_idx].get("nearbyDemolitions", 0)) * amount
		elif effect_type == "SELF_INCOME_WHEN_NEGATIVE_GOLD_REVERSED":
			if int(run_state.get("gold", 0)) < 0:
				value = -value
	return value

static func create_income_context(cell_idx: int, grid: Array) -> Dictionary:
	var context: Dictionary = {
		"global_tags": {},
		"neighbor_tags": {},
		"cross_tags": {},
		"direction_counts": {
			"NORTH": 0,
			"SOUTH": 0,
			"EAST": 0,
			"WEST": 0,
		},
		"cross_identical": 0,
		"neighbor_building_count": 0,
		"empty_neighbors": 0,
	}
	var target_id: String = ""
	if cell_idx >= 0 and cell_idx < grid.size() and CellStateLib.is_built(grid[cell_idx]):
		target_id = str(grid[cell_idx].get("id", ""))
	var origin: Vector2i = GeometryLib.row_col(cell_idx)
	for idx in range(grid.size()):
		var cell: Variant = grid[idx]
		if idx != cell_idx and CellStateLib.is_empty(cell) and is_in_effect_range(cell_idx, idx, "AROUND"):
			context["empty_neighbors"] = int(context["empty_neighbors"]) + 1
			continue
		if not CellStateLib.is_operational(cell):
			continue
		var building: Dictionary = ContentDB.building(str(cell.get("id", "")))
		for tag: String in building_tags(building):
			add_count(context["global_tags"], tag)
		if idx == cell_idx:
			continue
		var coords: Vector2i = GeometryLib.row_col(idx)
		var row_diff: int = coords.x - origin.x
		var col_diff: int = coords.y - origin.y
		var is_neighbor: bool = abs(row_diff) <= 1 and abs(col_diff) <= 1
		var is_cross: bool = abs(row_diff) + abs(col_diff) == 1
		if is_neighbor:
			context["neighbor_building_count"] = int(context["neighbor_building_count"]) + 1
			for tag: String in building_tags(building):
				add_count(context["neighbor_tags"], tag)
		if is_cross:
			for tag: String in building_tags(building):
				add_count(context["cross_tags"], tag)
			if str(cell.get("id", "")) == target_id:
				context["cross_identical"] = int(context["cross_identical"]) + 1
		var direction: String = GeometryLib.direction_for_delta(row_diff, col_diff)
		if direction != "":
			var direction_counts: Dictionary = context["direction_counts"]
			direction_counts[direction] = int(direction_counts.get(direction, 0)) + 1
	return context

static func scoped_tag_count(context: Dictionary, scope: String, tag: String) -> int:
	if scope == "cross":
		return tag_count(context.get("cross_tags", {}), tag)
	if scope == "global":
		return tag_count(context.get("global_tags", {}), tag)
	return tag_count(context.get("neighbor_tags", {}), tag)

static func count_empty_in_range(cell_idx: int, grid: Array, mode: String) -> int:
	var count: int = 0
	for idx in range(grid.size()):
		if idx != cell_idx and CellStateLib.is_empty(grid[idx]) and is_in_effect_range(cell_idx, idx, mode):
			count += 1
	return count

static func count_buildings_in_range(cell_idx: int, grid: Array, mode: String) -> int:
	var count: int = 0
	for idx in range(grid.size()):
		if idx != cell_idx and CellStateLib.is_operational(grid[idx]) and is_in_effect_range(cell_idx, idx, mode):
			count += 1
	return count

static func count_same_building(grid: Array, building_id: String, cell_idx: int, include_self: bool) -> int:
	var count: int = 0
	for idx in range(grid.size()):
		if not include_self and idx == cell_idx:
			continue
		var cell: Variant = grid[idx]
		if CellStateLib.is_operational(cell) and str(cell.get("id", "")) == building_id:
			count += 1
	return count

static func formula_term_count(context: Dictionary, term: Dictionary) -> int:
	var scope: String = str(term.get("scope", "neighbor"))
	var tag: String = str(term.get("tag", ""))
	if scope == "cross":
		return tag_count(context.get("cross_tags", {}), tag)
	if scope == "global":
		return tag_count(context.get("global_tags", {}), tag)
	return tag_count(context.get("neighbor_tags", {}), tag)

static func add_count(bucket: Dictionary, key: String, amount: int = 1) -> void:
	if key == "":
		return
	bucket[key] = int(bucket.get(key, 0)) + amount

static func tag_count(bucket: Variant, tag: String) -> int:
	if typeof(bucket) != TYPE_DICTIONARY:
		return 0
	return int(bucket.get(tag, 0))

static func cell_uses(cell: Variant) -> int:
	if not CellStateLib.is_built(cell):
		return 0
	return int(cell.get("uses", 0))

static func cell_income_delta(cell: Variant) -> int:
	if not CellStateLib.is_built(cell):
		return 0
	return int(cell.get("incomeDelta", 0)) + int(cell.get("bonusIncome", 0)) + int(cell.get("itemBonus", 0))

static func blueprint_income_delta(building_id: String, run_state: Dictionary) -> int:
	var deltas: Dictionary = run_state.get("blueprint_income_delta", run_state.get("blueprintIncomeDelta", {}))
	return int(deltas.get(building_id, 0))

static func building_tags(building: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var primary: String = str(building.get("tag", ""))
	if primary != "":
		result.append(primary)
	for tag: Variant in building.get("tags", []):
		var tag_id: String = str(tag)
		if tag_id != "":
			result.append(tag_id)
	return result

static func direction_for_delta(row_diff: int, col_diff: int) -> String:
	return GeometryLib.direction_for_delta(row_diff, col_diff)

static func income_auras_for_building(building: Dictionary) -> Array:
	var auras: Array = building.get("income_aura", building.get("incomeAura", []))
	if auras.is_empty() and building.get("id", "") == "PARK":
		auras = [{"mode": "CROSS", "targetTags": ["ECONOMY"], "flat": 7}]
	return auras

static func speed_auras_for_building(building: Dictionary) -> Array:
	return building.get("speed_aura", building.get("speedAura", []))

static func building_matches_tags(building: Dictionary, target_tags: Variant) -> bool:
	if typeof(target_tags) != TYPE_ARRAY or target_tags.is_empty():
		return true
	var tags: Array = [str(building.get("tag", ""))]
	for tag: Variant in building.get("tags", []):
		tags.append(str(tag))
	for target: Variant in target_tags:
		if tags.has(str(target)):
			return true
	return false

static func is_in_effect_range(source_idx: int, target_idx: int, mode: String) -> bool:
	return GeometryLib.is_in_effect_range(source_idx, target_idx, mode)

static func optional_int(value: Variant, fallback: int = 0) -> int:
	if value == null:
		return fallback
	return int(value)
