class_name Geometry
extends RefCounted

static func grid_rows() -> int:
	return int(ContentDB.constants.get("grid_rows", 5))

static func grid_cols() -> int:
	return int(ContentDB.constants.get("grid_cols", 7))

static func total_cells() -> int:
	return int(ContentDB.constants.get("total_cells", grid_rows() * grid_cols()))

static func in_bounds(cell_idx: int) -> bool:
	return cell_idx >= 0 and cell_idx < total_cells()

static func row_col(cell_idx: int) -> Vector2i:
	var cols: int = grid_cols()
	return Vector2i(int(floor(float(cell_idx) / float(cols))), cell_idx % cols)

static func cell_index(row: int, col: int) -> int:
	if row < 0 or row >= grid_rows() or col < 0 or col >= grid_cols():
		return -1
	return row * grid_cols() + col

static func nearby_cell_indices(cell_idx: int, include_diagonal: bool = true) -> Array[int]:
	if not in_bounds(cell_idx):
		return []
	var origin: Vector2i = row_col(cell_idx)
	var result: Array[int] = []
	for row_offset in range(-1, 2):
		for col_offset in range(-1, 2):
			if row_offset == 0 and col_offset == 0:
				continue
			if not include_diagonal and abs(row_offset) + abs(col_offset) != 1:
				continue
			var idx: int = cell_index(origin.x + row_offset, origin.y + col_offset)
			if idx >= 0:
				result.append(idx)
	return result

static func cell_rect(cell_idx: int, origin: Vector2, cell_size: float, cell_gap: float) -> Rect2:
	if not in_bounds(cell_idx):
		return Rect2()
	var coords: Vector2i = row_col(cell_idx)
	return Rect2(
		origin + Vector2(coords.y * (cell_size + cell_gap), coords.x * (cell_size + cell_gap)),
		Vector2(cell_size, cell_size)
	)

static func direction_for_delta(row_diff: int, col_diff: int) -> String:
	if row_diff == 0 and col_diff > 0:
		return "EAST"
	if row_diff == 0 and col_diff < 0:
		return "WEST"
	if col_diff == 0 and row_diff < 0:
		return "NORTH"
	if col_diff == 0 and row_diff > 0:
		return "SOUTH"
	return ""

static func is_in_effect_range(source_idx: int, target_idx: int, mode: String) -> bool:
	if source_idx == target_idx or not in_bounds(source_idx) or not in_bounds(target_idx):
		return false
	var source: Vector2i = row_col(source_idx)
	var target: Vector2i = row_col(target_idx)
	var row_diff: int = target.x - source.x
	var col_diff: int = target.y - source.y
	var manhattan: int = abs(row_diff) + abs(col_diff)
	if mode == "CROSS":
		return manhattan == 1
	if mode == "AROUND":
		return abs(row_diff) <= 1 and abs(col_diff) <= 1
	if mode == "EAST":
		return row_diff == 0 and col_diff > 0
	if mode == "WEST":
		return row_diff == 0 and col_diff < 0
	if mode == "NORTH":
		return col_diff == 0 and row_diff < 0
	if mode == "SOUTH":
		return col_diff == 0 and row_diff > 0
	return false
