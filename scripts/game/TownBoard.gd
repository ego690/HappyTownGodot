extends Panel

signal cell_clicked(cell_idx: int)
signal hover_cell_changed(cell_idx: int)

const GeometryLib := preload("res://scripts/logic/Geometry.gd")
const CellStateLib := preload("res://scripts/logic/CellState.gd")
const CoinRulesLib := preload("res://scripts/game/CoinRules.gd")
const CustomerEngineLib := preload("res://scripts/game/CustomerEngine.gd")
const FALLBACK_GRID_ROWS := 5
const FALLBACK_GRID_COLS := 7
const CELL_GAP := 8.0
const MAX_BOARD_EFFECTS := 72
const VISITOR_VARIANT_COUNT := 8
const VISITOR_BASE_PATH := "res://assets/visitors/visitor-%02d.png"
const VISITOR_CONSUMING_PATH := "res://assets/visitors/visitor-consuming-%02d.png"
const VISITOR_LEAVING_PATH := "res://assets/visitors/visitor-leaving-%02d.png"
const VISITOR_SATISFIED_PATH := "res://assets/visitors/visitor-satisfied.png"
const VISITOR_DISSATISFIED_PATH := "res://assets/visitors/visitor-dissatisfied.png"
const COIN_GOLD_PATH := "res://assets/effects/coin-gold.png"
const COIN_SILVER_PATH := "res://assets/effects/coin-silver.png"
const COIN_COPPER_PATH := "res://assets/effects/coin-copper.png"
const EFFECT_BUILD_PATH := "res://assets/effects/build-placement-pop.png"
const EFFECT_SPARK_PATH := "res://assets/effects/electric-spark.png"
const EFFECT_FIREWORKS_PATH := "res://assets/effects/fireworks.png"
const EFFECT_DUST_PATH := "res://assets/effects/demolition-dust.png"
const GRASS_TILE_PATH := "res://assets/tiles/grass.png"
const LOCKED_TILE_PATH := "res://assets/tiles/unbuildable.png"

var initial_cells: Array = []
var buildable_cells: Array = []
var initial_lookup: Dictionary = {}
var buildable_lookup: Dictionary = {}
var grid: Array = []
var cell_rects: Dictionary = {}
var selected_blueprint_id: String = ""
var texture_cache: Dictionary = {}
var service_progress: Dictionary = {}
var expand_mode: bool = false
var demolish_mode: bool = false
var hover_cell_idx: int = -1
var board_effects: Array[Dictionary] = []
var coins: Array = []
var coin_sequence: int = 0
var board_bounds: Rect2 = Rect2()
var _last_service_coin_key: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_load_level_shape()
	resized.connect(func() -> void: queue_redraw())
	GameState.grid_changed.connect(func(next_grid: Array) -> void:
		grid = next_grid
		queue_redraw()
	)
	GameState.selected_blueprint_changed.connect(func(building_id: String) -> void:
		selected_blueprint_id = building_id
		queue_redraw()
	)
	GameState.service_progress_changed.connect(func(progress: Dictionary) -> void:
		service_progress = progress
		queue_redraw()
	)
	grid = GameState.run_state.get("grid", [])

func _load_level_shape() -> void:
	var day: int = int(GameState.run_state.get("day", 1))
	var level: Dictionary = ContentDB.level_for_day(day, false)
	initial_cells = level.get("initialCells", level.get("initial_cells", []))
	buildable_cells = level.get("buildableCells", level.get("buildable_cells", []))
	if buildable_cells.is_empty():
		buildable_cells = range(int(ContentDB.constants.get("total_cells", 35)))
	if initial_cells.is_empty():
		initial_cells = [9, 10, 11, 16, 17, 18, 23, 24, 25]
	initial_lookup.clear()
	buildable_lookup.clear()
	for cell_idx: Variant in initial_cells:
		initial_lookup[int(cell_idx)] = true
	for cell_idx: Variant in buildable_cells:
		buildable_lookup[int(cell_idx)] = true
	queue_redraw()

func _draw() -> void:
	cell_rects.clear()
	var grid_rows: int = int(ContentDB.constants.get("grid_rows", FALLBACK_GRID_ROWS))
	var grid_cols: int = int(ContentDB.constants.get("grid_cols", FALLBACK_GRID_COLS))
	var available: Vector2 = get_size() - Vector2(40.0, 50.0)
	var cell_size: float = min(
		(available.x - CELL_GAP * float(grid_cols - 1)) / float(grid_cols),
		(available.y - CELL_GAP * float(grid_rows - 1)) / float(grid_rows)
	)
	cell_size = max(28.0, cell_size)
	var board_size: Vector2 = Vector2(
		cell_size * grid_cols + CELL_GAP * float(grid_cols - 1),
		cell_size * grid_rows + CELL_GAP * float(grid_rows - 1)
	)
	var origin: Vector2 = Vector2((get_size().x - board_size.x) * 0.5, 20.0)
	board_bounds = Rect2(origin - Vector2(14, 14), board_size + Vector2(28, 28))

	draw_rect(board_bounds, Color(0.94, 0.88, 0.72, 1.0), true)
	draw_rect(board_bounds, Color(0.42, 0.57, 0.47, 0.55), false, 3.0)
	_draw_roads(origin, cell_size, grid_rows, grid_cols)
	_draw_doom_line_indicators()

	for row in range(grid_rows):
		for col in range(grid_cols):
			var idx: int = GeometryLib.cell_index(row, col)
			var rect: Rect2 = GeometryLib.cell_rect(idx, origin, cell_size, CELL_GAP)
			cell_rects[idx] = rect
			var fill: Color = _cell_color(idx)
			_draw_cell_base(idx, rect, fill)
			draw_rect(rect, Color(0.31, 0.48, 0.38, 0.38), false, 2.0)
			_draw_cell_content(idx, rect)
	_draw_board_effects()
	_draw_coins()
	_draw_hover_preview()
	_draw_service_feedback()

func _cell_color(idx: int) -> Color:
	var cell: Variant = grid[idx] if idx >= 0 and idx < grid.size() else "VOID"
	if CellStateLib.is_built(cell):
		if demolish_mode:
			var origin_idx: int = TownRules.building_origin_index(idx, grid)
			var check: Dictionary = TownRules.can_demolish_cell(idx, grid)
			if bool(check.get("ok", false)):
				return Color(0.96, 0.62, 0.52, 1.0)
			if origin_idx >= 0:
				return Color(0.78, 0.67, 0.63, 1.0)
		if CellStateLib.is_footprint_part(cell):
			return Color(0.91, 0.7, 0.36, 1.0)
		return Color(0.96, 0.78, 0.38, 1.0)
	if CellStateLib.is_locked(cell):
		if expand_mode and GameState.is_cell_expandable(idx):
			if int(GameState.run_state.get("gold", 0)) >= GameState.get_expansion_cost():
				return Color(0.72, 0.9, 0.5, 1.0)
			return Color(0.88, 0.74, 0.62, 1.0)
		return Color(0.74, 0.8, 0.74, 1.0)
	if CellStateLib.is_void(cell):
		return Color(0.58, 0.72, 0.78, 0.45)
	if selected_blueprint_id != "" and initial_lookup.has(idx):
		return Color(0.68, 0.9, 0.52, 1.0)
	if CellStateLib.is_empty(cell):
		return Color(0.61, 0.82, 0.44, 1.0)
	if buildable_lookup.has(idx):
		return Color(0.79, 0.88, 0.68, 1.0)
	return Color(0.58, 0.72, 0.78, 0.45)

func _draw_cell_base(idx: int, rect: Rect2, fill: Color) -> void:
	var cell: Variant = grid[idx] if idx >= 0 and idx < grid.size() else "VOID"
	var texture_path: String = LOCKED_TILE_PATH if CellStateLib.is_locked(cell) or CellStateLib.is_void(cell) else GRASS_TILE_PATH
	var texture: Texture2D = _texture_from_path(texture_path)
	if texture:
		draw_texture_rect(texture, rect, false)
		var tint_alpha: float = 0.22
		if CellStateLib.is_built(cell):
			tint_alpha = 0.12
		elif CellStateLib.is_locked(cell) or CellStateLib.is_void(cell):
			tint_alpha = 0.36
		draw_rect(rect, Color(fill.r, fill.g, fill.b, tint_alpha), true)
	else:
		draw_rect(rect, fill, true)
	if CellStateLib.is_locked(cell):
		draw_rect(rect, Color(0.42, 0.52, 0.52, 0.26), true)
	elif CellStateLib.is_void(cell):
		draw_rect(rect, Color(0.36, 0.62, 0.78, 0.38), true)

func _draw_cell_content(idx: int, rect: Rect2) -> void:
	var cell: Variant = grid[idx] if idx >= 0 and idx < grid.size() else "VOID"
	var label: String = ""
	if CellStateLib.is_built(cell):
		var building_id: String = str(cell.get("id", ""))
		var building: Dictionary = ContentDB.building(building_id)
		if demolish_mode:
			var check: Dictionary = TownRules.can_demolish_cell(idx, grid)
			label = "REMOVE" if bool(check.get("ok", false)) else "FIXED"
		elif CellStateLib.is_footprint_part(cell):
			label = "AREA"
		else:
			var texture: Texture2D = _building_texture(building_id)
			if texture:
				var image_rect: Rect2 = _building_image_rect(texture, rect, building)
				draw_texture_rect(texture, image_rect, false)
			if _is_buff_building(building):
				_draw_buff_indicator(rect, building)
			label = str(building.get("name", building_id))
	elif CellStateLib.is_locked(cell):
		label = "CLEAR" if expand_mode and GameState.is_cell_expandable(idx) else "LOCK"
	elif CellStateLib.is_void(cell):
		label = ""
	var font: Font = get_theme_default_font()
	var font_size: int = 12
	if label != "":
		var text_color := Color(0.16, 0.27, 0.22, 1.0)
		var text_y := rect.position.y + rect.size.y - 18.0
		if CellStateLib.is_built(cell):
			draw_rect(Rect2(rect.position.x + 4.0, text_y - 2.0, rect.size.x - 8.0, 18.0), Color(1.0, 0.96, 0.78, 0.82), true)
		draw_string(font, Vector2(rect.position.x + 8.0, text_y + 12.0), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 16.0, font_size, text_color)

func _building_image_rect(texture: Texture2D, rect: Rect2, building: Dictionary) -> Rect2:
	var texture_size: Vector2 = texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return rect.grow(-6.0)
	var max_size := Vector2(rect.size.x * 1.12, rect.size.y * 1.12)
	var scale: float = min(max_size.x / texture_size.x, max_size.y / texture_size.y)
	if bool(building.get("is_buff", building.get("isBuff", false))):
		scale *= 0.96
	var draw_size: Vector2 = texture_size * scale
	var pos := Vector2(
		rect.get_center().x - draw_size.x * 0.5,
		rect.position.y + rect.size.y * 0.48 - draw_size.y * 0.5
	)
	return Rect2(pos, draw_size)

func _draw_roads(origin: Vector2, cell_size: float, grid_rows: int, grid_cols: int) -> void:
	if grid_rows <= 0 or grid_cols <= 0:
		return
	var road_color := Color(0.83, 0.74, 0.58, 0.82)
	var road_edge := Color(0.58, 0.47, 0.33, 0.2)
	var center_row: int = grid_rows / 2
	var center_col: int = grid_cols / 2
	var y: float = origin.y + float(center_row) * (cell_size + CELL_GAP) + cell_size * 0.5
	var x: float = origin.x + float(center_col) * (cell_size + CELL_GAP) + cell_size * 0.5
	var road_width: float = max(10.0, CELL_GAP + cell_size * 0.12)
	var horizontal := Rect2(origin.x - 8.0, y - road_width * 0.5, float(grid_cols) * cell_size + float(grid_cols - 1) * CELL_GAP + 16.0, road_width)
	var vertical := Rect2(x - road_width * 0.5, origin.y - 8.0, road_width, float(grid_rows) * cell_size + float(grid_rows - 1) * CELL_GAP + 16.0)
	draw_rect(horizontal, road_color, true)
	draw_rect(vertical, road_color, true)
	draw_line(Vector2(horizontal.position.x, y), Vector2(horizontal.position.x + horizontal.size.x, y), road_edge, 2.0)
	draw_line(Vector2(x, vertical.position.y), Vector2(x, vertical.position.y + vertical.size.y), road_edge, 2.0)

func _draw_buff_indicator(rect: Rect2, building: Dictionary) -> void:
	var has_speed: bool = not building.get("speed_aura", building.get("speedAura", [])).is_empty()
	var has_income: bool = not building.get("income_aura", building.get("incomeAura", [])).is_empty()
	var dot_color := Color(0.28, 0.65, 0.92, 0.94) if has_speed else Color(0.98, 0.78, 0.22, 0.94)
	if has_income and has_speed:
		dot_color = Color(0.56, 0.48, 0.92, 0.94)
	var center := rect.position + Vector2(rect.size.x - 14.0, 14.0)
	draw_circle(center, 9.0, Color(1.0, 0.96, 0.78, 0.92))
	draw_circle(center, 6.2, dot_color)
	draw_arc(center, 9.0, 0.0, TAU, 18, Color(0.33, 0.35, 0.28, 0.38), 1.2)

func _is_buff_building(building: Dictionary) -> bool:
	return bool(building.get("is_buff", building.get("isBuff", false))) or not building.get("income_aura", building.get("incomeAura", [])).is_empty() or not building.get("speed_aura", building.get("speedAura", [])).is_empty()

func _draw_hover_preview() -> void:
	if hover_cell_idx < 0 or not _allows_board_actions():
		return
	if expand_mode or demolish_mode:
		if not cell_rects.has(hover_cell_idx):
			return
		draw_rect(cell_rects[hover_cell_idx].grow(-3.0), Color(1.0, 1.0, 1.0, 0.34), false, 3.0)
		return
	if selected_blueprint_id == "":
		return
	var building: Dictionary = ContentDB.building(selected_blueprint_id)
	var preview_cells: Array[int] = TownRules.footprint_cells(building, hover_cell_idx)
	var can_place: bool = TownRules.can_place_building_at(building, hover_cell_idx, grid)
	if preview_cells.is_empty() and cell_rects.has(hover_cell_idx):
		preview_cells = [hover_cell_idx]
	var fill_color := Color(0.64, 0.93, 0.42, 0.34) if can_place else Color(1.0, 0.24, 0.18, 0.34)
	var line_color := Color(0.2, 0.52, 0.12, 0.86) if can_place else Color(0.78, 0.05, 0.04, 0.88)
	for cell_idx: int in preview_cells:
		if not cell_rects.has(cell_idx):
			continue
		var rect: Rect2 = cell_rects[cell_idx].grow(-4.0)
		draw_rect(rect, fill_color, true)
		draw_rect(rect, line_color, false, 3.0)

func _building_texture(building_id: String) -> Texture2D:
	if texture_cache.has(building_id):
		return texture_cache[building_id]
	var path: String = ContentDB.building_asset_path(building_id, "tile")
	if path == "":
		texture_cache[building_id] = null
		return null
	var texture: Texture2D = load(path)
	texture_cache[building_id] = texture
	return texture

func _draw_service_feedback() -> void:
	if service_progress.is_empty():
		return
	if GameState.run_state.get("phase", "PREP") != "SIM":
		return
	var progress: float = float(service_progress.get("progress", 0.0))
	var visitors: Array = service_progress.get("visitors", [])
	var drawn: int = 0
	for visitor: Dictionary in visitors:
		if drawn >= 42:
			break
		var start_time: float = float(visitor.get("start_time", 0.0))
		var leave_time: float = float(visitor.get("leave_time", 1.0))
		if progress < start_time or progress > leave_time + 0.06:
			continue
		var idx: int = int(visitor.get("cell_idx", -1))
		if not cell_rects.has(idx):
			continue
		var rect: Rect2 = cell_rects[idx]
		_maybe_spawn_coin_for_visitor(visitor, rect, progress)
		_draw_visitor(visitor, rect, progress)
		drawn += 1

func _draw_visitor(visitor: Dictionary, rect: Rect2, progress: float) -> void:
	var start_time: float = float(visitor.get("start_time", 0.0))
	var arrival_time: float = float(visitor.get("arrival_time", 0.5))
	var leave_time: float = float(visitor.get("leave_time", 1.0))
	var lane: int = int(visitor.get("lane", 0))
	var center: Vector2 = rect.get_center()
	var route: Array[Vector2] = CustomerEngineLib.arrays_to_points(visitor.get("route", []))
	var exit_route: Array[Vector2] = CustomerEngineLib.arrays_to_points(visitor.get("exit_route", []))
	var door: Vector2 = CustomerEngineLib.cell_door_point(rect, int(visitor.get("cell_idx", 0)))
	var visitor_pos: Vector2
	var coin_alpha: float = 0.0
	if progress <= arrival_time:
		var t: float = inverse_lerp(start_time, arrival_time, progress)
		visitor_pos = CustomerEngineLib.sample_route(route, clamp(t, 0.0, 1.0)) if not route.is_empty() else center.lerp(door, clamp(t, 0.0, 1.0))
	elif progress <= leave_time:
		var t: float = inverse_lerp(arrival_time, leave_time, progress)
		visitor_pos = door.lerp(door + Vector2(8.0, 2.0), clamp(t, 0.0, 1.0))
		coin_alpha = 1.0 - abs(0.5 - clamp(t, 0.0, 1.0)) * 1.2
	else:
		var t: float = inverse_lerp(leave_time, leave_time + 0.06, progress)
		visitor_pos = CustomerEngineLib.sample_route(exit_route, clamp(t, 0.0, 1.0)) if not exit_route.is_empty() else door.lerp(rect.position + Vector2(rect.size.x * 1.18, rect.size.y * 0.5), clamp(t, 0.0, 1.0))
	var bob: float = sin(progress * TAU * 7.0 + float(lane)) * 3.0
	visitor_pos.y += bob
	var source: String = str(visitor.get("source", "BUILDING"))
	var visitor_texture: Texture2D = _visitor_texture(visitor, progress, arrival_time, leave_time)
	if visitor_texture:
		var scale: float = 0.18 if source != "FLYER" else 0.2
		var sprite_size: Vector2 = visitor_texture.get_size() * scale
		var sprite_rect := Rect2(visitor_pos - Vector2(sprite_size.x * 0.5, sprite_size.y * 0.82), sprite_size)
		draw_texture_rect(visitor_texture, sprite_rect, false)
	else:
		var body_color: Color = Color(0.2, 0.45, 0.9, 0.92) if source != "FLYER" else Color(0.22, 0.64, 0.48, 0.92)
		draw_circle(visitor_pos, 8.0, body_color)
		draw_circle(visitor_pos + Vector2(0, -6), 3.8, Color(1.0, 0.86, 0.62, 0.95))
	if coin_alpha > 0.0:
		var coin_pos: Vector2 = door + Vector2(rect.size.x * 0.2, -rect.size.y * 0.28 - coin_alpha * 12.0)
		draw_circle(coin_pos, 7.0, Color(1.0, 0.78, 0.18, coin_alpha))
		draw_arc(coin_pos, 7.0, 0.0, TAU, 16, Color(0.58, 0.36, 0.08, coin_alpha), 2.0)
		_draw_income_pop(visitor, coin_pos + Vector2(14.0, -2.0), coin_alpha)

func _maybe_spawn_coin_for_visitor(visitor: Dictionary, rect: Rect2, progress: float) -> void:
	var arrival_time: float = float(visitor.get("arrival_time", 0.5))
	var leave_time: float = float(visitor.get("leave_time", 1.0))
	if progress < arrival_time or progress > leave_time:
		return
	var coin_key: String = str(visitor.get("visitor_id", visitor.get("id", "")))
	if coin_key == "" or coin_key == _last_service_coin_key:
		return
	for coin: Dictionary in coins:
		if str(coin.get("source_visitor_id", "")) == coin_key:
			return
	var lane: int = int(visitor.get("lane", 0))
	var door: Vector2 = CustomerEngineLib.cell_door_point(rect, int(visitor.get("cell_idx", 0)))
	var position: Vector2 = door + Vector2(rect.size.x * 0.18, -rect.size.y * 0.25)
	var velocity: Vector2 = Vector2(float((lane % 5) - 2) * 18.0, -110.0 - float(lane % 4) * 18.0)
	coin_sequence += 1
	var coin: Dictionary = CoinRulesLib.create_coin("coin_%d" % coin_sequence, int(visitor.get("income_per_visit", visitor.get("income", 1))), position, velocity)
	coin["source_visitor_id"] = coin_key
	coins.append(coin)
	coins = CoinRulesLib.cap_visible(coins)
	_last_service_coin_key = coin_key
	AudioService.play_sfx("sfx_coin_throw")

func _draw_coins() -> void:
	for coin: Dictionary in coins:
		var position: Vector2 = coin.get("position", Vector2.ZERO)
		var value: int = int(coin.get("value", 0))
		var radius: float = 6.0 + min(5.0, float(value) * 0.08)
		var coin_texture: Texture2D = _coin_texture(value)
		if coin_texture:
			var size := Vector2(radius * 3.0, radius * 3.0)
			draw_texture_rect(coin_texture, Rect2(position - size * 0.5, size), false)
		else:
			draw_circle(position + Vector2(1.5, 2.0), radius, Color(0.5, 0.34, 0.08, 0.18))
			draw_circle(position, radius, Color(1.0, 0.77, 0.18, 0.96))
			draw_arc(position, radius, 0.0, TAU, 18, Color(0.58, 0.36, 0.08, 0.85), 1.6)
			draw_line(position + Vector2(-radius * 0.35, 0.0), position + Vector2(radius * 0.35, 0.0), Color(1.0, 0.94, 0.48, 0.8), 1.2)

func _draw_income_pop(event: Dictionary, position: Vector2, alpha: float) -> void:
	var income_per_visit: int = int(event.get("income_per_visit", event.get("income", 0)))
	var bonus_income: int = int(event.get("bonus_income", 0))
	if income_per_visit <= 0:
		return
	var label: String = "+%d" % income_per_visit
	if bonus_income > 0:
		label += "  (+%d)" % bonus_income
	var font: Font = get_theme_default_font()
	var font_size: int = 13
	var label_width: float = max(44.0, font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x + 14.0)
	var bubble: Rect2 = Rect2(position.x - label_width * 0.5, position.y - 15.0, label_width, 22.0)
	draw_rect(bubble, Color(1.0, 0.96, 0.78, 0.84 * alpha), true)
	draw_rect(bubble, Color(0.58, 0.42, 0.16, 0.45 * alpha), false, 1.0)
	draw_string(font, Vector2(bubble.position.x + 7.0, bubble.position.y + 16.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(0.22, 0.35, 0.22, alpha))

func spawn_build_effect(cell_idx: int) -> void:
	_spawn_board_effect("build", cell_idx, 0.42)

func spawn_demolition_effect(cell_idx: int) -> void:
	_spawn_board_effect("demolish", cell_idx, 0.5)

func spawn_spark_effect(cell_idx: int) -> void:
	_spawn_board_effect("spark", cell_idx, 0.48)

func spawn_firework_effect(cell_idx: int = -1) -> void:
	if cell_idx >= 0:
		_spawn_board_effect("firework", cell_idx, 0.9)
		return
	var centers: Array[int] = [10, 17, 24]
	for idx: int in centers:
		_spawn_board_effect("firework", idx, 0.9)

func _spawn_board_effect(kind: String, cell_idx: int, duration: float) -> void:
	if cell_idx < 0:
		return
	if board_effects.size() >= MAX_BOARD_EFFECTS:
		board_effects.pop_front()
	board_effects.append({
		"kind": kind,
		"cell_idx": cell_idx,
		"elapsed": 0.0,
		"duration": duration,
	})
	queue_redraw()

func _draw_board_effects() -> void:
	for effect: Dictionary in board_effects:
		var cell_idx: int = int(effect.get("cell_idx", -1))
		if not cell_rects.has(cell_idx):
			continue
		var rect: Rect2 = cell_rects[cell_idx]
		var duration: float = max(0.01, float(effect.get("duration", 0.45)))
		var t: float = clampf(float(effect.get("elapsed", 0.0)) / duration, 0.0, 1.0)
		if str(effect.get("kind", "")) == "build":
			_draw_build_pop(rect, t)
		elif str(effect.get("kind", "")) == "spark":
			_draw_spark_effect(rect, t)
		elif str(effect.get("kind", "")) == "firework":
			_draw_firework_effect(rect, t)
		else:
			_draw_demolition_dust(rect, t)

func _draw_build_pop(rect: Rect2, t: float) -> void:
	var alpha: float = 1.0 - t
	var center: Vector2 = rect.get_center()
	var radius: float = lerpf(rect.size.x * 0.12, rect.size.x * 0.46, t)
	_draw_effect_texture(EFFECT_BUILD_PATH, rect.grow(rect.size.x * 0.12), alpha)
	draw_arc(center, radius, -PI * 0.15, TAU - PI * 0.15, 28, Color(1.0, 0.88, 0.28, alpha), 4.0)
	for i in range(6):
		var angle: float = TAU * float(i) / 6.0
		var start: Vector2 = center + Vector2(cos(angle), sin(angle)) * radius * 0.55
		var end: Vector2 = center + Vector2(cos(angle), sin(angle)) * radius
		draw_line(start, end, Color(1.0, 0.72, 0.22, alpha), 2.0)

func _draw_demolition_dust(rect: Rect2, t: float) -> void:
	var alpha: float = 1.0 - t
	var center: Vector2 = rect.get_center()
	var dust_color := Color(0.72, 0.64, 0.5, 0.58 * alpha)
	_draw_effect_texture(EFFECT_DUST_PATH, rect.grow(rect.size.x * 0.18), 0.72 * alpha)
	for i in range(7):
		var angle: float = TAU * float(i) / 7.0
		var distance: float = lerpf(rect.size.x * 0.08, rect.size.x * 0.36, t)
		var pos: Vector2 = center + Vector2(cos(angle), sin(angle) * 0.72) * distance
		draw_circle(pos, lerpf(8.0, 16.0, t) * (0.72 + float(i % 3) * 0.12), dust_color)
	draw_rect(rect.grow(-8.0), Color(0.42, 0.32, 0.24, 0.16 * alpha), false, 3.0)

func _draw_spark_effect(rect: Rect2, t: float) -> void:
	var alpha: float = 1.0 - t
	var center: Vector2 = rect.get_center()
	_draw_effect_texture(EFFECT_SPARK_PATH, rect.grow(rect.size.x * 0.08), 0.78 * alpha)
	for i in range(8):
		var angle: float = TAU * float(i) / 8.0
		var distance: float = lerpf(rect.size.x * 0.08, rect.size.x * 0.34, t)
		var pos: Vector2 = center + Vector2(cos(angle), sin(angle)) * distance
		draw_circle(pos, lerpf(3.0, 6.0, 1.0 - t), Color(1.0, 0.85, 0.25, alpha))

func _draw_firework_effect(rect: Rect2, t: float) -> void:
	var alpha: float = 1.0 - t
	var center: Vector2 = rect.get_center() + Vector2(0, -rect.size.y * 0.2)
	_draw_effect_texture(EFFECT_FIREWORKS_PATH, rect.grow(rect.size.x * 0.28), 0.86 * alpha)
	var colors: Array[Color] = [
		Color(1.0, 0.72, 0.22, alpha),
		Color(0.24, 0.66, 0.95, alpha),
		Color(0.36, 0.82, 0.46, alpha),
	]
	for i in range(14):
		var angle: float = TAU * float(i) / 14.0
		var distance: float = lerpf(4.0, rect.size.x * 0.42, t)
		var pos: Vector2 = center + Vector2(cos(angle), sin(angle)) * distance
		var color: Color = colors[i % colors.size()]
		draw_line(center.lerp(pos, 0.55), pos, color, 2.0)
		draw_circle(pos, lerpf(4.0, 1.0, t), color)

func _visitor_texture(visitor: Dictionary, progress: float, arrival_time: float, leave_time: float) -> Texture2D:
	var path: String = ""
	if progress > leave_time + 0.035:
		path = VISITOR_SATISFIED_PATH
	elif progress > leave_time:
		path = VISITOR_LEAVING_PATH % _stable_visitor_variant(visitor)
	elif progress >= arrival_time:
		path = VISITOR_CONSUMING_PATH % _stable_visitor_variant(visitor)
	else:
		path = VISITOR_BASE_PATH % _stable_visitor_variant(visitor)
	return _texture_from_path(path)

func _stable_visitor_variant(visitor: Dictionary) -> int:
	var key: String = "%s:%s:%s" % [
		str(visitor.get("visitor_id", visitor.get("id", ""))),
		str(visitor.get("building_id", "")),
		str(visitor.get("lane", 0)),
	]
	var hash_value: int = abs(key.hash())
	return hash_value % VISITOR_VARIANT_COUNT + 1

func _coin_texture(value: int) -> Texture2D:
	if value >= 30:
		return _texture_from_path(COIN_GOLD_PATH)
	if value >= 10:
		return _texture_from_path(COIN_SILVER_PATH)
	return _texture_from_path(COIN_COPPER_PATH)

func _draw_effect_texture(path: String, rect: Rect2, alpha: float) -> void:
	var texture: Texture2D = _texture_from_path(path)
	if texture == null:
		return
	draw_texture_rect(texture, rect, false, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)))

func _texture_from_path(path: String) -> Texture2D:
	if texture_cache.has(path):
		return texture_cache[path]
	if not ResourceLoader.exists(path):
		texture_cache[path] = null
		return null
	var texture: Texture2D = load(path)
	texture_cache[path] = texture
	return texture

func _draw_doom_line_indicators() -> void:
	var level: Dictionary = ContentDB.level_for_day(int(GameState.run_state.get("day", 1)), false)
	var effects: Array = level.get("scenarioEffects", level.get("scenario_effects", []))
	if effects.is_empty() and typeof(level.get("scenarioEffect", level.get("scenario_effect", null))) == TYPE_DICTIONARY:
		effects = [level.get("scenarioEffect", level.get("scenario_effect", {}))]
	for effect: Dictionary in effects:
		if str(effect.get("type", "")) != "DOOM_LINE":
			continue
		for idx in range(grid.size()):
			if not TownRules.is_cell_on_doom_line(idx, effect):
				continue
			if not cell_rects.has(idx):
				continue
			var rect: Rect2 = cell_rects[idx]
			draw_rect(rect.grow(-3.0), Color(0.9, 0.24, 0.18, 0.16), true)
			draw_line(rect.position + Vector2(6, 6), rect.end - Vector2(6, 6), Color(0.72, 0.14, 0.1, 0.62), 2.0)

func cell_at_global_position(global_pos: Vector2) -> int:
	var local_position: Vector2 = get_global_transform().affine_inverse() * global_pos
	return cell_at_local_position(local_position)

func cell_at_local_position(local_position: Vector2) -> int:
	for idx in cell_rects.keys():
		var rect: Rect2 = cell_rects[idx]
		if rect.has_point(local_position):
			return int(idx)
	return -1

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_set_hover_cell(cell_at_local_position(event.position))
		_collect_coins_near(event.position)
	elif event is InputEventScreenDrag:
		_set_hover_cell(cell_at_local_position(event.position))
		_collect_coins_near(event.position)
	elif event is InputEventScreenTouch:
		_set_hover_cell(cell_at_local_position(event.position) if event.pressed else -1)
		if event.pressed:
			_collect_coins_near(event.position)
			var touch_cell_idx: int = cell_at_local_position(event.position)
			if touch_cell_idx >= 0 and _allows_board_actions():
				cell_clicked.emit(touch_cell_idx)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_collect_coins_near(event.position)
		var cell_idx: int = cell_at_local_position(event.position)
		if cell_idx >= 0 and _allows_board_actions():
			cell_clicked.emit(cell_idx)

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_set_hover_cell(-1)

func _set_hover_cell(cell_idx: int) -> void:
	if hover_cell_idx == cell_idx:
		return
	hover_cell_idx = cell_idx
	hover_cell_changed.emit(hover_cell_idx)
	queue_redraw()

func _allows_board_actions() -> bool:
	var phase: String = str(GameState.run_state.get("phase", "PREP"))
	return phase == "PREP"

func _process(delta: float) -> void:
	if not coins.is_empty():
		var bounds: Rect2 = board_bounds if board_bounds.size != Vector2.ZERO else Rect2(Vector2.ZERO, get_size())
		for idx in range(coins.size()):
			coins[idx] = CoinRulesLib.step_coin(coins[idx], delta, bounds)
		queue_redraw()
	if board_effects.is_empty():
		return
	for i in range(board_effects.size() - 1, -1, -1):
		var effect: Dictionary = board_effects[i]
		effect["elapsed"] = float(effect.get("elapsed", 0.0)) + delta
		if float(effect["elapsed"]) >= float(effect.get("duration", 0.45)):
			board_effects.remove_at(i)
		else:
			board_effects[i] = effect
	queue_redraw()

func _collect_coins_near(local_position: Vector2) -> void:
	if coins.is_empty():
		return
	var result: Dictionary = CoinRulesLib.collect_near(coins, local_position)
	var collected_value: int = int(result.get("collected_value", 0))
	if collected_value <= 0:
		return
	coins = result.get("remaining", [])
	var service: Dictionary = GameState.run_state.get("service", {})
	service["coins_collected_value"] = int(service.get("coins_collected_value", 0)) + collected_value
	service["coins_collected_count"] = int(service.get("coins_collected_count", 0)) + int(result.get("collected_count", 0))
	GameState.run_state["service"] = service
	AudioService.play_sfx("sfx_coin_pickup")
	queue_redraw()
