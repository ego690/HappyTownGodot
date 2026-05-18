class_name CellState
extends RefCounted

const TOOL_PROGRESS_REQUIRED := 1

static func is_empty(cell: Variant) -> bool:
	return cell == null

static func is_locked(cell: Variant) -> bool:
	return cell == "LOCKED"

static func is_void(cell: Variant) -> bool:
	return cell == "VOID"

static func is_built(cell: Variant) -> bool:
	return typeof(cell) == TYPE_DICTIONARY and str(cell.get("id", "")) != ""

static func is_footprint_part(cell: Variant) -> bool:
	return typeof(cell) == TYPE_DICTIONARY and bool(cell.get("isFootprintPart", false))

static func is_origin_building(cell: Variant) -> bool:
	return is_built(cell) and not is_footprint_part(cell)

static func is_operational(cell: Variant) -> bool:
	return is_origin_building(cell)

static func building_origin(cell: Variant, fallback_idx: int) -> int:
	if typeof(cell) != TYPE_DICTIONARY:
		return -1
	return int(cell.get("footprintOrigin", fallback_idx))

static func can_demolish(cell: Variant, building: Dictionary = {}) -> bool:
	if not is_built(cell):
		return false
	return not bool(building.get("no_demolish", building.get("noDemolish", false)))
