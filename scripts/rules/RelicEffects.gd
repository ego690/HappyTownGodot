class_name RelicEffects
extends RefCounted

const CellStateLib := preload("res://scripts/logic/CellState.gd")

static func has_relic(owned_relic_ids: Array, relic_id: String) -> bool:
	return owned_relic_ids.has(relic_id)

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

static func building_has_tag(building: Dictionary, tag_id: String) -> bool:
	return building_tags(building).has(tag_id)

static func built_origin_cells(grid: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for cell: Variant in grid:
		if not CellStateLib.is_operational(cell):
			continue
		var building_id: String = str(cell.get("id", ""))
		if ContentDB.building(building_id).is_empty():
			continue
		result.append(cell)
	return result

static func built_origin_count(grid: Array) -> int:
	return built_origin_cells(grid).size()

static func building_pack_type_count(grid: Array) -> int:
	var seen: Dictionary = {}
	for cell: Dictionary in built_origin_cells(grid):
		var pack_name: String = str(ContentDB.building(str(cell.get("id", ""))).get("draft_pack_name", ""))
		if pack_name != "":
			seen[pack_name] = true
	return seen.size()

static func built_wonder_count(grid: Array) -> int:
	var count: int = 0
	for cell: Dictionary in built_origin_cells(grid):
		var building: Dictionary = ContentDB.building(str(cell.get("id", "")))
		if str(building.get("draft_pack_name", "")) == "奇观" or building_has_tag(building, "WONDER"):
			count += 1
	return count

static func unique_built_wonder_count(grid: Array) -> int:
	var seen: Dictionary = {}
	for cell: Dictionary in built_origin_cells(grid):
		var building_id: String = str(cell.get("id", ""))
		var building: Dictionary = ContentDB.building(building_id)
		if str(building.get("draft_pack_name", "")) == "奇观" or building_has_tag(building, "WONDER"):
			seen[building_id] = true
	return seen.size()

static func empty_plot_count(grid: Array) -> int:
	var count: int = 0
	for cell: Variant in grid:
		if CellStateLib.is_empty(cell):
			count += 1
	return count

static func same_building_count(grid: Array, building_id: String) -> int:
	var count: int = 0
	for cell: Dictionary in built_origin_cells(grid):
		if str(cell.get("id", "")) == building_id:
			count += 1
	return count

static func is_financial_building(building: Dictionary) -> bool:
	return str(building.get("draft_pack_name", "")) == "金融负债" or building_has_tag(building, "FINANCE")

static func is_entertainment_building(building: Dictionary) -> bool:
	return str(building.get("draft_pack_name", "")) == "连锁娱乐" or building_has_tag(building, "ENTERTAINMENT")

static func is_food_building(building: Dictionary) -> bool:
	return str(building.get("draft_pack_name", "")) == "食品体系" or building_has_tag(building, "FOOD") or building_has_tag(building, "RESTAURANT")

static func is_culture_building(building: Dictionary) -> bool:
	return str(building.get("draft_pack_name", "")) == "文化经营" or building_has_tag(building, "CULTURE")

static func is_scenic_building(building: Dictionary) -> bool:
	return str(building.get("draft_pack_name", "")) == "景观成长" or building_has_tag(building, "SCENIC")

static func is_directional_building(building: Dictionary) -> bool:
	return bool(building.get("direction_mark", building.get("directionMark", false))) or bool(building.get("directional", false))

static func blueprint_pack_cost(cost: int, owned_relic_ids: Array) -> int:
	if has_relic(owned_relic_ids, "RED_SALE_TAG"):
		return max(1, int(floor(float(cost) * 0.92)))
	return cost

static func build_cost_discount(building: Dictionary, run_state: Dictionary) -> int:
	var owned_relic_ids: Array = run_state.get("owned_relic_ids", [])
	var discount: int = 0
	if has_relic(owned_relic_ids, "CLIPPED_COUPON") and int(run_state.get("built_this_day", 0)) < 3:
		discount += 5
	return min(discount, max(0, int(building.get("cost", 0)) - 1))
