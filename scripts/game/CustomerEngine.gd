class_name CustomerEngine
extends RefCounted

const GeometryLib := preload("res://scripts/logic/Geometry.gd")

const WALK_SPEED := 118.0
const SIDE_ENTRANCE_OFFSET := 42.0
const ROUTE_MODES := ["direct", "hybrid", "road"]

static func entrance_points(board_rect: Rect2) -> Array[Vector2]:
	var mid_y: float = board_rect.position.y + board_rect.size.y * 0.5
	return [
		Vector2(board_rect.position.x + board_rect.size.x * 0.28, board_rect.end.y + SIDE_ENTRANCE_OFFSET),
		Vector2(board_rect.position.x + board_rect.size.x * 0.5, board_rect.end.y + SIDE_ENTRANCE_OFFSET),
		Vector2(board_rect.position.x + board_rect.size.x * 0.72, board_rect.end.y + SIDE_ENTRANCE_OFFSET),
		Vector2(board_rect.position.x - SIDE_ENTRANCE_OFFSET, mid_y),
		Vector2(board_rect.end.x + SIDE_ENTRANCE_OFFSET, mid_y),
	]

static func route_duration(route: Array[Vector2], speed_factor: float = 1.0) -> float:
	if route.size() < 2:
		return 0.0
	var total: float = 0.0
	for idx in range(route.size() - 1):
		var distance: float = route[idx].distance_to(route[idx + 1])
		total += max(0.14, distance / WALK_SPEED) / max(0.1, speed_factor)
	return total

static func create_customer(target_idx: int, cell_rect: Rect2, board_rect: Rect2, ordinal: int = 0, options: Dictionary = {}) -> Dictionary:
	var entrance: Vector2 = options.get("entrance", pick_entrance(board_rect, ordinal))
	var exit: Vector2 = options.get("exit", pick_entrance(board_rect, ordinal + 3))
	var route_mode: String = str(options.get("route_mode", ROUTE_MODES[ordinal % ROUTE_MODES.size()]))
	var speed_factor: float = float(options.get("speed_factor", 0.9 + float(ordinal % 5) * 0.1))
	var route: Array[Vector2] = build_route_to_cell(target_idx, cell_rect, board_rect, entrance, route_mode)
	var exit_route: Array[Vector2] = build_route_from_cell(target_idx, cell_rect, board_rect, exit)
	return {
		"id": str(options.get("id", "visitor_%d" % ordinal)),
		"target_idx": target_idx,
		"state": "MOVING",
		"route_mode": route_mode,
		"route": points_to_arrays(route),
		"exit_route": points_to_arrays(exit_route),
		"route_duration": route_duration(route, speed_factor),
		"exit_duration": route_duration(exit_route, speed_factor),
		"speed_factor": speed_factor,
		"visited_building_indices": [target_idx],
	}

static func build_route_to_cell(target_idx: int, cell_rect: Rect2, board_rect: Rect2, start: Vector2, mode: String = "road") -> Array[Vector2]:
	if mode == "direct":
		return build_direct_route_to_cell(cell_rect, start, target_idx)
	if mode == "hybrid":
		return build_hybrid_route_to_cell(cell_rect, board_rect, start, target_idx)
	return build_road_route_to_cell(cell_rect, board_rect, start, target_idx)

static func build_route_from_cell(target_idx: int, cell_rect: Rect2, board_rect: Rect2, exit_point: Vector2) -> Array[Vector2]:
	var route: Array[Vector2] = build_route_to_cell(target_idx, cell_rect, board_rect, exit_point, "road")
	route.reverse()
	if not route.is_empty():
		route[0] = cell_door_point(cell_rect, target_idx)
		route[route.size() - 1] = exit_point
	return dedupe_route(route)

static func build_road_route_to_cell(cell_rect: Rect2, board_rect: Rect2, start: Vector2, target_idx: int) -> Array[Vector2]:
	var anchor: Dictionary = road_anchor(cell_rect, board_rect, start.x, target_idx)
	var bottom_road_y: float = board_rect.end.y + 4.0
	var points: Array[Vector2] = [start]
	if start.y > board_rect.end.y:
		points.append(Vector2(start.x, bottom_road_y))
		points.append(Vector2(float(anchor.get("road_x", cell_rect.get_center().x)), bottom_road_y))
	else:
		points.append(Vector2(float(anchor.get("road_x", cell_rect.get_center().x)), start.y))
	points.append(Vector2(float(anchor.get("road_x", cell_rect.get_center().x)), float(anchor.get("road_y", cell_rect.get_center().y))))
	points.append(anchor.get("approach", cell_rect.get_center()))
	points.append(cell_door_point(cell_rect, target_idx))
	return dedupe_route(points)

static func build_direct_route_to_cell(cell_rect: Rect2, start: Vector2, target_idx: int) -> Array[Vector2]:
	var target: Vector2 = cell_door_point(cell_rect, target_idx)
	var midpoint: Vector2 = start.lerp(target, 0.5)
	var normal: Vector2 = Vector2(-(target.y - start.y), target.x - start.x).normalized()
	if normal.length() <= 0.0:
		normal = Vector2.RIGHT
	var sway: float = float(((target_idx * 17) % 41) - 20)
	return dedupe_route([start, midpoint + normal * sway, target])

static func build_hybrid_route_to_cell(cell_rect: Rect2, board_rect: Rect2, start: Vector2, target_idx: int) -> Array[Vector2]:
	var anchor: Dictionary = road_anchor(cell_rect, board_rect, start.x, target_idx)
	var target: Vector2 = cell_door_point(cell_rect, target_idx)
	var road_x: float = float(anchor.get("road_x", cell_rect.get_center().x))
	var road_y: float = float(anchor.get("road_y", cell_rect.get_center().y))
	var points: Array[Vector2] = [start]
	if start.y > board_rect.end.y:
		points.append(Vector2(start.x, board_rect.end.y + 4.0))
		points.append(Vector2(road_x, board_rect.end.y + 4.0))
	else:
		points.append(Vector2(road_x, start.y))
	points.append(Vector2((road_x + target.x) * 0.5, (road_y + target.y) * 0.5))
	points.append(target)
	return dedupe_route(points)

static func route_customer_to_target(customer: Dictionary, target_idx: int, cell_rect: Rect2, board_rect: Rect2) -> Dictionary:
	var next := customer.duplicate(true)
	var current: Vector2 = array_to_point(next.get("position", next.get("target_position", cell_rect.get_center())))
	var route: Array[Vector2] = build_route_to_cell(target_idx, cell_rect, board_rect, current, "hybrid")
	next["state"] = "MOVING"
	next["target_idx"] = target_idx
	next["route"] = points_to_arrays(route)
	next["route_duration"] = route_duration(route, float(next.get("speed_factor", 1.0)))
	var visited: Array = next.get("visited_building_indices", [])
	if not visited.has(target_idx):
		visited.append(target_idx)
	next["visited_building_indices"] = visited
	return next

static func route_customer_to_exit(customer: Dictionary, cell_rect: Rect2, board_rect: Rect2) -> Dictionary:
	var next := customer.duplicate(true)
	var exit_point: Vector2 = pick_entrance(board_rect, int(next.get("lane", 0)) + 4)
	var route: Array[Vector2] = build_route_from_cell(int(next.get("target_idx", -1)), cell_rect, board_rect, exit_point)
	next["state"] = "LEAVING"
	next["exit_route"] = points_to_arrays(route)
	next["exit_duration"] = route_duration(route, float(next.get("speed_factor", 1.0)))
	return next

static func step_customer(customer: Dictionary, delta: float) -> Dictionary:
	var next := customer.duplicate(true)
	next["elapsed"] = float(next.get("elapsed", 0.0)) + delta
	var route_arrays: Array = next.get("route", [])
	var route: Array[Vector2] = arrays_to_points(route_arrays)
	var duration: float = max(0.001, float(next.get("route_duration", route_duration(route))))
	var t: float = clampf(float(next.get("elapsed", 0.0)) / duration, 0.0, 1.0)
	next["position"] = point_to_array(sample_route(route, t))
	if t >= 1.0 and str(next.get("state", "")) == "MOVING":
		next["state"] = "WAITING"
	return next

static func sample_route(route: Array[Vector2], t: float) -> Vector2:
	if route.is_empty():
		return Vector2.ZERO
	if route.size() == 1:
		return route[0]
	var total: float = 0.0
	var lengths: Array[float] = []
	for idx in range(route.size() - 1):
		var length: float = route[idx].distance_to(route[idx + 1])
		lengths.append(length)
		total += length
	if total <= 0.0:
		return route[route.size() - 1]
	var target_distance: float = clampf(t, 0.0, 1.0) * total
	var walked: float = 0.0
	for idx in range(lengths.size()):
		var segment_length: float = lengths[idx]
		if walked + segment_length >= target_distance:
			var local_t: float = (target_distance - walked) / max(0.001, segment_length)
			return route[idx].lerp(route[idx + 1], local_t)
		walked += segment_length
	return route[route.size() - 1]

static func pick_entrance(board_rect: Rect2, seed: int = 0) -> Vector2:
	var points: Array[Vector2] = entrance_points(board_rect)
	var base: Vector2 = points[posmod(seed, points.size())]
	var jitter := Vector2(float(posmod(seed * 13, 19) - 9), float(posmod(seed * 7, 11) - 5))
	return base + jitter

static func road_anchor(cell_rect: Rect2, board_rect: Rect2, from_x: float, target_idx: int) -> Dictionary:
	var coords: Vector2i = GeometryLib.row_col(target_idx)
	var rows: int = max(1, int(ContentDB.constants.get("grid_rows", 5)))
	var cols: int = max(1, int(ContentDB.constants.get("grid_cols", 7)))
	var left_road_x: float = cell_rect.position.x - 4.0 if coords.y > 0 else cell_rect.end.x + 4.0
	var right_road_x: float = cell_rect.end.x + 4.0 if coords.y < cols - 1 else cell_rect.position.x - 4.0
	var road_x: float = left_road_x if abs(left_road_x - from_x) < abs(right_road_x - from_x) else right_road_x
	var road_y: float = cell_rect.end.y + 4.0 if coords.x < rows - 1 else cell_rect.position.y - 4.0
	return {
		"road_x": clampf(road_x, board_rect.position.x - 12.0, board_rect.end.x + 12.0),
		"road_y": clampf(road_y, board_rect.position.y - 12.0, board_rect.end.y + 12.0),
		"approach": Vector2(cell_rect.get_center().x, road_y),
	}

static func cell_door_point(cell_rect: Rect2, target_idx: int) -> Vector2:
	var x_offset: float = float(posmod(target_idx * 11, 13) - 6) * cell_rect.size.x * 0.018
	var y_offset: float = float(posmod(target_idx * 7, 9) - 4) * cell_rect.size.y * 0.018
	return cell_rect.get_center() + Vector2(x_offset, y_offset - cell_rect.size.y * 0.08)

static func dedupe_route(points: Array[Vector2]) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for point: Vector2 in points:
		if result.is_empty() or result[result.size() - 1].distance_to(point) > 0.5:
			result.append(point)
	return result

static func point_to_array(point: Vector2) -> Array:
	return [point.x, point.y]

static func points_to_arrays(points: Array[Vector2]) -> Array:
	var result: Array = []
	for point: Vector2 in points:
		result.append(point_to_array(point))
	return result

static func array_to_point(value: Variant) -> Vector2:
	if typeof(value) == TYPE_VECTOR2:
		return value
	if typeof(value) == TYPE_ARRAY and value.size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	return Vector2.ZERO

static func arrays_to_points(values: Array) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for value: Variant in values:
		result.append(array_to_point(value))
	return result
