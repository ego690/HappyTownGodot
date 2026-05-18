extends Node

const ShopRulesLib := preload("res://scripts/rules/ShopRules.gd")
const MetaProgressLib := preload("res://scripts/rules/MetaProgress.gd")
const RelicEffectsLib := preload("res://scripts/rules/RelicEffects.gd")
const WorldMapGenerationLib := preload("res://scripts/rules/WorldMapGeneration.gd")
const WorldMapRulesLib := preload("res://scripts/rules/WorldMapRules.gd")
const WorldMapRewardsLib := preload("res://scripts/rules/WorldMapRewards.gd")
const GeometryLib := preload("res://scripts/logic/Geometry.gd")
const CellStateLib := preload("res://scripts/logic/CellState.gd")
const CoinRulesLib := preload("res://scripts/game/CoinRules.gd")
const CustomerEngineLib := preload("res://scripts/game/CustomerEngine.gd")

const DEFAULT_PORT := 9501

var port := DEFAULT_PORT
var tcp_server: TCPServer
var clients: Array[StreamPeerTCP] = []
var pending_screenshot_client: StreamPeerTCP = null
var _deferred_release: Vector2 = Vector2.ZERO


func _ready() -> void:
	if OS.get_cmdline_args().has("--script"):
		return
	var config := ConfigFile.new()
	if config.load("res://mcp_ports.cfg") == OK:
		port = config.get_value("mcp", "game_port", DEFAULT_PORT)
	tcp_server = TCPServer.new()
	var err := tcp_server.listen(port, "127.0.0.1")
	if err != OK:
		push_error("MCP Bridge Game: Failed to listen on port %d (error %d)" % [port, err])
	else:
		print("MCP Bridge Game: Listening on 127.0.0.1:%d" % port)
	if DisplayServer.get_name() != "headless":
		RenderingServer.frame_post_draw.connect(_on_frame_post_draw)


func _exit_tree() -> void:
	for client in clients:
		client.disconnect_from_host()
	clients.clear()
	if tcp_server:
		tcp_server.stop()


func _process(_delta: float) -> void:
	if not tcp_server or not tcp_server.is_listening():
		return

	# Accept new connections
	while tcp_server.is_connection_available():
		var peer := tcp_server.take_connection()
		if peer:
			clients.append(peer)

	# Process existing clients
	var to_remove: Array[int] = []
	for i in range(clients.size()):
		var client := clients[i]
		client.poll()
		var status := client.get_status()

		if status == StreamPeerTCP.STATUS_ERROR or status == StreamPeerTCP.STATUS_NONE:
			to_remove.append(i)
			continue

		if status != StreamPeerTCP.STATUS_CONNECTED:
			continue

		if client.get_available_bytes() > 0:
			var data := client.get_utf8_string(client.get_available_bytes())
			if data.length() > 0:
				_handle_request(client, data)

	# Remove disconnected clients (reverse order)
	for i in range(to_remove.size() - 1, -1, -1):
		clients.remove_at(to_remove[i])


func _handle_request(client: StreamPeerTCP, data: String) -> void:
	var json := JSON.new()
	var err := json.parse(data)
	if err != OK:
		_send_response(client, {"error": "Invalid JSON: %s" % json.get_error_message()})
		return

	var request: Dictionary = json.data
	var cmd: String = request.get("cmd", "")

	match cmd:
		"screenshot":
			if DisplayServer.get_name() == "headless":
				_send_response(client, {"error": "Screenshots are unavailable in headless mode"})
				return
			# Defer to frame_post_draw for correct viewport capture
			pending_screenshot_client = client
			# Force a frame draw in case low_processor_mode is active
			RenderingServer.force_draw()
		"get_runtime_tree":
			_send_response(client, _cmd_get_runtime_tree())
		"debug_state":
			_send_response(client, _cmd_debug_state())
		"debug_start_run":
			_send_response(client, _cmd_debug_start_run(str(request.get("hero_id", "MAYOR"))))
		"debug_set_gold":
			_send_response(client, _cmd_debug_set_gold(int(request.get("gold", 0))))
		"debug_set_inventory":
			_send_response(client, _cmd_debug_set_inventory(str(request.get("building_id", "")), int(request.get("count", 0))))
		"debug_set_cell":
			_send_response(client, _cmd_debug_set_cell(int(request.get("cell_idx", -1)), str(request.get("building_id", "")), int(request.get("uses", 0))))
		"debug_select":
			_send_response(client, _cmd_debug_select(str(request.get("building_id", ""))))
		"debug_place":
			_send_response(client, _cmd_debug_place(int(request.get("cell_idx", -1))))
		"debug_expand":
			_send_response(client, _cmd_debug_expand(int(request.get("cell_idx", -1))))
		"debug_demolish":
			_send_response(client, _cmd_debug_demolish(int(request.get("cell_idx", -1))))
		"debug_service":
			_send_response(client, _cmd_debug_service())
		"debug_service_plan":
			_send_response(client, _cmd_debug_service_plan())
		"debug_finish_service":
			_send_response(client, _cmd_debug_finish_service())
		"debug_open_shop":
			_send_response(client, _cmd_debug_open_shop())
		"debug_buy_shop_offer":
			_send_response(client, _cmd_debug_buy_shop_offer(str(request.get("offer_id", ""))))
		"debug_refresh_shop":
			_send_response(client, _cmd_debug_refresh_shop())
		"debug_choose_pack_choice":
			_send_response(client, _cmd_debug_choose_pack_choice(str(request.get("choice_id", ""))))
		"debug_recycle_blueprint":
			_send_response(client, _cmd_debug_recycle_blueprint(str(request.get("building_id", ""))))
		"debug_continue_after_shop":
			_send_response(client, _cmd_debug_continue_after_shop())
		"debug_use_consumable":
			_send_response(client, _cmd_debug_use_consumable(str(request.get("item_id", "")), int(request.get("target_cell_idx", -1))))
		"debug_use_hero_skill":
			_send_response(client, _cmd_debug_use_hero_skill())
		"debug_start_world_run":
			_send_response(client, _cmd_debug_start_world_run(str(request.get("hero_id", "MAYOR")), int(request.get("chapter", 1)), int(request.get("seed", 17))))
		"debug_world_move":
			_send_response(client, _cmd_debug_world_move(str(request.get("cell_id", ""))))
		"debug_world_resolve":
			_send_response(client, _cmd_debug_world_resolve())
		"debug_world_choice":
			_send_response(client, _cmd_debug_world_choice(str(request.get("option_id", ""))))
		"debug_world_complete_encounter":
			_send_response(client, _cmd_debug_world_complete_encounter(bool(request.get("success", true))))
		"debug_unlock_all_meta":
			_send_response(client, _cmd_debug_unlock_all_meta())
		"debug_reset_meta_unlocks":
			_send_response(client, _cmd_debug_reset_meta_unlocks())
		"debug_tick_effects":
			_send_response(client, _cmd_debug_tick_effects(int(request.get("clock_tick", 0))))
		"debug_run_rule_tests":
			_send_response(client, _cmd_debug_run_rule_tests())
		"click":
			var x: float = request.get("x", 0.0)
			var y: float = request.get("y", 0.0)
			_send_response(client, _cmd_click(x, y))
		_:
			_send_response(client, {"error": "Unknown command: %s" % cmd})


func _on_frame_post_draw() -> void:
	if pending_screenshot_client == null:
		return

	var client := pending_screenshot_client
	pending_screenshot_client = null

	var image := get_viewport().get_texture().get_image()
	if not image:
		_send_response(client, {"error": "Failed to capture viewport"})
		return

	var png_bytes := image.save_png_to_buffer()
	var b64 := Marshalls.raw_to_base64(png_bytes)
	_send_response(client, {"ok": true, "image_base64": b64})


func _cmd_click(x: float, y: float) -> Dictionary:
	# Simulate mouse press
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = Vector2(x, y)
	press.global_position = Vector2(x, y)
	press.pressed = true
	get_viewport().push_input(press)
	# Defer the release to next frame so the UI processes the press first
	_deferred_release = Vector2(x, y)
	call_deferred("_send_mouse_release")
	return {"ok": true, "x": x, "y": y}


func _send_mouse_release() -> void:
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = _deferred_release
	release.global_position = _deferred_release
	release.pressed = false
	get_viewport().push_input(release)


func _cmd_get_runtime_tree() -> Dictionary:
	return {"ok": true, "tree": _serialize_node(get_tree().root)}


func _cmd_debug_state() -> Dictionary:
	return {
		"ok": true,
		"profile": GameState.profile,
		"run_state": GameState.run_state,
		"selected_blueprint_id": GameState.selected_blueprint_id,
	}

func _cmd_debug_start_run(hero_id: String) -> Dictionary:
	GameState.start_run(hero_id)
	return {
		"ok": true,
		"hero_id": GameState.run_state.get("hero_id", ""),
		"gold": int(GameState.run_state.get("gold", 0)),
		"phase": GameState.run_state.get("phase", ""),
		"inventory": GameState.run_state.get("inventory", {}),
	}


func _cmd_debug_set_gold(gold: int) -> Dictionary:
	GameState.run_state["gold"] = gold
	return {
		"ok": true,
		"gold": int(GameState.run_state.get("gold", 0)),
	}

func _cmd_debug_set_inventory(building_id: String, count: int) -> Dictionary:
	var inventory: Dictionary = GameState.run_state.get("inventory", {})
	if building_id == "":
		return {"ok": false, "error": "building_id is required"}
	inventory[building_id] = count
	GameState.run_state["inventory"] = inventory
	return {
		"ok": true,
		"inventory": inventory,
	}


func _cmd_debug_set_cell(cell_idx: int, building_id: String, uses: int = 0) -> Dictionary:
	var grid: Array = GameState.run_state.get("grid", [])
	if cell_idx < 0 or cell_idx >= grid.size():
		return {"ok": false, "error": "cell_idx out of range"}
	if building_id == "":
		grid[cell_idx] = null
	else:
		grid[cell_idx] = {
			"id": building_id,
			"uses": uses,
		}
	GameState.run_state["grid"] = grid
	return {
		"ok": true,
		"cell_idx": cell_idx,
		"cell_value": _grid_cell_value(cell_idx),
	}


func _cmd_debug_place(cell_idx: int) -> Dictionary:
	var placed: bool = GameState.place_selected_building(cell_idx, false)
	return {
		"ok": true,
		"placed": placed,
		"run_state": GameState.run_state,
		"selected_blueprint_id": GameState.selected_blueprint_id,
	}


func _cmd_debug_expand(cell_idx: int) -> Dictionary:
	var cost_before: int = GameState.get_expansion_cost()
	var expanded: bool = GameState.expand_cell(cell_idx, false)
	return {
		"ok": true,
		"expanded": expanded,
		"cell_idx": cell_idx,
		"cost_before": cost_before,
		"next_cost": GameState.get_expansion_cost(),
		"gold": int(GameState.run_state.get("gold", 0)),
		"cell_value": _grid_cell_value(cell_idx),
		"tool_progress": GameState.run_state.get("tool_progress", {}),
	}

func _cmd_debug_demolish(cell_idx: int) -> Dictionary:
	var result: Dictionary = GameState.demolish_cell(cell_idx, false)
	result["ok"] = true
	result["gold"] = int(GameState.run_state.get("gold", 0))
	result["run_state"] = GameState.run_state
	result["tool_progress"] = GameState.run_state.get("tool_progress", {})
	return result


func _cmd_debug_select(building_id: String) -> Dictionary:
	GameState.select_blueprint(building_id, false)
	return {
		"ok": true,
		"selected_blueprint_id": GameState.selected_blueprint_id,
	}


func _cmd_debug_service() -> Dictionary:
	var settlement: Dictionary = GameState.run_service_phase()
	return {
		"ok": true,
		"settlement": settlement,
		"phase": GameState.run_state.get("phase", ""),
		"service": _service_summary(GameState.run_state.get("service", {})),
	}


func _cmd_debug_service_plan() -> Dictionary:
	var service: Dictionary = GameState.debug_service_plan()
	return {
		"ok": true,
		"phase": GameState.run_state.get("phase", ""),
		"service": _service_summary(service),
	}


func _cmd_debug_finish_service() -> Dictionary:
	var settlement: Dictionary = GameState.debug_finish_service_immediate()
	return {
		"ok": true,
		"phase": GameState.run_state.get("phase", ""),
		"gold": int(GameState.run_state.get("gold", 0)),
		"settlement": settlement,
		"service": _service_summary(GameState.run_state.get("service", {})),
	}

func _cmd_debug_open_shop() -> Dictionary:
	var shop_state: Dictionary = GameState.open_shop()
	return {
		"ok": not shop_state.is_empty(),
		"phase": GameState.run_state.get("phase", ""),
		"shop": shop_state,
		"gold": int(GameState.run_state.get("gold", 0)),
	}

func _cmd_debug_buy_shop_offer(offer_id: String) -> Dictionary:
	var result: Dictionary = GameState.buy_shop_offer(offer_id, false)
	result["phase"] = GameState.run_state.get("phase", "")
	result["gold"] = int(GameState.run_state.get("gold", 0))
	result["shop"] = GameState.run_state.get("shop", {})
	return result

func _cmd_debug_refresh_shop() -> Dictionary:
	var result: Dictionary = GameState.refresh_shop(false)
	result["phase"] = GameState.run_state.get("phase", "")
	result["gold"] = int(GameState.run_state.get("gold", 0))
	result["shop"] = GameState.run_state.get("shop", {})
	return result

func _cmd_debug_choose_pack_choice(choice_id: String) -> Dictionary:
	var result: Dictionary = GameState.choose_opened_pack_choice(choice_id, false)
	result["phase"] = GameState.run_state.get("phase", "")
	result["gold"] = int(GameState.run_state.get("gold", 0))
	result["shop"] = GameState.run_state.get("shop", {})
	return result

func _cmd_debug_recycle_blueprint(building_id: String) -> Dictionary:
	var result: Dictionary = GameState.recycle_blueprint(building_id, false)
	result["phase"] = GameState.run_state.get("phase", "")
	result["gold"] = int(GameState.run_state.get("gold", 0))
	result["inventory"] = GameState.run_state.get("inventory", {})
	return result

func _cmd_debug_continue_after_shop() -> Dictionary:
	var continued: bool = GameState.continue_after_shop()
	return {
		"ok": true,
		"continued": continued,
		"phase": GameState.run_state.get("phase", ""),
		"day": int(GameState.run_state.get("day", 0)),
		"grid": GameState.run_state.get("grid", []),
	}

func _cmd_debug_use_consumable(item_id: String, target_cell_idx: int) -> Dictionary:
	var result: Dictionary = GameState.use_consumable(item_id, target_cell_idx, false)
	result["phase"] = GameState.run_state.get("phase", "")
	result["gold"] = int(GameState.run_state.get("gold", 0))
	result["run_state"] = GameState.run_state
	return result

func _cmd_debug_use_hero_skill() -> Dictionary:
	var result: Dictionary = GameState.use_hero_skill(false)
	result["phase"] = GameState.run_state.get("phase", "")
	result["gold"] = int(GameState.run_state.get("gold", 0))
	result["run_state"] = GameState.run_state
	return result

func _cmd_debug_start_world_run(hero_id: String, chapter: int, seed: int) -> Dictionary:
	var map: Dictionary = GameState.start_world_run(hero_id, chapter, seed)
	return {
		"ok": true,
		"chapter": int(map.get("chapter", 0)),
		"seed": int(map.get("seed", 0)),
		"player_pos": map.get("player_pos", {}),
		"validation": map.get("validation", {}),
		"type_counts": _world_type_counts(map),
	}

func _cmd_debug_world_move(cell_id: String) -> Dictionary:
	return GameState.move_world_to(cell_id)

func _cmd_debug_world_resolve() -> Dictionary:
	return GameState.resolve_current_world_tile()

func _cmd_debug_world_choice(option_id: String) -> Dictionary:
	return GameState.choose_world_option(option_id)

func _cmd_debug_world_complete_encounter(success: bool) -> Dictionary:
	return GameState.complete_world_encounter(success)

func _cmd_debug_unlock_all_meta() -> Dictionary:
	GameState.unlock_all_meta()
	return {
		"ok": true,
		"profile": GameState.profile,
	}

func _cmd_debug_reset_meta_unlocks() -> Dictionary:
	GameState.reset_meta_unlocks()
	return {
		"ok": true,
		"profile": GameState.profile,
	}

func _cmd_debug_tick_effects(clock_tick: int) -> Dictionary:
	var patch: Dictionary = GameState.apply_tick_effects(clock_tick)
	return {
		"ok": true,
		"clock_tick": clock_tick,
		"patch": patch,
		"blueprint_income_delta": GameState.run_state.get("blueprint_income_delta", {}),
	}


func _service_summary(service: Variant) -> Dictionary:
	if typeof(service) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = service
	return {
		"income_total": int(data.get("income_total", 0)),
		"visitors_served": int(data.get("visitors_served", 0)),
		"progress": float(data.get("progress", 0.0)),
		"events": data.get("events", []),
		"visitor_count": data.get("visitors", []).size(),
		"visitors_sample": data.get("visitors", []).slice(0, min(8, data.get("visitors", []).size())),
	}

func _grid_cell_value(cell_idx: int) -> Variant:
	var grid: Array = GameState.run_state.get("grid", [])
	if cell_idx < 0 or cell_idx >= grid.size():
		return null
	return grid[cell_idx]

func _cmd_debug_run_rule_tests() -> Dictionary:
	var failures: Array[String] = []
	_rule_test_geometry(failures)
	_rule_test_cell_state(failures)
	_rule_test_content_db(failures)
	_rule_test_asset_manifests(failures)
	_rule_test_hero_select_data(failures)
	_rule_test_park_aura(failures)
	_rule_test_expansion(failures)
	_rule_test_footprint(failures)
	_rule_test_action_phase_guards(failures)
	_rule_test_demolition(failures)
	_rule_test_campaign_and_settlement_rules(failures)
	_rule_test_income_context_counts(failures)
	_rule_test_shop_rules(failures)
	_rule_test_meta_progress(failures)
	_rule_test_relic_effects(failures)
	_rule_test_result_flow(failures)
	_rule_test_consumables(failures)
	_rule_test_hero_skills(failures)
	_rule_test_income_formulas(failures)
	_rule_test_speed_aura(failures)
	_rule_test_service_time_relics(failures)
	_rule_test_draft_effect_formulas(failures)
	_rule_test_js_parity_fixtures(failures)
	_rule_test_rng_service(failures)
	_rule_test_save_service(failures)
	_rule_test_audio_service(failures)
	_rule_test_tutorial_and_coin_rules(failures)
	_rule_test_settings_and_finish_flow(failures)
	return {
		"ok": failures.is_empty(),
		"failures": failures,
		"skipped": ["world_map_deferred"],
	}

func _rule_test_geometry(failures: Array[String]) -> void:
	_rule_expect_eq(failures, "geometry first row col", GeometryLib.row_col(0), Vector2i(0, 0))
	_rule_expect_eq(failures, "geometry middle row col", GeometryLib.row_col(17), Vector2i(2, 3))
	_rule_expect_eq(failures, "geometry last row col", GeometryLib.row_col(34), Vector2i(4, 6))
	_rule_expect_eq(failures, "geometry row col to index", GeometryLib.cell_index(2, 3), 17)
	_rule_expect_eq(failures, "geometry invalid negative index", GeometryLib.cell_index(-1, 0), -1)
	_rule_expect_eq(failures, "geometry invalid high col", GeometryLib.cell_index(0, 7), -1)
	_rule_expect_eq(failures, "geometry first neighbors", GeometryLib.nearby_cell_indices(0, false), [1, 7])
	_rule_expect_eq(failures, "geometry cross range", GeometryLib.is_in_effect_range(17, 16, "CROSS"), true)
	_rule_expect_eq(failures, "geometry diagonal not cross", GeometryLib.is_in_effect_range(17, 9, "CROSS"), false)

func _rule_test_cell_state(failures: Array[String]) -> void:
	var origin := {"id": "DRAFT_STALL", "uses": 0, "footprintOrigin": 9}
	var part := {"id": "DRAFT_PYRAMID", "isFootprintPart": true, "footprintOrigin": 9}
	_rule_expect_eq(failures, "cell empty", CellStateLib.is_empty(null), true)
	_rule_expect_eq(failures, "cell locked", CellStateLib.is_locked("LOCKED"), true)
	_rule_expect_eq(failures, "cell void", CellStateLib.is_void("VOID"), true)
	_rule_expect_eq(failures, "cell built", CellStateLib.is_built(origin), true)
	_rule_expect_eq(failures, "cell operational origin", CellStateLib.is_operational(origin), true)
	_rule_expect_eq(failures, "cell footprint part", CellStateLib.is_footprint_part(part), true)
	_rule_expect_eq(failures, "cell footprint not operational", CellStateLib.is_operational(part), false)
	_rule_expect_eq(failures, "cell origin fallback", CellStateLib.building_origin(origin, 3), 9)

func _rule_test_content_db(failures: Array[String]) -> void:
	_rule_expect_eq(failures, "content consumable lookup", str(ContentDB.consumable("WALLET").get("id", "")), "WALLET")
	_rule_expect_eq(failures, "content consumable missing", ContentDB.consumables_by_id.has("__MISSING_TEST__"), false)
	_rule_expect_eq(failures, "content new relic ids exported", ContentDB.new_relic_ids.has("CRUMPLED_RED_ENVELOPE"), true)

func _rule_test_asset_manifests(failures: Array[String]) -> void:
	var stall_assets: Dictionary = ContentDB.building_assets_by_id.get("DRAFT_STALL", {})
	_rule_expect_eq(failures, "building tile asset manifest", stall_assets.has("tile"), true)
	_rule_expect_eq(failures, "building thumb asset manifest", stall_assets.has("thumb"), true)
	_rule_expect_eq(failures, "building preview asset manifest", stall_assets.has("preview"), true)
	_rule_expect_eq(failures, "non-audio asset manifest ui category", ContentDB.asset_manifest.has("ui"), true)
	_rule_expect_eq(failures, "non-audio asset manifest tiles category", ContentDB.asset_manifest.has("tiles"), true)

func _rule_test_hero_select_data(failures: Array[String]) -> void:
	var heroes: Array = ContentDB.all_heroes()
	_rule_expect_eq(failures, "hero select has heroes", heroes.is_empty(), false)
	var mayor: Dictionary = ContentDB.hero("MAYOR")
	_rule_expect_eq(failures, "hero select active name exported", str(mayor.get("activeName", "")) == "", false)
	_rule_expect_eq(failures, "hero select active desc exported", str(mayor.get("activeDesc", "")) == "", false)
	_rule_expect_eq(failures, "hero select starting inventory", ContentDB.hero_starting_blueprints("MAYOR").is_empty(), false)

func _rule_test_park_aura(failures: Array[String]) -> void:
	var run_state: Dictionary = {
		"day": 1,
		"grid": TownRules.create_grid(ContentDB.level_for_day(1, false)),
	}
	var grid: Array = run_state["grid"]
	grid[9] = {"id": "DRAFT_STALL", "uses": 0}
	grid[16] = {"id": "DRAFT_STALL", "uses": 0}
	grid[17] = {"id": "PARK", "uses": 0}
	run_state["grid"] = grid
	var plan: Dictionary = TownRules.create_service_plan(run_state)
	_rule_expect_eq(failures, "park aura income total", int(plan.get("income_total", 0)), 510)
	_rule_expect_eq(failures, "park aura visitors", int(plan.get("visitors_served", 0)), 60)
	_rule_expect_eq(failures, "park aura day consume count", int(plan.get("day_consume_count", 0)), 60)
	_rule_expect_eq(failures, "park aura visitor timeline", plan.get("visitors", []).size(), 60)
	_rule_expect_eq(failures, "park aura spawn counter", int(plan.get("grid_after", [])[9].get("spawnCount", 0)), 30)
	var events: Array = plan.get("events", [])
	_rule_expect_eq(failures, "park aura event count", events.size(), 2)
	if events.size() >= 2:
		_rule_expect_eq(failures, "control stall income per visit", int(events[0].get("income_per_visit", 0)), 5)
		_rule_expect_eq(failures, "boosted stall income per visit", int(events[1].get("income_per_visit", 0)), 12)
		_rule_expect_eq(failures, "boosted stall bonus", int(events[1].get("bonus_income", 0)), 7)

func _rule_test_expansion(failures: Array[String]) -> void:
	var level: Dictionary = ContentDB.level_for_day(1, false)
	var grid: Array = TownRules.create_grid(level)
	_rule_expect_eq(failures, "initial expansion cost", TownRules.get_expansion_cost(grid, level), 100)
	_rule_expect_eq(failures, "cell 8 expandable", TownRules.is_cell_expandable(8, grid), true)
	_rule_expect_eq(failures, "cell 0 not expandable", TownRules.is_cell_expandable(0, grid), false)
	grid[8] = null
	_rule_expect_eq(failures, "second expansion cost", TownRules.get_expansion_cost(grid, level), 140)

func _rule_test_footprint(failures: Array[String]) -> void:
	var level: Dictionary = ContentDB.level_for_day(1, false)
	var grid: Array = TownRules.create_grid(level)
	var pyramid: Dictionary = ContentDB.building("DRAFT_PYRAMID")
	_rule_expect_eq(failures, "pyramid footprint cells", TownRules.footprint_cells(pyramid, 9), [9, 10, 16, 17])
	_rule_expect_eq(failures, "pyramid can place open 2x2", TownRules.can_place_building_at(pyramid, 9, grid), true)
	_rule_expect_eq(failures, "pyramid cannot place into locked", TownRules.can_place_building_at(pyramid, 11, grid), false)
	grid[10] = {"id": "BBQ", "uses": 0}
	_rule_expect_eq(failures, "pyramid cannot overlap", TownRules.can_place_building_at(pyramid, 9, grid), false)
	grid = TownRules.create_grid(level)
	var placed: bool = TownRules.place_building_on_grid("DRAFT_PYRAMID", 9, grid)
	_rule_expect_eq(failures, "pyramid place result", placed, true)
	_rule_expect_eq(failures, "pyramid origin id", str(grid[9].get("id", "")), "DRAFT_PYRAMID")
	_rule_expect_eq(failures, "pyramid part flag", bool(grid[10].get("isFootprintPart", false)), true)

func _rule_test_action_phase_guards(failures: Array[String]) -> void:
	for phase: String in ["END", "DESTROY"]:
		GameState.start_run("MAYOR")
		GameState.run_state["phase"] = phase
		GameState.run_state["gold"] = 500
		GameState.run_state["inventory"] = {"DRAFT_STALL": 1}
		GameState.run_state["held_items"] = ["WALLET"]
		GameState.select_blueprint("DRAFT_STALL", false)
		_rule_expect_eq(failures, "%s blocks placement" % phase, GameState.place_selected_building(16, false), false)
		_rule_expect_eq(failures, "%s blocks expansion" % phase, GameState.expand_cell(8, false), false)
		_rule_expect_eq(failures, "%s blocks demolish" % phase, bool(GameState.demolish_cell(16, false).get("demolished", false)), false)
		_rule_expect_eq(failures, "%s blocks consumable" % phase, bool(GameState.use_consumable("WALLET", -1, false).get("ok", false)), false)
		_rule_expect_eq(failures, "%s blocks hero skill" % phase, bool(GameState.use_hero_skill(false).get("ok", false)), false)

func _rule_test_demolition(failures: Array[String]) -> void:
	var level: Dictionary = ContentDB.level_for_day(1, false)
	var grid: Array = TownRules.create_grid(level)
	var placed: bool = TownRules.place_building_on_grid("DRAFT_PYRAMID", 9, grid)
	_rule_expect_eq(failures, "demolish fixture pyramid placed", placed, true)
	var result: Dictionary = TownRules.demolish_building_at(10, grid)
	_rule_expect_eq(failures, "demolish footprint part succeeds", bool(result.get("demolished", false)), true)
	_rule_expect_eq(failures, "demolish footprint origin", int(result.get("origin_idx", -1)), 9)
	_rule_expect_eq(failures, "demolish footprint cleared origin", grid[9], null)
	_rule_expect_eq(failures, "demolish footprint cleared part 10", grid[10], null)
	_rule_expect_eq(failures, "demolish footprint cleared part 16", grid[16], null)
	_rule_expect_eq(failures, "demolish footprint cleared part 17", grid[17], null)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "LOAN_OFFICE", "uses": 0}
	result = TownRules.demolish_building_at(16, grid)
	_rule_expect_eq(failures, "demolish no-demolish blocked", bool(result.get("demolished", false)), false)
	_rule_expect_eq(failures, "demolish no-demolish reason", str(result.get("reason", "")), "no_demolish")
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_SCRAP_YARD", "uses": 0}
	grid[9] = {"id": "BBQ", "uses": 0}
	result = TownRules.demolish_building_at(9, grid)
	_rule_expect_eq(failures, "demolish listener succeeds", bool(result.get("demolished", false)), true)
	_rule_expect_eq(failures, "scrap yard demolition memory", int(grid[16].get("nearbyDemolitions", 0)), 1)
	_rule_expect_eq(failures, "scrap yard income after demolition", int(TownRules.calculate_cell_income(16, grid).get("final", 0)), 23)
	GameState.start_run("MAYOR")
	GameState.run_state["gold"] = 100
	GameState.run_state["inventory"] = {"DRAFT_STALL": 1}
	GameState.select_blueprint("DRAFT_STALL", false)
	var placed_game: bool = GameState.place_selected_building(16, false)
	_rule_expect_eq(failures, "game demolish fixture placed", placed_game, true)
	var placed_cost: int = int(GameState.run_state.get("grid", [])[16].get("buildCost", 0))
	result = GameState.demolish_cell(16, false)
	_rule_expect_eq(failures, "normal demolish gold delta", int(result.get("gold_delta", 0)), -5)
	GameState.start_run("ARCHITECT")
	GameState.run_state["gold"] = 100
	GameState.run_state["inventory"] = {"DRAFT_STALL": 1}
	GameState.select_blueprint("DRAFT_STALL", false)
	placed_game = GameState.place_selected_building(16, false)
	_rule_expect_eq(failures, "architect demolish fixture placed", placed_game, true)
	result = GameState.demolish_cell(16, false)
	_rule_expect_eq(failures, "architect demolish refunds build cost", int(result.get("refund", 0)), placed_cost)

func _rule_test_campaign_and_settlement_rules(failures: Array[String]) -> void:
	_rule_expect_eq(failures, "campaign incomplete before final day", TownRules.is_campaign_complete_after_day(ContentDB.level_count() - 1), false)
	_rule_expect_eq(failures, "campaign complete on final day", TownRules.is_campaign_complete_after_day(ContentDB.level_count()), true)
	_rule_expect_eq(failures, "campaign endless never complete", TownRules.is_campaign_complete_after_day(ContentDB.level_count() + 10, true), false)
	var settlement: Dictionary = TownRules.calculate_prosperity_settlement(2, 1600, 1500)
	_rule_expect_eq(failures, "prosperity surplus", int(settlement.get("surplus", 0)), 100)
	_rule_expect_eq(failures, "prosperity total reward", int(settlement.get("total", 0)), 50)
	_rule_expect_eq(failures, "prosperity parts count", settlement.get("parts", []).size(), 2)
	GameState.start_run("MAYOR")
	GameState.run_state["day"] = ContentDB.level_count()
	GameState.run_state["gold"] = GameState.get_current_quota() + 100
	GameState.run_state["owned_relic_ids"] = ["TIN_COIN_BOX"]
	GameState.finish_run("VICTORY", {
		"day": ContentDB.level_count(),
		"success": true,
		"final_gold": GameState.run_state["gold"],
		"target": GameState.get_current_quota(),
		"surplus": 100,
		"meta_reward": 62,
		"reward_parts": [{"id": "BASE", "label": "Target clear", "value": 25}],
	})
	_rule_expect_eq(failures, "finish victory creates final state", str(GameState.run_state.get("finish_status", "")), "VICTORY")
	GameState.apply_save(SaveService.default_save())
	GameState.start_run("MAYOR")
	GameState.run_state["day"] = ContentDB.level_count()
	GameState.run_state["phase"] = "SETTLEMENT"
	GameState.run_state["settlement"] = {
		"day": ContentDB.level_count(),
		"success": true,
		"final_gold": GameState.get_current_quota() + 100,
		"target": GameState.get_current_quota(),
		"meta_reward": 50,
	}
	GameState.confirm_settlement()
	_rule_expect_eq(failures, "final day settlement finishes campaign", str(GameState.run_state.get("phase", "")), "FINISHED")
	_rule_expect_eq(failures, "final day settlement victory status", str(GameState.run_state.get("finish_status", "")), "VICTORY")

func _rule_test_income_context_counts(failures: Array[String]) -> void:
	var level: Dictionary = ContentDB.level_for_day(1, false)
	var grid: Array = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_STALL", "uses": 0}
	grid[9] = {"id": "BBQ", "uses": 0}
	grid[17] = {"id": "CAFE", "uses": 0}
	grid[23] = {"id": "DRAFT_STALL", "uses": 0}
	var context: Dictionary = TownRules.create_income_context(16, grid)
	_rule_expect_eq(failures, "context global economy tags", int(context.get("global_tags", {}).get("ECONOMY", 0)), 3)
	_rule_expect_eq(failures, "context neighbor food tags", int(context.get("neighbor_tags", {}).get("FOOD", 0)), 3)
	_rule_expect_eq(failures, "context cross economy tags", int(context.get("cross_tags", {}).get("ECONOMY", 0)), 2)
	_rule_expect_eq(failures, "context same cross count", int(context.get("cross_identical", 0)), 1)
	_rule_expect_eq(failures, "context north count", int(context.get("direction_counts", {}).get("NORTH", 0)), 1)
	_rule_expect_eq(failures, "context east count", int(context.get("direction_counts", {}).get("EAST", 0)), 1)
	_rule_expect_eq(failures, "context empty neighbors", int(context.get("empty_neighbors", 0)), 2)

func _rule_test_shop_rules(failures: Array[String]) -> void:
	var run_state: Dictionary = {
		"day": 1,
		"gold": 500,
		"inventory": {},
	}
	var shop_state: Dictionary = ShopRulesLib.create_shop_state(run_state)
	_rule_expect_eq(failures, "shop offer count", shop_state.get("offers", []).size() >= 4, true)
	if shop_state.get("offers", []).is_empty():
		return
	var pack_offer: Dictionary = {}
	var relic_offer: Dictionary = {}
	for offer: Dictionary in shop_state["offers"]:
		if str(offer.get("kind", "")) == "BLUEPRINT_PACK" and pack_offer.is_empty():
			pack_offer = offer
		if str(offer.get("kind", "")) == "RELIC_PACK" and relic_offer.is_empty():
			relic_offer = offer
	var offer_id: String = str(pack_offer.get("id", ""))
	var check: Dictionary = ShopRulesLib.can_buy_offer(shop_state, offer_id, 500)
	_rule_expect_eq(failures, "shop can buy first offer", bool(check.get("ok", false)), true)
	check = ShopRulesLib.can_buy_offer(shop_state, offer_id, 0)
	_rule_expect_eq(failures, "shop blocks low gold", str(check.get("reason", "")), "not_enough_gold")
	shop_state["purchased_offer_ids"] = [offer_id]
	check = ShopRulesLib.can_buy_offer(shop_state, offer_id, 500)
	_rule_expect_eq(failures, "shop blocks duplicate", str(check.get("reason", "")), "already_purchased")
	var choices: Array = ShopRulesLib.open_pack_choices(pack_offer)
	_rule_expect_eq(failures, "blueprint pack choice count", choices.size(), 3)
	_rule_expect_eq(failures, "relic offer exists", not relic_offer.is_empty(), true)
	var relic_choices: Array = ShopRulesLib.open_pack_choices(relic_offer)
	_rule_expect_eq(failures, "relic pack choice count", relic_choices.size(), 3)
	_rule_expect_eq(failures, "shop initial refresh cost", int(shop_state.get("refresh_cost", 0)), 15)
	run_state["shop_refresh_count"] = 1
	_rule_expect_eq(failures, "shop second refresh cost", ShopRulesLib.refresh_cost(run_state), 25)
	run_state["owned_relic_ids"] = ["ROLE_INVESTOR_REFRESH"]
	_rule_expect_eq(failures, "investor refresh cost fixed", ShopRulesLib.refresh_cost(run_state), 5)
	_rule_expect_eq(failures, "blueprint recycle common", ShopRulesLib.blueprint_recycle_value({"rarity": "COMMON"}), 8)
	_rule_expect_eq(failures, "blueprint recycle legendary", ShopRulesLib.blueprint_recycle_value({"rarity": "LEGENDARY"}), 72)
	GameState.start_run("MAYOR")
	GameState.run_state["gold"] = 1000
	GameState.debug_finish_service_immediate()
	GameState.open_shop()
	var refresh_result: Dictionary = GameState.refresh_shop(false)
	_rule_expect_eq(failures, "game state refresh ok", bool(refresh_result.get("ok", false)), true)
	_rule_expect_eq(failures, "game state refresh count", int(GameState.run_state.get("shop_refresh_count", 0)), 1)
	_rule_expect_eq(failures, "game state refresh cost paid", int(refresh_result.get("cost", 0)), 15)
	var refreshed_shop: Dictionary = GameState.run_state.get("shop", {})
	_rule_expect_eq(failures, "game state next refresh cost", int(refreshed_shop.get("refresh_cost", 0)), 25)
	var first_offer: Dictionary = refreshed_shop.get("offers", [])[0] if not refreshed_shop.get("offers", []).is_empty() else {}
	if not first_offer.is_empty():
		GameState.buy_shop_offer(str(first_offer.get("id", "")), false)
		var blocked_refresh: Dictionary = GameState.refresh_shop(false)
		_rule_expect_eq(failures, "shop refresh blocks unresolved pack", str(blocked_refresh.get("reason", "")), "unresolved_pack")
	GameState.start_run("MAYOR")
	GameState.run_state["gold"] = 1000
	GameState.debug_finish_service_immediate()
	GameState.open_shop()
	GameState.run_state["inventory"] = {"DRAFT_STALL": 2}
	var recycle_result: Dictionary = GameState.recycle_blueprint("DRAFT_STALL", false)
	_rule_expect_eq(failures, "shop recycle blueprint ok", bool(recycle_result.get("ok", false)), true)
	_rule_expect_eq(failures, "shop recycle removes one", int(GameState.run_state.get("inventory", {}).get("DRAFT_STALL", 0)), 1)
	_rule_expect_eq(failures, "shop recycle adds gold", int(recycle_result.get("value", 0)) > 0, true)

func _rule_test_consumables(failures: Array[String]) -> void:
	GameState.start_run("MAYOR")
	GameState.run_state["held_items"] = ["WALLET", "STAMP", "CLOCK", "FLYER"]
	GameState.run_state["gold"] = 100
	var result: Dictionary = GameState.use_consumable("WALLET", -1, false)
	_rule_expect_eq(failures, "wallet use ok", bool(result.get("ok", false)), true)
	_rule_expect_eq(failures, "wallet gold", int(GameState.run_state.get("gold", 0)), 130)
	var grid: Array = GameState.run_state.get("grid", [])
	grid[16] = {"id": "DRAFT_STALL", "uses": 0}
	GameState.run_state["grid"] = grid
	result = GameState.use_consumable("STAMP", 16, false)
	_rule_expect_eq(failures, "stamp use ok", bool(result.get("ok", false)), true)
	_rule_expect_eq(failures, "stamp income", int(TownRules.calculate_cell_income(16, GameState.run_state.get("grid", [])).get("final", 0)), 20)
	_rule_expect_eq(failures, "stamp removed from held items", GameState.run_state.get("held_items", []).has("STAMP"), false)
	result = GameState.use_consumable("CLOCK", -1, false)
	_rule_expect_eq(failures, "clock use ok", bool(result.get("ok", false)), true)
	result = GameState.use_consumable("FLYER", -1, false)
	_rule_expect_eq(failures, "flyer use ok", bool(result.get("ok", false)), true)
	var plan: Dictionary = TownRules.create_service_plan(GameState.run_state)
	_rule_expect_eq(failures, "clock and flyer visitors", int(plan.get("visitors_served", 0)), 36)
	_rule_expect_eq(failures, "clock and flyer visitor timeline", plan.get("visitors", []).size(), 36)

func _rule_test_hero_skills(failures: Array[String]) -> void:
	GameState.start_run("MAYOR")
	var gold_before: int = int(GameState.run_state.get("gold", 0))
	var result: Dictionary = GameState.use_hero_skill(false)
	_rule_expect_eq(failures, "mayor skill ok", bool(result.get("ok", false)), true)
	_rule_expect_eq(failures, "mayor skill gains quota gold", int(GameState.run_state.get("gold", 0)), gold_before + int(floor(float(GameState.get_current_quota()) * 0.2)))
	_rule_expect_eq(failures, "mayor skill spends use", int(GameState.run_state.get("skill_uses", -1)), 0)
	result = GameState.use_hero_skill(false)
	_rule_expect_eq(failures, "hero skill blocks no uses", str(result.get("reason", "")), "no_uses")

	GameState.start_run("PROMOTER")
	GameState.run_state["gold"] = 0
	var grid: Array = GameState.run_state.get("grid", [])
	grid[16] = {"id": "DRAFT_STALL", "uses": 0}
	GameState.run_state["grid"] = grid
	result = GameState.use_hero_skill(false)
	_rule_expect_eq(failures, "promoter skill ok", bool(result.get("ok", false)), true)
	_rule_expect_eq(failures, "promoter skill income positive", int(result.get("income", 0)) > 0, true)

	GameState.start_run("ARCHITECT")
	grid = GameState.run_state.get("grid", [])
	grid[16] = {"id": "DRAFT_STALL", "uses": 0}
	GameState.run_state["grid"] = grid
	result = GameState.use_hero_skill(false)
	_rule_expect_eq(failures, "architect skill ok", bool(result.get("ok", false)), true)
	_rule_expect_eq(failures, "architect skill buffs cell", int(GameState.run_state.get("grid", [])[16].get("bonusIncome", 0)), 5)

	GameState.start_run("INVESTOR")
	result = GameState.use_hero_skill(false)
	_rule_expect_eq(failures, "investor skill ok", bool(result.get("ok", false)), true)
	_rule_expect_eq(failures, "investor skill boosts blueprints", GameState.run_state.get("blueprint_income_delta", {}).is_empty(), false)

func _rule_test_meta_progress(failures: Array[String]) -> void:
	var default_buildings: Array[String] = MetaProgressLib.default_unlocked_building_ids()
	var default_relics: Array[String] = MetaProgressLib.default_unlocked_relic_ids()
	_rule_expect_eq(failures, "meta default buildings nonempty", default_buildings.is_empty(), false)
	_rule_expect_eq(failures, "meta default relics nonempty", default_relics.is_empty(), false)
	_rule_expect_eq(failures, "meta common building cost", MetaProgressLib.building_unlock_cost({"rarity": "COMMON"}), 20)
	_rule_expect_eq(failures, "meta rare building cost", MetaProgressLib.building_unlock_cost({"rarity": "RARE"}), 45)
	_rule_expect_eq(failures, "meta tag econ cost", MetaProgressLib.relic_unlock_cost("TAG_ECON"), 30)
	GameState.apply_save(SaveService.default_save())
	var locked_building_id: String = ""
	for id: String in MetaProgressLib.all_unlockable_building_ids():
		if not GameState.profile.get("unlocked_building_ids", []).has(id):
			locked_building_id = id
			break
	if locked_building_id != "":
		var cost: int = GameState.building_unlock_cost(locked_building_id)
		GameState.profile["meta_currency"] = cost
		var result: Dictionary = GameState.unlock_building(locked_building_id)
		_rule_expect_eq(failures, "meta unlock building ok", bool(result.get("ok", false)), true)
		_rule_expect_eq(failures, "meta unlock building spends currency", int(GameState.profile.get("meta_currency", -1)), 0)
		result = GameState.unlock_building(locked_building_id)
		_rule_expect_eq(failures, "meta duplicate building blocked", str(result.get("reason", "")), "already_unlocked")
	var packable_building_id: String = ""
	for id: Variant in ContentDB.all_building_ids():
		var building: Dictionary = ContentDB.building(str(id))
		if str(building.get("draft_pack_name", building.get("draftPackName", ""))) != "" and not bool(building.get("not_in_packs", building.get("notInPacks", false))):
			packable_building_id = str(id)
			break
	var run_state: Dictionary = {
		"day": 1,
		"gold": 500,
		"inventory": {},
		"unlocked_building_ids": [packable_building_id],
		"unlocked_relic_ids": ["TAG_ECON"],
	}
	var shop_state: Dictionary = ShopRulesLib.create_shop_state(run_state)
	for offer: Dictionary in shop_state.get("offers", []):
		if str(offer.get("kind", "")) == "BLUEPRINT_PACK":
			for building_id: Variant in offer.get("building_ids", []):
				_rule_expect_eq(failures, "shop respects unlocked building pool", str(building_id), packable_building_id)
		elif str(offer.get("kind", "")) == "RELIC_PACK":
			for relic_id: Variant in offer.get("relic_ids", []):
				_rule_expect_eq(failures, "shop respects unlocked relic pool", str(relic_id), "TAG_ECON")

func _rule_test_relic_effects(failures: Array[String]) -> void:
	var level: Dictionary = ContentDB.level_for_day(1, false)
	var grid: Array = TownRules.create_grid(level)
	grid[9] = {"id": "BBQ", "uses": 0}
	grid[16] = {"id": "CAFE", "uses": 0}
	grid[17] = {"id": "DRAFT_STALL", "uses": 0}
	var bbq: Dictionary = ContentDB.building("BBQ")
	_rule_expect_eq(failures, "relic helper has relic", RelicEffectsLib.has_relic(["RED_SALE_TAG"], "RED_SALE_TAG"), true)
	_rule_expect_eq(failures, "relic helper building tag", RelicEffectsLib.building_has_tag(bbq, "FOOD"), true)
	_rule_expect_eq(failures, "relic helper food classifier", RelicEffectsLib.is_food_building(bbq), true)
	_rule_expect_eq(failures, "relic helper built origin count", RelicEffectsLib.built_origin_count(grid), 3)
	_rule_expect_eq(failures, "relic helper empty plot count", RelicEffectsLib.empty_plot_count(grid), 6)
	_rule_expect_eq(failures, "relic helper same building count", RelicEffectsLib.same_building_count(grid, "DRAFT_STALL"), 1)
	_rule_expect_eq(failures, "relic red sale tag discount", RelicEffectsLib.blueprint_pack_cost(100, ["RED_SALE_TAG"]), 92)
	_rule_expect_eq(failures, "role mayor starting gold", ContentDB.starting_gold_for_hero("MAYOR"), 50)
	_rule_expect_eq(failures, "role investor refresh", ShopRulesLib.refresh_cost({"owned_relic_ids": ["ROLE_INVESTOR_REFRESH"], "shop_refresh_count": 9}), 5)
	_rule_expect_eq(failures, "role architect build discount helper", RelicEffectsLib.build_cost_discount(ContentDB.building("DRAFT_STALL"), {"owned_relic_ids": ["CLIPPED_COUPON"], "built_this_day": 0}), 5)

func _rule_test_result_flow(failures: Array[String]) -> void:
	GameState.start_run("MAYOR")
	GameState.run_state["gold"] = 0
	var settlement: Dictionary = {
		"day": 1,
		"success": false,
		"final_gold": 0,
		"target": GameState.get_current_quota(),
		"income": 0,
		"visitors_served": 0,
		"meta_reward": 5,
	}
	GameState.run_state["phase"] = "SETTLEMENT"
	GameState.run_state["settlement"] = settlement
	var previous_meta: int = int(GameState.profile.get("meta_currency", 0))
	GameState.confirm_settlement()
	_rule_expect_eq(failures, "failed settlement finishes run", str(GameState.run_state.get("phase", "")), "FINISHED")
	_rule_expect_eq(failures, "failed settlement status", str(GameState.run_state.get("finish_status", "")), "GAME_OVER")
	_rule_expect_eq(failures, "failed settlement awards meta", int(GameState.profile.get("meta_currency", 0)), previous_meta + 5)
	GameState.confirm_settlement()
	_rule_expect_eq(failures, "failed settlement does not double award", int(GameState.profile.get("meta_currency", 0)), previous_meta + 5)

func _rule_test_income_formulas(failures: Array[String]) -> void:
	var level: Dictionary = ContentDB.level_for_day(1, false)
	var grid: Array = TownRules.create_grid(level)
	grid[16] = {"id": "CAFE", "uses": 0}
	grid[9] = {"id": "POPUP", "uses": 0}
	_rule_expect_eq(failures, "cafe middle neighbor formula", int(TownRules.calculate_cell_income(16, grid).get("final", 0)), 16)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "MARKET", "uses": 0}
	grid[9] = {"id": "DRAFT_STALL", "uses": 0}
	grid[17] = {"id": "BBQ", "uses": 0}
	_rule_expect_eq(failures, "market global economy formula", int(TownRules.calculate_cell_income(16, grid).get("final", 0)), 48)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "STRIP_MALL", "uses": 0}
	grid[9] = {"id": "POPUP", "uses": 0}
	grid[17] = {"id": "POPUP", "uses": 0}
	_rule_expect_eq(failures, "strip mall cross retail formula", int(TownRules.calculate_cell_income(16, grid).get("final", 0)), 22)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "POPUP", "uses": 3}
	_rule_expect_eq(failures, "popup decline min formula", int(TownRules.calculate_cell_income(16, grid).get("final", 0)), 18)

func _rule_test_speed_aura(failures: Array[String]) -> void:
	var level: Dictionary = ContentDB.level_for_day(1, false)
	var grid: Array = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_STALL", "uses": 0}
	grid[17] = {"id": "SUBSTATION", "uses": 0}
	var run_state: Dictionary = {
		"day": 1,
		"grid": grid,
	}
	_rule_expect_eq(failures, "substation speed multiplier", TownRules.get_building_spawn_rate_multiplier(16, grid), 1.25)
	var plan: Dictionary = TownRules.create_service_plan(run_state)
	var events: Array = plan.get("events", [])
	_rule_expect_eq(failures, "substation speed event count", events.size(), 1)
	if not events.is_empty():
		_rule_expect_eq(failures, "substation speed visits", int(events[0].get("visits", 0)), 37)
		_rule_expect_eq(failures, "substation speed income", int(events[0].get("income", 0)), 185)

func _rule_test_service_time_relics(failures: Array[String]) -> void:
	var level: Dictionary = ContentDB.level_for_day(1, false)
	var grid: Array = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_STALL", "uses": 0}
	var run_state: Dictionary = {
		"day": 1,
		"grid": grid,
		"owned_relic_ids": ["LONG_DAY", "FLIP_DESK_CALENDAR"],
	}
	_rule_expect_eq(failures, "service relic total ticks", TownRules.service_total_ticks(run_state), ContentDB.level_ticks(level) + 14)
	var plan: Dictionary = TownRules.create_service_plan(run_state)
	_rule_expect_eq(failures, "service relic plan ticks", int(plan.get("total_ticks", 0)), ContentDB.level_ticks(level) + 14)
	var events: Array = plan.get("events", [])
	if not events.is_empty():
		_rule_expect_eq(failures, "service relic visits", int(events[0].get("visits", 0)), 37)
	var tick_patch: Dictionary = TownRules.resolve_service_tick_effects({
		"day": 1,
		"owned_relic_ids": ["LONG_DAY", "FLIP_DESK_CALENDAR"],
		"inventory": {"DRAFT_ART_EXHIBITION": 1},
	})
	_rule_expect_eq(failures, "service relic hand growth", tick_patch.get("blueprint_income_delta", {}).get("DRAFT_ART_EXHIBITION", 0), 45)

func _rule_test_draft_effect_formulas(failures: Array[String]) -> void:
	var level: Dictionary = ContentDB.level_for_day(1, false)
	var grid: Array = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_CLASSIC_SHOP", "uses": 4}
	_rule_expect_eq(failures, "draft classic use growth", int(TownRules.calculate_cell_income(16, grid).get("final", 0)), 12)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_CHECK_IN_SPOT", "uses": 3}
	_rule_expect_eq(failures, "draft check in decay", int(TownRules.calculate_cell_income(16, grid).get("final", 0)), 23)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_FOOD_COURT", "uses": 0}
	grid[9] = {"id": "BBQ", "uses": 0}
	grid[17] = {"id": "BBQ", "uses": 0}
	_rule_expect_eq(failures, "draft food court food neighbors", int(TownRules.calculate_cell_income(16, grid).get("final", 0)), 20)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_VIEW_DECK", "uses": 0}
	_rule_expect_eq(failures, "draft view deck empty neighbors", int(TownRules.calculate_cell_income(16, grid).get("final", 0)), 19)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_SPICE_SHOP", "uses": 0}
	grid[9] = {"id": "BBQ", "uses": 0}
	grid[17] = {"id": "BBQ", "uses": 0}
	_rule_expect_eq(failures, "draft spice shop cross food", int(TownRules.calculate_cell_income(16, grid).get("final", 0)), 22)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_712_STORE", "uses": 0}
	grid[9] = {"id": "BBQ", "uses": 0}
	grid[17] = {"id": "CAFE", "uses": 0}
	_rule_expect_eq(failures, "draft 712 neighbor buildings", int(TownRules.calculate_cell_income(16, grid).get("final", 0)), 10)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_MCDONALD_LIE", "uses": 0}
	grid[9] = {"id": "DRAFT_MCDONALD_LIE", "uses": 0}
	grid[17] = {"id": "DRAFT_MCDONALD_LIE", "uses": 0}
	_rule_expect_eq(failures, "draft mcdonald same building", int(TownRules.calculate_cell_income(16, grid).get("final", 0)), 18)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_STOCK_EXCHANGE", "uses": 0}
	_rule_expect_eq(failures, "draft stock exchange gold", int(TownRules.calculate_cell_income(16, grid, {"gold": 250}).get("final", 0)), 25)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_SLUM", "uses": 0}
	_rule_expect_eq(failures, "draft slum negative gold reversal", int(TownRules.calculate_cell_income(16, grid, {"gold": -1}).get("final", 0)), 12)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_ART_EXHIBITION", "uses": 2}
	_rule_expect_eq(failures, "draft art exhibition decay", int(TownRules.calculate_cell_income(16, grid).get("final", 0)), 12)
	_rule_expect_eq(failures, "draft art exhibition hand growth", TownRules.resolve_tick_effects({
		"inventory": {"DRAFT_ART_EXHIBITION": 1},
	}, 8).get("blueprint_income_delta", {}).get("DRAFT_ART_EXHIBITION", 0), 5)
	_rule_expect_eq(failures, "draft art exhibition service growth", TownRules.resolve_service_tick_effects({
		"day": 1,
		"inventory": {"DRAFT_ART_EXHIBITION": 1},
	}).get("blueprint_income_delta", {}).get("DRAFT_ART_EXHIBITION", 0), 35)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_SCRAP_YARD", "uses": 0, "nearbyDemolitions": 2}
	_rule_expect_eq(failures, "draft scrap yard nearby demolitions", int(TownRules.calculate_cell_income(16, grid).get("final", 0)), 41)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "DRAFT_THIEF_CAMP", "uses": 0}
	grid[9] = {"id": "BBQ", "uses": 0}
	grid[17] = {"id": "CAFE", "uses": 0}
	_rule_expect_eq(failures, "draft thief camp self income", int(TownRules.calculate_cell_income(16, grid).get("final", 0)), 10)
	_rule_expect_eq(failures, "draft thief camp negative aura", int(TownRules.calculate_cell_income(9, grid).get("bonus", 0)), -5)
	grid = TownRules.create_grid(level)
	grid[16] = {"id": "BBQ", "uses": 0}
	grid[17] = {"id": "DRAFT_BISHOP_STATUE", "uses": 0}
	_rule_expect_eq(failures, "income aura multiplier", int(TownRules.calculate_cell_income(16, grid).get("final", 0)) > int(TownRules.calculate_cell_income(16, grid, {"day": 1}).get("base", 0)), true)
	_rule_expect_eq(failures, "global income relic multiplier", int(TownRules.calculate_cell_income(16, grid, {"owned_relic_ids": ["GLOBAL_INC"]}).get("final", 0)) >= 9, true)

func _rule_test_js_parity_fixtures(failures: Array[String]) -> void:
	var income_fixture: Dictionary = _load_fixture("res://tests/fixtures/income_parity.json")
	for item: Dictionary in income_fixture.get("cases", []):
		var run_state: Dictionary = _normalize_fixture_run_state(item.get("game_state", {}))
		run_state["combo"] = int(item.get("combo", 1))
		var result: Dictionary = TownRules.calculate_cell_income(int(item.get("cell_idx", -1)), item.get("grid", []), run_state)
		_rule_expect_eq(failures, "fixture income %s" % str(item.get("id", "")), int(result.get("final", 0)), int(item.get("expected", 0)))
	var quota_fixture: Dictionary = _load_fixture("res://tests/fixtures/quota_parity.json")
	for item: Dictionary in quota_fixture.get("cases", []):
		_rule_expect_eq(failures, "fixture quota day %d" % int(item.get("day", 0)), ContentDB.quota_for_day(int(item.get("day", 1))), int(item.get("expected", 0)))
	var settlement_fixture: Dictionary = _load_fixture("res://tests/fixtures/settlement_parity.json")
	for item: Dictionary in settlement_fixture.get("cases", []):
		var input: Dictionary = item.get("input", {})
		var settlement: Dictionary = TownRules.calculate_prosperity_settlement(int(input.get("day", 1)), int(input.get("final_gold", 0)), int(input.get("target", 0)))
		var expected: Dictionary = item.get("expected", {})
		_rule_expect_eq(failures, "fixture settlement %s total" % str(item.get("id", "")), int(settlement.get("total", 0)), int(expected.get("total", 0)))
		_rule_expect_eq(failures, "fixture settlement %s surplus" % str(item.get("id", "")), int(settlement.get("surplus", 0)), int(expected.get("surplus", 0)))
	var pack_fixture: Dictionary = _load_fixture("res://tests/fixtures/blueprint_pack_parity.json")
	for item: Dictionary in pack_fixture.get("recycle_values", []):
		_rule_expect_eq(failures, "fixture recycle %s" % str(item.get("building_id", "")), ShopRulesLib.blueprint_recycle_value(ContentDB.building(str(item.get("building_id", "")))), int(item.get("expected", 0)))

func _rule_test_world_map_generation(failures: Array[String]) -> void:
	var expected := {
		1: {"normal": 8, "elite": 3, "combat": 12, "main_path_combats": 9},
		2: {"normal": 8, "elite": 4, "combat": 13, "main_path_combats": 10},
		3: {"normal": 8, "elite": 5, "combat": 14, "main_path_combats": 10},
	}
	for chapter in [1, 2, 3]:
		var map: Dictionary = WorldMapGenerationLib.create_world_map(chapter, 17, "MAYOR")
		var counts := _world_type_counts(map)
		_rule_expect_eq(failures, "world chapter %d valid" % chapter, bool(map.get("validation", {}).get("valid", false)), true)
		_rule_expect_eq(failures, "world chapter %d size" % chapter, int(map.get("size", 0)), 9)
		_rule_expect_eq(failures, "world chapter %d normal" % chapter, int(counts.get("NORMAL", 0)), int(expected[chapter]["normal"]))
		_rule_expect_eq(failures, "world chapter %d elite" % chapter, int(counts.get("ELITE", 0)), int(expected[chapter]["elite"]))
		_rule_expect_eq(failures, "world chapter %d combat" % chapter, int(counts.get("NORMAL", 0)) + int(counts.get("ELITE", 0)) + int(counts.get("BOSS", 0)), int(expected[chapter]["combat"]))
		_rule_expect_eq(failures, "world chapter %d chests" % chapter, int(counts.get("CHEST", 0)), 2)
		_rule_expect_eq(failures, "world chapter %d lookout" % chapter, int(counts.get("LOOKOUT", 0)), 1)
		_rule_expect_eq(failures, "world chapter %d main path combats" % chapter, int(map.get("validation", {}).get("main_path_combat_count", 0)), int(expected[chapter]["main_path_combats"]))

func _rule_test_world_map_state_flow(failures: Array[String]) -> void:
	GameState.start_world_run("MAYOR", 1, 17)
	var map: Dictionary = GameState.world_map_state
	_rule_expect_eq(failures, "world starting gold", int(map.get("starting_map_gold", -1)), 30)
	var candidates: Array = WorldMapRulesLib.adjacent_cells(map).filter(func(cell: Dictionary) -> bool: return WorldMapRulesLib.can_move_to(map, cell))
	_rule_expect_eq(failures, "world start has moves", candidates.size() >= 2, true)
	var target: Dictionary = candidates[0]
	var move_result: Dictionary = GameState.move_world_to(str(target.get("id", "")))
	_rule_expect_eq(failures, "world move ok", bool(move_result.get("ok", false)), true)
	_rule_expect_eq(failures, "world player moved row", int(GameState.world_map_state.get("player_pos", {}).get("row", -1)), int(target.get("row", -1)))
	_rule_expect_eq(failures, "world roller turn advanced", int(GameState.world_map_state.get("roller", {}).get("turn", 0)), 1)
	var pressure_map: Dictionary = WorldMapRulesLib.apply_roller_progress_delta(GameState.world_map_state, 3)
	var marked := false
	for cell: Dictionary in pressure_map.get("cells", []):
		if WorldMapRulesLib.roller_mark_turns(pressure_map, cell) > 0:
			marked = true
			_rule_expect_eq(failures, "world mark time penalty", WorldMapRulesLib.cell_time_penalty(pressure_map, cell), 5)
			break
	_rule_expect_eq(failures, "world roller creates marks", marked, true)
	var chest_cell := _first_world_cell_of_type(GameState.world_map_state, "CHEST")
	if not chest_cell.is_empty():
		GameState.world_map_state = WorldMapRulesLib.reveal_around(GameState.world_map_state, chest_cell, 0)
		GameState.world_map_state["player_pos"] = {"row": int(chest_cell.get("row", 0)), "col": int(chest_cell.get("col", 0))}
		var chest_result := GameState.resolve_current_world_tile()
		_rule_expect_eq(failures, "world chest resolves", str(chest_result.get("action", "")), "chest")
		_rule_expect_eq(failures, "world chest completed", WorldMapRulesLib.is_completed(GameState.world_map_state, chest_cell), true)

func _rule_test_world_map_fixture(failures: Array[String]) -> void:
	var fixture: Dictionary = _load_fixture("res://tests/fixtures/world_map_parity.json")
	if fixture.is_empty():
		failures.append("world map fixture missing")
		return
	for item: Dictionary in fixture.get("cases", []):
		var map: Dictionary = WorldMapGenerationLib.create_world_map(int(item.get("chapter", 1)), int(item.get("seed", 17)), str(item.get("hero_id", "MAYOR")))
		_rule_expect_eq(failures, "fixture world chapter %d route" % int(item.get("chapter", 0)), map.get("routes", [])[0], item.get("route0", []))
		_rule_expect_eq(failures, "fixture world chapter %d counts" % int(item.get("chapter", 0)), _world_type_counts(map), item.get("type_counts", {}))

func _normalize_fixture_run_state(state: Dictionary) -> Dictionary:
	var next := state.duplicate(true)
	if next.has("owned_relic_ids"):
		next["owned_relic_ids"] = next.get("owned_relic_ids", [])
	if next.has("day_buff_index"):
		next["day_buff_index"] = int(next.get("day_buff_index", -1))
	if next.has("day_consume_count"):
		next["day_consume_count"] = int(next.get("day_consume_count", 0))
	return next

func _load_fixture(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}

func _world_type_counts(map: Dictionary) -> Dictionary:
	var counts := {}
	for cell: Dictionary in map.get("cells", []):
		var type := str(cell.get("type", ""))
		counts[type] = int(counts.get(type, 0)) + 1
	return counts

func _first_world_cell_of_type(map: Dictionary, type: String) -> Dictionary:
	for cell: Dictionary in map.get("cells", []):
		if str(cell.get("type", "")) == type:
			return cell
	return {}

func _rule_test_rng_service(failures: Array[String]) -> void:
	RngService.set_run_seed(12345)
	var first: Array[int] = [
		RngService.randi_range(1, 1000),
		RngService.randi_range(1, 1000),
		RngService.randi_range(1, 1000),
	]
	RngService.set_run_seed(12345)
	var second: Array[int] = [
		RngService.randi_range(1, 1000),
		RngService.randi_range(1, 1000),
		RngService.randi_range(1, 1000),
	]
	_rule_expect_eq(failures, "rng seeded repeatability", first, second)
	var picked: Variant = RngService.weighted_pick([
		{"id": "none", "weight": 0},
		{"id": "always", "weight": 10},
	])
	if typeof(picked) == TYPE_DICTIONARY:
		_rule_expect_eq(failures, "rng weighted pick positive weight", str(picked.get("id", "")), "always")
	else:
		failures.append("rng weighted pick expected dictionary, got %s" % str(picked))

func _rule_test_save_service(failures: Array[String]) -> void:
	var defaults: Dictionary = SaveService.default_save()
	_rule_expect_eq(failures, "save schema version", int(defaults.get("schema_version", 0)), SaveService.SCHEMA_VERSION)
	_rule_expect_eq(failures, "save default has menu settings", defaults.has("menu_settings"), true)
	_rule_expect_eq(failures, "save default has tutorial state", defaults.has("tutorial"), true)
	var merged: Dictionary = SaveService._merge_defaults({
		"meta_currency": 7,
		"menu_settings": {"music_volume": 0.25},
	}, defaults)
	_rule_expect_eq(failures, "save merge preserves meta", int(merged.get("meta_currency", 0)), 7)
	_rule_expect_eq(failures, "save merge preserves nested value", float(merged.get("menu_settings", {}).get("music_volume", 0.0)), 0.25)
	_rule_expect_eq(failures, "save merge keeps nested default", merged.get("menu_settings", {}).has("sfx_volume"), true)
	SaveService.save_data = defaults.duplicate(true)
	SaveService.save_data["meta_currency"] = 123
	SaveService.save_now()
	SaveService.save_data = {}
	var loaded: bool = SaveService.load_save()
	_rule_expect_eq(failures, "save reload succeeds", loaded, true)
	_rule_expect_eq(failures, "save reload preserves meta", int(GameState.profile.get("meta_currency", 0)), 123)

func _rule_test_audio_service(failures: Array[String]) -> void:
	var validation: Dictionary = AudioService.validate_audio_manifest()
	_rule_expect_eq(failures, "audio manifest paths valid", bool(validation.get("ok", false)), true)
	_rule_expect_eq(failures, "audio manifest nonempty", int(validation.get("count", 0)) > 0, true)
	_rule_expect_eq(failures, "audio semantic sfx id", AudioService.audio_manifest.has("sfx_book_flip"), true)
	_rule_expect_eq(failures, "audio day clear alias resolves", AudioService.play_sfx("sfx_day_clear"), true)
	var first_player: AudioStreamPlayer = AudioService._available_sfx_player()
	AudioService.play_sfx("sfx_menu_button")
	var second_player: AudioStreamPlayer = AudioService._available_sfx_player()
	_rule_expect_eq(failures, "audio repeated sfx uses another available player", first_player != second_player or AudioService.sfx_players.size() == 1, true)
	AudioService.play_music("bgm_bgm_main_menu_loop")
	_rule_expect_eq(failures, "audio music loop id set", AudioService.current_music_id, "bgm_bgm_main_menu_loop")
	_rule_expect_eq(failures, "audio road roller music", AudioService.play_road_roller_music(), true)
	_rule_expect_eq(failures, "audio road roller id set", AudioService.current_music_id, "bgm_bgm_road_roller_loop")

func _rule_test_tutorial_and_coin_rules(failures: Array[String]) -> void:
	_rule_expect_eq(failures, "tutorial has steps", ContentDB.tutorial.get("steps", []).is_empty(), false)
	_rule_expect_eq(failures, "tutorial first run key", str(ContentDB.tutorial.get("first_run_key", "")), "first_run_completed")
	var coin: Dictionary = CoinRulesLib.create_coin("c1", 7, Vector2(10, 10), Vector2(0, 0))
	var stepped: Dictionary = CoinRulesLib.step_coin(coin, 0.1, Rect2(Vector2.ZERO, Vector2(100, 100)))
	_rule_expect_eq(failures, "coin gravity applies", float(stepped.get("velocity", Vector2.ZERO).y) > 0.0, true)
	var collected: Dictionary = CoinRulesLib.collect_near([coin], Vector2(12, 12))
	_rule_expect_eq(failures, "coin pickup value", int(collected.get("collected_value", 0)), 7)
	_rule_expect_eq(failures, "coin pickup count", int(collected.get("collected_count", 0)), 1)
	var many: Array = []
	for idx in range(60):
		many.append(CoinRulesLib.create_coin("c%d" % idx, 1, Vector2.ZERO))
	_rule_expect_eq(failures, "coin visible cap", CoinRulesLib.cap_visible(many).size(), CoinRulesLib.MAX_VISIBLE_COINS)
	var board_rect := Rect2(Vector2.ZERO, Vector2(560, 400))
	var cell_rect := Rect2(Vector2(160, 120), Vector2(64, 64))
	var customer: Dictionary = CustomerEngineLib.create_customer(16, cell_rect, board_rect, 2)
	_rule_expect_eq(failures, "customer has route", customer.get("route", []).size() >= 2, true)
	_rule_expect_eq(failures, "customer has exit route", customer.get("exit_route", []).size() >= 2, true)
	_rule_expect_eq(failures, "customer route duration positive", float(customer.get("route_duration", 0.0)) > 0.0, true)
	var stepped_customer: Dictionary = CustomerEngineLib.step_customer(customer, float(customer.get("route_duration", 1.0)))
	_rule_expect_eq(failures, "customer reaches waiting", str(stepped_customer.get("state", "")), "WAITING")

	var level: Dictionary = ContentDB.level_for_day(1, false)
	var grid: Array = TownRules.create_grid(level)
	grid[16] = {"id": "TAVERN", "uses": 0}
	grid[17] = {"id": "DRAFT_STALL", "uses": 0}
	var chain_plan: Dictionary = TownRules.create_service_plan({
		"day": 1,
		"grid": grid,
	})
	var has_chain: bool = false
	for event: Dictionary in chain_plan.get("events", []):
		if str(event.get("source", "")) == "CHAIN":
			has_chain = true
			break
	_rule_expect_eq(failures, "chain visit event created", has_chain, true)

func _rule_test_settings_and_finish_flow(failures: Array[String]) -> void:
	GameState.apply_save(SaveService.default_save())
	GameState.update_menu_settings({
		"music_volume": 0.35,
		"sfx_volume": 0.45,
	})
	_rule_expect_eq(failures, "settings music saved", float(GameState.profile.get("menu_settings", {}).get("music_volume", 0.0)), 0.35)
	_rule_expect_eq(failures, "settings sfx saved", float(GameState.profile.get("menu_settings", {}).get("sfx_volume", 0.0)), 0.45)
	_rule_expect_eq(failures, "audio music applied", AudioService.music_volume, 0.35)
	_rule_expect_eq(failures, "audio sfx applied", AudioService.sfx_volume, 0.45)
	GameState.start_run("MAYOR")
	GameState.finish_run("GAME_OVER")
	_rule_expect_eq(failures, "finish run phase", str(GameState.run_state.get("phase", "")), "FINISHED")
	_rule_expect_eq(failures, "finish run status", str(GameState.run_state.get("finish_status", "")), "GAME_OVER")
	_rule_expect_eq(failures, "finish run creates settlement", GameState.run_state.get("settlement", {}).is_empty(), false)

func _rule_expect_eq(failures: Array[String], label: String, actual: Variant, expected: Variant) -> void:
	if actual != expected:
		failures.append("%s expected %s, got %s" % [label, str(expected), str(actual)])


func _serialize_node(node: Node) -> Dictionary:
	var result := {
		"name": node.name,
		"type": node.get_class(),
	}
	if node is Label or node is Button:
		result["text"] = node.text
	if node is Button:
		result["disabled"] = node.disabled
	if node is Control:
		result["global_position"] = [node.global_position.x, node.global_position.y]
		result["size"] = [node.size.x, node.size.y]
		result["visible"] = node.visible
	if node is ProgressBar:
		result["value"] = node.value
	var children: Array[Dictionary] = []
	for child in node.get_children():
		children.append(_serialize_node(child))
	if children.size() > 0:
		result["children"] = children
	return result


func _send_response(client: StreamPeerTCP, response: Dictionary) -> void:
	var json_str := JSON.stringify(response)
	client.put_data((json_str + "\n").to_utf8_buffer())
