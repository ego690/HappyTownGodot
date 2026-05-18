extends RefCounted

const WorldRules := preload("res://scripts/rules/WorldMapRules.gd")

const CHAPTER_TEMPLATES := {
	1: {
		"min_routes": 2,
		"route_biases": [0.28, 0.68],
		"obstacle_density": 0.08,
		"obstacle_cluster_count": 3,
		"combat": {"normal": 8, "elite": 3, "main_path_combats": 9},
		"special": {"chest": 2, "lookout": 1, "event": 4, "rest": 1, "shop": 1},
		"branch_combat": {"normal": 2, "elite": 1},
		"region_anchors": [
			{"region_id": "OLD_TOWN", "row": 8, "col": 0, "spread": 1.0, "bias": 0.7},
			{"region_id": "FINANCE", "row": 0, "col": 8, "spread": 1.0, "bias": 0.25},
			{"region_id": "GHOST", "row": 2, "col": 6, "spread": 1.15, "bias": 0.0},
			{"region_id": "VOLCANO", "row": 6, "col": 4, "spread": 1.2, "bias": -0.1},
		],
	},
	2: {
		"min_routes": 3,
		"route_biases": [0.22, 0.52, 0.78],
		"obstacle_density": 0.11,
		"obstacle_cluster_count": 4,
		"combat": {"normal": 8, "elite": 4, "main_path_combats": 10},
		"special": {"chest": 2, "lookout": 1, "event": 4, "rest": 1, "shop": 1},
		"branch_combat": {"normal": 2, "elite": 1},
		"region_anchors": [
			{"region_id": "VOLCANO", "row": 8, "col": 1, "spread": 1.0, "bias": 0.55},
			{"region_id": "FINANCE", "row": 1, "col": 8, "spread": 1.0, "bias": 0.45},
			{"region_id": "OLD_TOWN", "row": 5, "col": 2, "spread": 1.1, "bias": 0.0},
			{"region_id": "GHOST", "row": 3, "col": 5, "spread": 1.2, "bias": -0.05},
		],
	},
	3: {
		"min_routes": 3,
		"route_biases": [0.18, 0.48, 0.76],
		"obstacle_density": 0.13,
		"obstacle_cluster_count": 5,
		"combat": {"normal": 8, "elite": 5, "main_path_combats": 10},
		"special": {"chest": 2, "lookout": 1, "event": 4, "rest": 1, "shop": 1},
		"branch_combat": {"normal": 2, "elite": 2},
		"region_anchors": [
			{"region_id": "GHOST", "row": 8, "col": 1, "spread": 1.0, "bias": 0.55},
			{"region_id": "VOLCANO", "row": 1, "col": 7, "spread": 1.0, "bias": 0.35},
			{"region_id": "FINANCE", "row": 0, "col": 8, "spread": 1.0, "bias": 0.25},
			{"region_id": "OLD_TOWN", "row": 5, "col": 4, "spread": 1.25, "bias": -0.1},
		],
	},
}

const ROUTE_SPECIAL_TYPES := ["EVENT", "REST", "SHOP"]
const FILLER_WEIGHTS := [["EMPTY", 78], ["EVENT", 22]]
const TYPE_SPACING := {
	"SHOP": 5,
	"REST": 4,
	"CHEST": 7,
	"LOOKOUT": 4,
	"ELITE": 2,
	"EVENT": 2,
}

class SeededRandom:
	var value: int

	func _init(seed: int) -> void:
		value = seed % 2147483647
		if value <= 0:
			value += 2147483646

	func next_float() -> float:
		value = int((int(value) * 16807) % 2147483647)
		return float(value - 1) / 2147483646.0

	func index(size: int) -> int:
		return clampi(int(floor(next_float() * size)), 0, max(0, size - 1))

static func create_world_map(chapter: int = 1, seed: int = 1, hero_id: String = "") -> Dictionary:
	var content := ContentDB.world_map_content()
	var size := int(content.get("constants", {}).get("size", 9))
	var template: Dictionary = CHAPTER_TEMPLATES.get(chapter, CHAPTER_TEMPLATES[1])
	var generated: Dictionary = {}
	for attempt in range(16):
		var attempt_seed := seed + chapter * 9973 + attempt * 7919
		var random := SeededRandom.new(attempt_seed)
		generated = _create_cells(chapter, attempt_seed, size, random, template)
		if bool(generated.get("validation", {}).get("valid", false)):
			break
	var rules := WorldRules.get_roller_rules({"chapter": chapter, "hero_id": hero_id, "roller": {}})
	var start_id := WorldRules.cell_id(size - 1, 0)
	var world_map := {
		"chapter": chapter,
		"size": size,
		"seed": seed,
		"hero_id": hero_id,
		"routes": generated.get("routes", []),
		"validation": generated.get("validation", {}),
		"player_pos": {"row": size - 1, "col": 0},
		"boss_pos": {"row": 0, "col": size - 1},
		"revealed": {},
		"visited": {start_id: true},
		"completed": {},
		"reward_claimed": {},
		"destroyed": {},
		"roller_marks": {},
		"selected_move_mode": false,
		"last_reward": {},
		"active_tile_id": "",
		"pending_choice": {},
		"finished": false,
		"roller": {
			"turn": 0,
			"delay_turns": int(rules.get("delay_turns", 3)),
			"progress": int(rules.get("min_progress", -1)),
			"pressure": 0,
			"caught_player": false,
		},
		"cells": generated.get("cells", []),
		"starting_map_gold": _starting_map_gold(hero_id),
		"map_gold": _starting_map_gold(hero_id),
	}
	return WorldRules.reveal_around(world_map, world_map["player_pos"])

static func _create_cells(chapter: int, seed: int, size: int, random: SeededRandom, template: Dictionary) -> Dictionary:
	var routes := _get_route_plan(size, template, random)
	var route_ids := {}
	for route: Array in routes:
		for id: String in route:
			route_ids[id] = true
	var protected_ids := {
		WorldRules.cell_id(size - 1, 0): true,
		WorldRules.cell_id(0, size - 1): true,
		WorldRules.cell_id(size - 2, 0): true,
		WorldRules.cell_id(size - 1, 1): true,
		WorldRules.cell_id(1, size - 1): true,
		WorldRules.cell_id(0, size - 2): true,
	}
	for id in route_ids.keys():
		protected_ids[id] = true
	var obstacle_ids := _create_obstacle_ids(size, random, template, protected_ids)
	var types_by_id := _create_tile_types(size, random, template, obstacle_ids, routes)
	var cells: Array = []
	for row in range(size):
		for col in range(size):
			var id := WorldRules.cell_id(row, col)
			var type := str(types_by_id.get(id, "EMPTY"))
			var region_id := _region_id_for_cell(row, col, chapter, seed, template)
			var elite_effect_id := _pick_elite_effect(random) if type == "ELITE" else ""
			var boss_id := _boss_id(chapter) if type == "BOSS" else ""
			cells.append({
				"id": id,
				"chapter": chapter,
				"content_id": _content_id(chapter, row, col, type, region_id, elite_effect_id, boss_id),
				"row": row,
				"col": col,
				"type": type,
				"region_id": region_id,
				"elite_effect_id": elite_effect_id,
				"boss_id": boss_id,
				"main_path_index": routes[0].find(id),
				"walkable": type != "OBSTACLE",
			})
	return {
		"cells": cells,
		"routes": routes,
		"validation": _validate_cells(cells, size, int(template.get("min_routes", 2)), template, routes),
	}

static func _get_route_plan(size: int, template: Dictionary, random: SeededRandom) -> Array:
	var routes: Array = []
	var seen := {}
	for bias in template.get("route_biases", []):
		_add_route(routes, seen, size, random, float(bias))
	var attempts := 0
	while routes.size() < int(template.get("min_routes", 2)) and attempts < 16:
		_add_route(routes, seen, size, random, clampf(0.16 + random.next_float() * 0.68, 0.12, 0.88))
		attempts += 1
	return routes

static func _add_route(routes: Array, seen: Dictionary, size: int, random: SeededRandom, bias: float) -> void:
	var route := _get_route_path(size, random, bias)
	var key := "|".join(route)
	if seen.has(key):
		return
	seen[key] = true
	routes.append(route)

static func _get_route_path(size: int, random: SeededRandom, bias: float) -> Array[String]:
	var path: Array[String] = []
	var row := size - 1
	var col := 0
	path.append(WorldRules.cell_id(row, col))
	while row > 0 or col < size - 1:
		var can_up := row > 0
		var can_right := col < size - 1
		var balance_adjustment := float((size - 1 - col) - row) * 0.035
		var right_chance := clampf(bias + balance_adjustment + (random.next_float() - 0.5) * 0.18, 0.08, 0.92)
		var move_right := can_right and ((not can_up) or random.next_float() < right_chance)
		if move_right:
			col += 1
		else:
			row -= 1
		path.append(WorldRules.cell_id(row, col))
	return path

static func _create_obstacle_ids(size: int, random: SeededRandom, template: Dictionary, protected_ids: Dictionary) -> Dictionary:
	var candidates := _all_cell_ids(size).filter(func(id: String) -> bool: return not protected_ids.has(id))
	var target_count := int(round(float(candidates.size()) * float(template.get("obstacle_density", 0.08))))
	var obstacle_ids := {}
	var seeds := _shuffle(candidates, random).slice(0, int(template.get("obstacle_cluster_count", 3)))
	for seed_id: String in seeds:
		if obstacle_ids.size() >= target_count:
			break
		_try_add_obstacle(seed_id, size, obstacle_ids, protected_ids, int(template.get("min_routes", 2)))
		var frontier: Array = [seed_id]
		var growth_steps := 0
		while frontier.size() > 0 and obstacle_ids.size() < target_count and growth_steps < 7:
			var current_id: String = frontier[random.index(frontier.size())]
			var pos := WorldRules.parse_cell_id(current_id)
			for neighbor_id: String in _shuffle(_adjacent_ids(pos.y, pos.x, size), random):
				if obstacle_ids.size() >= target_count:
					break
				if random.next_float() > 0.48:
					continue
				if _try_add_obstacle(neighbor_id, size, obstacle_ids, protected_ids, int(template.get("min_routes", 2))):
					frontier.append(neighbor_id)
			growth_steps += 1
	for id: String in _shuffle(candidates, random):
		if obstacle_ids.size() >= target_count:
			break
		_try_add_obstacle(id, size, obstacle_ids, protected_ids, int(template.get("min_routes", 2)))
	return obstacle_ids

static func _try_add_obstacle(id: String, size: int, obstacle_ids: Dictionary, protected_ids: Dictionary, min_routes: int) -> bool:
	if id == "" or protected_ids.has(id) or obstacle_ids.has(id):
		return false
	obstacle_ids[id] = true
	if not _validate_obstacle_layout(size, obstacle_ids, min_routes):
		obstacle_ids.erase(id)
		return false
	return true

static func _validate_obstacle_layout(size: int, obstacle_ids: Dictionary, min_routes: int) -> bool:
	var start_neighbors := [WorldRules.cell_id(size - 2, 0), WorldRules.cell_id(size - 1, 1)].filter(func(id: String) -> bool: return not obstacle_ids.has(id))
	if start_neighbors.size() < 2:
		return false
	var open_count := size * size - obstacle_ids.size()
	if _reachable_open_ids(size, obstacle_ids).size() != open_count:
		return false
	return _count_monotonic_routes(size, obstacle_ids, min_routes) >= min_routes

static func _create_tile_types(size: int, random: SeededRandom, template: Dictionary, obstacle_ids: Dictionary, routes: Array) -> Dictionary:
	var start_id := WorldRules.cell_id(size - 1, 0)
	var boss_id := WorldRules.cell_id(0, size - 1)
	var main_path: Array = routes[0]
	var main_path_set := {}
	var route_ids := {}
	for id: String in main_path:
		main_path_set[id] = true
	for route: Array in routes:
		for id: String in route:
			route_ids[id] = true
	var types_by_id := {}
	for id: String in _all_cell_ids(size):
		if id == start_id:
			types_by_id[id] = "START"
		elif id == boss_id:
			types_by_id[id] = "BOSS"
		elif obstacle_ids.has(id):
			types_by_id[id] = "OBSTACLE"
		else:
			types_by_id[id] = "EMPTY"
	var main_combat_slots := _main_combat_slots(main_path, int(template.get("combat", {}).get("main_path_combats", 9)))
	var main_elite_count: int = min(int(template.get("combat", {}).get("elite", 3)) - int(template.get("branch_combat", {}).get("elite", 1)), int(floor(float(main_combat_slots.size()) / 3.0)))
	var elite_slot_indices := {}
	for index in range(main_elite_count):
		var slot_ratio := float(index + 1) / float(main_elite_count + 1)
		var slot_index: int = min(main_combat_slots.size() - 1, int(round(slot_ratio * float(main_combat_slots.size() - 1))))
		elite_slot_indices[slot_index] = true
	for index in range(main_combat_slots.size()):
		types_by_id[main_combat_slots[index]] = "ELITE" if elite_slot_indices.has(index) else "NORMAL"
	var branch_candidates := _branch_candidates(size, obstacle_ids, main_path, types_by_id)
	_place_up_to_target(types_by_id, branch_candidates, "CHEST", random, int(template.get("special", {}).get("chest", 2)), [
		func(candidate: Dictionary) -> bool: return int(candidate.get("branch_depth", 0)) >= 2 and int(candidate.get("branch_depth", 0)) <= 5,
		func(candidate: Dictionary) -> bool: return int(candidate.get("branch_depth", 0)) >= 1,
		func(_candidate: Dictionary) -> bool: return true,
	], func(candidate: Dictionary) -> int: return int(candidate.get("branch_depth", 0)) * 4 + int(candidate.get("progress", 0)))
	_place_up_to_target(types_by_id, branch_candidates, "LOOKOUT", random, int(template.get("special", {}).get("lookout", 1)), [
		func(candidate: Dictionary) -> bool: return int(candidate.get("branch_depth", 0)) >= 1 and int(candidate.get("branch_depth", 0)) <= 3,
		func(_candidate: Dictionary) -> bool: return true,
	], func(candidate: Dictionary) -> int: return 12 - abs(int(candidate.get("progress", 0)) - 8))
	_place_up_to_target(types_by_id, branch_candidates, "ELITE", random, int(template.get("combat", {}).get("elite", 3)), [
		func(candidate: Dictionary) -> bool: return int(candidate.get("branch_depth", 0)) >= 1,
		func(_candidate: Dictionary) -> bool: return true,
	], func(candidate: Dictionary) -> int: return int(candidate.get("branch_depth", 0)) * 3 + int(candidate.get("progress", 0)))
	_place_up_to_target(types_by_id, branch_candidates, "NORMAL", random, int(template.get("combat", {}).get("normal", 8)), [
		func(candidate: Dictionary) -> bool: return int(candidate.get("branch_depth", 0)) >= 1,
		func(_candidate: Dictionary) -> bool: return true,
	], func(candidate: Dictionary) -> int: return int(candidate.get("branch_depth", 0)) * 2)
	_fill_remaining_types(types_by_id, size, random, template, main_path_set)
	return types_by_id

static func _fill_remaining_types(types_by_id: Dictionary, size: int, random: SeededRandom, template: Dictionary, main_path_set: Dictionary) -> void:
	var all_candidates := _shuffle(types_by_id.keys().filter(func(id: String) -> bool: return not _is_fixed_type(str(types_by_id[id]))), random)
	_place_until(types_by_id, all_candidates, "EVENT", int(template.get("special", {}).get("event", 4)), size, func(id: String) -> bool: return (not main_path_set.has(id)) or WorldRules.cell_progress(WorldRules.parse_cell_id(id).y, WorldRules.parse_cell_id(id).x, size) % 3 != 0)
	_place_until(types_by_id, all_candidates, "REST", int(template.get("special", {}).get("rest", 1)), size, func(_id: String) -> bool: return true)
	_place_until(types_by_id, all_candidates, "SHOP", int(template.get("special", {}).get("shop", 1)), size, func(_id: String) -> bool: return true)
	for id: String in types_by_id.keys():
		if str(types_by_id[id]) == "EMPTY":
			types_by_id[id] = _pick_weighted(FILLER_WEIGHTS, random)
	for pair in [["CHEST", 2], ["LOOKOUT", 1], ["REST", 1], ["SHOP", 1], ["ELITE", int(template.get("combat", {}).get("elite", 3))], ["NORMAL", int(template.get("combat", {}).get("normal", 8))]]:
		while _count_type(types_by_id, str(pair[0])) > int(pair[1]):
			var candidates := _shuffle(types_by_id.keys().filter(func(id: String) -> bool: return str(types_by_id[id]) == str(pair[0])), random)
			if candidates.is_empty():
				break
			types_by_id[candidates[0]] = "EMPTY"

static func _place_until(types_by_id: Dictionary, candidates: Array, type: String, target: int, size: int, filter: Callable) -> void:
	for id: String in candidates:
		if _count_type(types_by_id, type) >= target:
			return
		if not filter.call(id):
			continue
		if not _can_place_type(types_by_id, id, type, size):
			continue
		types_by_id[id] = type

static func _place_up_to_target(types_by_id: Dictionary, candidates: Array, type: String, random: SeededRandom, target: int, filters: Array, prefer: Callable) -> void:
	for filter: Callable in filters:
		var missing := target - _count_type(types_by_id, type)
		if missing <= 0:
			return
		_place_from_candidates(types_by_id, candidates, type, random, missing, filter, prefer)

static func _place_from_candidates(types_by_id: Dictionary, candidates: Array, type: String, random: SeededRandom, count: int, filter: Callable, prefer: Callable) -> int:
	var placed := 0
	while placed < count:
		var options := _shuffle(candidates.filter(func(candidate: Dictionary) -> bool: return filter.call(candidate) and _can_place_type(types_by_id, str(candidate.get("cell_id", "")), type)), random)
		options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(prefer.call(a)) > int(prefer.call(b)))
		if options.is_empty():
			break
		var id := str(options[0].get("cell_id", ""))
		if _set_type(types_by_id, id, type):
			placed += 1
		else:
			break
	return placed

static func _branch_candidates(size: int, obstacle_ids: Dictionary, main_path: Array, types_by_id: Dictionary) -> Array:
	var main_path_set := {}
	var main_path_index := {}
	for index in range(main_path.size()):
		main_path_set[str(main_path[index])] = true
		main_path_index[str(main_path[index])] = index
	var distance_from_main := _path_distance_map(size, obstacle_ids, main_path)
	var result: Array = []
	for id: String in _all_cell_ids(size):
		if obstacle_ids.has(id) or main_path_set.has(id) or _is_fixed_type(str(types_by_id[id])):
			continue
		var pos := WorldRules.parse_cell_id(id)
		var nearest := 0
		var best_distance := 999
		for index in range(main_path.size()):
			var path_pos := WorldRules.parse_cell_id(str(main_path[index]))
			var d: int = abs(pos.y - path_pos.y) + abs(pos.x - path_pos.x)
			if d < best_distance:
				best_distance = d
				nearest = index
		var progress := WorldRules.cell_progress(pos.y, pos.x, size)
		if progress <= 1 or progress >= (size - 1) * 2 - 1:
			continue
		result.append({
			"cell_id": id,
			"progress": progress,
			"branch_depth": int(distance_from_main.get(id, 0)),
			"nearest_main_index": nearest,
		})
	return result

static func _path_distance_map(size: int, obstacle_ids: Dictionary, start_ids: Array) -> Dictionary:
	var distances := {}
	var queue: Array = []
	for id: String in start_ids:
		if obstacle_ids.has(id):
			continue
		distances[id] = 0
		queue.append(id)
	var index := 0
	while index < queue.size():
		var id: String = queue[index]
		var pos := WorldRules.parse_cell_id(id)
		for next_id: String in _adjacent_ids(pos.y, pos.x, size):
			if obstacle_ids.has(next_id) or distances.has(next_id):
				continue
			distances[next_id] = int(distances[id]) + 1
			queue.append(next_id)
		index += 1
	return distances

static func _validate_cells(cells: Array, size: int, min_routes: int, template: Dictionary, routes: Array) -> Dictionary:
	var obstacle_ids := {}
	var normal_count := 0
	var elite_count := 0
	var chest_count := 0
	var lookout_count := 0
	var chest_ids: Array = []
	for cell: Dictionary in cells:
		var type := str(cell.get("type", ""))
		if type == "OBSTACLE":
			obstacle_ids[str(cell.get("id", ""))] = true
		if type == "NORMAL":
			normal_count += 1
		if type == "ELITE":
			elite_count += 1
		if type == "CHEST":
			chest_count += 1
			chest_ids.append(str(cell.get("id", "")))
		if type == "LOOKOUT":
			lookout_count += 1
	var reachable := _reachable_open_ids(size, obstacle_ids)
	var boss_id := WorldRules.cell_id(0, size - 1)
	var main_path_combat_count := 0
	for cell: Dictionary in cells:
		if int(cell.get("main_path_index", -1)) >= 0 and ["NORMAL", "ELITE"].has(str(cell.get("type", ""))):
			main_path_combat_count += 1
	var chest_distance_ok := true
	if chest_ids.size() >= 2:
		chest_distance_ok = _id_distance(chest_ids[0], chest_ids[1]) >= int(TYPE_SPACING["CHEST"])
	var target_combat_count := int(template.get("combat", {}).get("normal", 8)) + int(template.get("combat", {}).get("elite", 3)) + 1
	var combat_count := normal_count + elite_count + 1
	var valid := reachable.has(boss_id) and _validate_obstacle_layout(size, obstacle_ids, min_routes) and _is_monotonic_shortest_path(routes[0], size) and main_path_combat_count == int(template.get("combat", {}).get("main_path_combats", 9)) and combat_count == target_combat_count and normal_count == int(template.get("combat", {}).get("normal", 8)) and elite_count == int(template.get("combat", {}).get("elite", 3)) and chest_count == int(template.get("special", {}).get("chest", 2)) and lookout_count == int(template.get("special", {}).get("lookout", 1)) and chest_distance_ok
	return {
		"boss_reachable": reachable.has(boss_id),
		"key_cells_reachable": true,
		"monotonic_routes": _count_monotonic_routes(size, obstacle_ids),
		"main_path_monotonic": _is_monotonic_shortest_path(routes[0], size),
		"main_path_combat_count": main_path_combat_count,
		"combat_count": combat_count,
		"normal_count": normal_count,
		"elite_count": elite_count,
		"chest_count": chest_count,
		"lookout_count": lookout_count,
		"chest_distance_ok": chest_distance_ok,
		"valid": valid,
	}

static func _all_cell_ids(size: int) -> Array[String]:
	var result: Array[String] = []
	for row in range(size):
		for col in range(size):
			result.append(WorldRules.cell_id(row, col))
	return result

static func _adjacent_ids(row: int, col: int, size: int) -> Array[String]:
	var result: Array[String] = []
	for pos in [Vector2i(col, row - 1), Vector2i(col, row + 1), Vector2i(col - 1, row), Vector2i(col + 1, row)]:
		if pos.y >= 0 and pos.y < size and pos.x >= 0 and pos.x < size:
			result.append(WorldRules.cell_id(pos.y, pos.x))
	return result

static func _shuffle(items: Array, random: SeededRandom) -> Array:
	var next := items.duplicate()
	for index in range(next.size() - 1, 0, -1):
		var swap_index := random.index(index + 1)
		var temp = next[index]
		next[index] = next[swap_index]
		next[swap_index] = temp
	return next

static func _pick_weighted(entries: Array, random: SeededRandom) -> String:
	var total := 0
	for entry in entries:
		total += int(entry[1])
	var roll := random.next_float() * float(total)
	for entry in entries:
		roll -= float(entry[1])
		if roll <= 0.0:
			return str(entry[0])
	return str(entries.back()[0])

static func _reachable_open_ids(size: int, obstacle_ids: Dictionary) -> Dictionary:
	var start_id := WorldRules.cell_id(size - 1, 0)
	var visited := {}
	var queue: Array = []
	if not obstacle_ids.has(start_id):
		visited[start_id] = true
		queue.append(start_id)
	var index := 0
	while index < queue.size():
		var id: String = queue[index]
		var pos := WorldRules.parse_cell_id(id)
		for next_id: String in _adjacent_ids(pos.y, pos.x, size):
			if visited.has(next_id) or obstacle_ids.has(next_id):
				continue
			visited[next_id] = true
			queue.append(next_id)
		index += 1
	return visited

static func _count_monotonic_routes(size: int, obstacle_ids: Dictionary, cap: int = 99) -> int:
	var counts: Array = []
	for row in range(size):
		counts.append([])
		for _col in range(size):
			counts[row].append(0)
	if obstacle_ids.has(WorldRules.cell_id(size - 1, 0)):
		return 0
	counts[size - 1][0] = 1
	for progress in range((size - 1) * 2 + 1):
		for row in range(size - 1, -1, -1):
			for col in range(size):
				if WorldRules.cell_progress(row, col, size) != progress:
					continue
				var count := int(counts[row][col])
				if count == 0:
					continue
				for next in [Vector2i(col, row - 1), Vector2i(col + 1, row)]:
					if next.y < 0 or next.x >= size:
						continue
					if obstacle_ids.has(WorldRules.cell_id(next.y, next.x)):
						continue
					counts[next.y][next.x] = min(cap, int(counts[next.y][next.x]) + count)
	return int(counts[0][size - 1])

static func _is_fixed_type(type: String) -> bool:
	return ["START", "BOSS", "OBSTACLE"].has(type)

static func _count_type(types_by_id: Dictionary, type: String) -> int:
	var count := 0
	for id in types_by_id.keys():
		if str(types_by_id[id]) == type:
			count += 1
	return count

static func _can_place_type(types_by_id: Dictionary, id: String, type: String, size: int = 9) -> bool:
	if id == "" or _is_fixed_type(str(types_by_id.get(id, ""))) or str(types_by_id.get(id, "")) != "EMPTY":
		return false
	var spacing := int(TYPE_SPACING.get(type, 1))
	if spacing <= 1:
		return true
	for occupied_id in types_by_id.keys():
		if str(types_by_id[occupied_id]) == type and _id_distance(id, str(occupied_id)) < spacing:
			return false
	return true

static func _set_type(types_by_id: Dictionary, id: String, type: String) -> bool:
	if id == "" or _is_fixed_type(str(types_by_id.get(id, ""))) or str(types_by_id.get(id, "")) != "EMPTY":
		return false
	types_by_id[id] = type
	return true

static func _main_combat_slots(main_path: Array, count: int) -> Array:
	var usable := main_path.slice(2, main_path.size() - 1)
	var result: Array = []
	for index in range(count):
		var ratio := float(index + 1) / float(count + 1)
		var slot_index: int = min(usable.size() - 1, max(0, int(round(ratio * float(usable.size() - 1)))))
		result.append(usable[slot_index])
	return result

static func _is_monotonic_shortest_path(path: Array, size: int) -> bool:
	if path.size() != (size - 1) * 2 + 1:
		return false
	if str(path[0]) != WorldRules.cell_id(size - 1, 0) or str(path[path.size() - 1]) != WorldRules.cell_id(0, size - 1):
		return false
	for index in range(1, path.size()):
		var previous := WorldRules.parse_cell_id(str(path[index - 1]))
		var current := WorldRules.parse_cell_id(str(path[index]))
		var moved_up := current.y == previous.y - 1 and current.x == previous.x
		var moved_right := current.y == previous.y and current.x == previous.x + 1
		if not moved_up and not moved_right:
			return false
	return true

static func _region_id_for_cell(row: int, col: int, chapter: int, seed: int, template: Dictionary) -> String:
	var best_anchor: Dictionary = template.get("region_anchors", [])[0]
	var best_score: float = INF
	for anchor: Dictionary in template.get("region_anchors", []):
		var distance: int = abs(row - int(anchor.get("row", 0))) + abs(col - int(anchor.get("col", 0)))
		var noise := (_stable_noise("%d:%d:%d:%d:%s" % [seed, chapter, row, col, str(anchor.get("region_id", ""))]) - 0.5) * 1.35
		var score := float(distance) / float(anchor.get("spread", 1.0)) + noise - float(anchor.get("bias", 0.0))
		if score < best_score:
			best_score = score
			best_anchor = anchor
	return str(best_anchor.get("region_id", "OLD_TOWN"))

static func _stable_noise(value: String) -> float:
	return float(_hash_string(value) % 1000) / 1000.0

static func _hash_string(value: String) -> int:
	var hash := 2166136261
	for index in range(value.length()):
		hash = int(hash ^ value.unicode_at(index))
		hash = int((hash * 16777619) & 0xffffffff)
	return hash

static func _id_distance(a: String, b: String) -> int:
	var pa := WorldRules.parse_cell_id(a)
	var pb := WorldRules.parse_cell_id(b)
	return abs(pa.y - pb.y) + abs(pa.x - pb.x)

static func _content_id(chapter: int, row: int, col: int, type: String, region_id: String, elite_effect_id: String, boss_id: String) -> String:
	var suffix := elite_effect_id.to_lower() if elite_effect_id != "" else (boss_id.to_lower() if boss_id != "" else "base")
	return "chapter-%d:cell-%d-%d:%s:%s:%s" % [chapter, row, col, type.to_lower(), region_id.to_lower(), suffix]

static func _pick_elite_effect(random: SeededRandom) -> String:
	var ids: Array = ContentDB.world_map_content().get("elite_effects", {}).keys()
	if ids.is_empty():
		return ""
	return str(ids[random.index(ids.size())])

static func _boss_id(chapter: int) -> String:
	var bosses: Dictionary = ContentDB.world_map_content().get("bosses", {})
	var boss: Dictionary = bosses.get(str(chapter), bosses.get(chapter, {}))
	return str(boss.get("id", ""))

static func _starting_map_gold(hero_id: String) -> int:
	var hero_trait: Dictionary = ContentDB.world_map_content().get("hero_map_traits", {}).get(hero_id, {})
	return int(hero_trait.get("startingMapGold", hero_trait.get("starting_map_gold", 0)))
