extends Control

@onready var title_label: Label = $Margin/Stack/Header/Title
@onready var gold_label: Label = $Margin/Stack/Header/Gold
@onready var subhead_label: Label = $Margin/Stack/Subhead
@onready var offers_grid: GridContainer = $Margin/Stack/OffersGrid
@onready var items_bar: HBoxContainer = $Margin/Stack/ItemsBar
@onready var feedback_label: Label = $Margin/Stack/Feedback
@onready var refresh_button: Button = $Margin/Stack/Actions/RefreshButton
@onready var recycle_button: Button = $Margin/Stack/Actions/RecycleButton
@onready var continue_button: Button = $Margin/Stack/Actions/ContinueButton
@onready var back_button: Button = $Margin/Stack/Actions/BackButton

func _ready() -> void:
	title_label.text = "补给站"
	gold_label.text = "金币 0"
	subhead_label.text = ""
	refresh_button.text = "刷新"
	recycle_button.text = "回收蓝图"
	continue_button.text = "继续经营"
	back_button.text = "返回"
	AudioService.play_music("bgm_bgm_shop_loop")
	refresh_button.pressed.connect(_on_refresh_pressed)
	recycle_button.pressed.connect(_on_recycle_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	back_button.pressed.connect(func() -> void:
		AudioService.play_sfx("sfx__ui")
		SceneRouter.go_to_game()
	)
	GameState.shop_changed.connect(func(_shop_state: Dictionary) -> void: _refresh())
	GameState.gold_changed.connect(func(_gold: int) -> void: _refresh())
	GameState.held_items_changed.connect(func(_items: Array) -> void: _refresh())
	if GameState.run_state.get("phase", "") == "SETTLEMENT":
		GameState.open_shop()
	_refresh()

func _refresh() -> void:
	var run: Dictionary = GameState.run_state
	if run.get("phase", "") != "SHOP":
		feedback_label.text = "补给站会在成功结算后开放。"
		continue_button.disabled = true
		return
	var shop_state: Dictionary = run.get("shop", {})
	title_label.text = "第 %d 天补给站" % int(shop_state.get("day", run.get("day", 1)))
	gold_label.text = "金币 %d" % int(run.get("gold", 0))
	subhead_label.text = "目标 %d | 遗物 %s | 蓝图 %s" % [
		GameState.get_current_quota(),
		_owned_relic_summary(run),
		_inventory_summary(run),
	]
	var opened_pack: Dictionary = shop_state.get("opened_pack", {})
	continue_button.disabled = not opened_pack.is_empty()
	refresh_button.text = "刷新 %dG" % int(shop_state.get("refresh_cost", 0))
	refresh_button.disabled = not opened_pack.is_empty() or int(run.get("gold", 0)) < int(shop_state.get("refresh_cost", 0))
	recycle_button.disabled = not opened_pack.is_empty() or _first_recyclable_blueprint_id(run) == ""
	_rebuild_items_bar()
	for child in offers_grid.get_children():
		child.queue_free()
	if not opened_pack.is_empty():
		feedback_label.text = "从 %s 中选择一个奖励。" % str(opened_pack.get("name", "卡包"))
		for choice: Dictionary in opened_pack.get("choices", []):
			var choice_button := Button.new()
			choice_button.custom_minimum_size = Vector2(300, 132)
			choice_button.icon = _choice_icon(choice)
			choice_button.expand_icon = true
			choice_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
			choice_button.text = "%s\n%s" % [
				str(choice.get("name", choice.get("id", ""))),
				_choice_kind_label(choice),
			]
			choice_button.pressed.connect(func(id := str(choice.get("id", ""))) -> void:
				_on_choice_pressed(id)
			)
			offers_grid.add_child(choice_button)
		return
	var purchased: Array = shop_state.get("purchased_offer_ids", [])
	for offer: Dictionary in shop_state.get("offers", []):
		var button := Button.new()
		button.custom_minimum_size = Vector2(300, 132)
		var offer_id: String = str(offer.get("id", ""))
		var kind: String = str(offer.get("kind", ""))
		var building_id: String = str(offer.get("building_id", ""))
		var cost: int = int(offer.get("cost", 0))
		var owned_count: int = int(run.get("inventory", {}).get(building_id, 0))
		if kind == "BLUEPRINT_PACK":
			button.icon = _load_texture(_pack_icon_path(offer))
			button.text = "%s\n蓝图包 | %dG\n奖池 %d" % [
				str(offer.get("name", "")),
				cost,
				int(offer.get("building_count", 0)),
			]
			button.tooltip_text = str(offer.get("desc", "选择一个蓝图奖励。"))
		elif kind == "RELIC_PACK":
			button.icon = _load_texture(ContentDB.ui_asset_path("relic-pack"))
			button.text = "%s\n遗物箱 | %dG\n奖池 %d" % [
				str(offer.get("name", "")),
				cost,
				int(offer.get("relic_count", 0)),
			]
			button.tooltip_text = str(offer.get("desc", "选择一个遗物奖励。"))
		elif kind == "CONSUMABLE":
			button.icon = _load_texture(ContentDB.consumable_asset_path(str(offer.get("item_id", offer.get("id", "")))))
			button.text = "%s\n道具 | %dG" % [str(offer.get("name", "")), cost]
			button.tooltip_text = str(offer.get("desc", "消耗道具。"))
		else:
			button.icon = _load_texture(ContentDB.building_asset_path(building_id, "thumb"))
			button.text = "%s\n%s | %dG\n已有 %d" % [
				str(offer.get("name", building_id)),
				_rarity_label(str(offer.get("rarity", "COMMON"))),
				cost,
				owned_count,
			]
			button.tooltip_text = str(offer.get("desc", "补充蓝图。"))
		button.disabled = purchased.has(offer_id) or int(run.get("gold", 0)) < cost
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(func(id := offer_id) -> void:
			_on_buy_pressed(id)
		)
		offers_grid.add_child(button)

func _rebuild_items_bar() -> void:
	for child in items_bar.get_children():
		child.queue_free()
	var held_items: Array = GameState.run_state.get("held_items", [])
	for item_id_variant: Variant in held_items:
		var item_id: String = str(item_id_variant)
		var item: Dictionary = ContentDB.consumable(item_id)
		var button := Button.new()
		button.custom_minimum_size = Vector2(160, 46)
		button.icon = _load_texture(ContentDB.consumable_asset_path(item_id))
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text = str(item.get("name", item_id))
		button.tooltip_text = str(item.get("desc", ""))
		button.disabled = item_id == "STAMP"
		button.pressed.connect(func(id := item_id) -> void:
			_on_item_pressed(id)
		)
		items_bar.add_child(button)

func _on_buy_pressed(offer_id: String) -> void:
	var result: Dictionary = GameState.buy_shop_offer(offer_id)
	if bool(result.get("ok", false)):
		var offer: Dictionary = result.get("offer", {})
		var kind: String = str(offer.get("kind", ""))
		if kind == "BLUEPRINT_PACK" or kind == "RELIC_PACK":
			AudioService.play_sfx("sfx_pack_open")
			feedback_label.text = "已打开 %s。" % str(offer.get("name", "卡包"))
		elif kind == "CONSUMABLE":
			AudioService.play_sfx("sfx_purchase")
			feedback_label.text = "获得道具：%s。" % str(offer.get("name", "道具"))
		else:
			AudioService.play_sfx("sfx_purchase")
			feedback_label.text = "获得蓝图：%s。" % str(offer.get("name", offer.get("building_id", "")))
	else:
		var reason: String = str(result.get("reason", "unavailable"))
		if reason == "not_enough_gold":
			feedback_label.text = "金币不足。"
		elif reason == "already_purchased":
			feedback_label.text = "这个商品已经售出。"
		else:
			feedback_label.text = "这个商品暂时不可用。"
	_refresh()

func _on_choice_pressed(choice_id: String) -> void:
	var result: Dictionary = GameState.choose_opened_pack_choice(choice_id)
	if bool(result.get("ok", false)):
		AudioService.play_sfx("sfx_book_flip")
		var choice: Dictionary = result.get("choice", {})
		feedback_label.text = "已选择：%s。" % str(choice.get("name", choice.get("id", "")))
	else:
		feedback_label.text = "这个奖励暂时不可用。"
	_refresh()

func _on_item_pressed(item_id: String) -> void:
	var result: Dictionary = GameState.use_consumable(item_id)
	if bool(result.get("ok", false)):
		feedback_label.text = "已使用道具：%s。" % item_id
	else:
		feedback_label.text = "这个道具需要在小镇中选择目标。"
	_refresh()

func _on_refresh_pressed() -> void:
	var result: Dictionary = GameState.refresh_shop()
	if bool(result.get("ok", false)):
		AudioService.play_sfx("sfx_money_scatter")
		feedback_label.text = "已花费 %dG 刷新补给站。" % int(result.get("cost", 0))
	else:
		var reason: String = str(result.get("reason", "unavailable"))
		if reason == "not_enough_gold":
			feedback_label.text = "刷新需要 %dG。" % int(result.get("cost", 0))
		elif reason == "unresolved_pack":
			feedback_label.text = "请先选择已打开卡包的奖励。"
		else:
			feedback_label.text = "暂时无法刷新补给站。"
	_refresh()

func _on_recycle_pressed() -> void:
	var building_id: String = _first_recyclable_blueprint_id(GameState.run_state)
	if building_id == "":
		feedback_label.text = "没有可回收的闲置蓝图。"
		AudioService.play_sfx("sfx_menu_button")
		return
	var result: Dictionary = GameState.recycle_blueprint(building_id)
	if bool(result.get("ok", false)):
		var building: Dictionary = ContentDB.building(building_id)
		AudioService.play_sfx("sfx_resource_submit")
		AudioService.play_sfx("sfx_checkout_coin")
		feedback_label.text = "已回收 %s，获得 %dG。" % [
			str(building.get("name", building_id)),
			int(result.get("value", 0)),
		]
	else:
		feedback_label.text = "暂时无法回收蓝图。"
		AudioService.play_sfx("sfx_menu_button")
	_refresh()

func _on_continue_pressed() -> void:
	AudioService.play_sfx("sfx__ui")
	if GameState.continue_after_shop():
		AudioService.play_music("bgm_bgm_planning_loop")
		SceneRouter.go_to_game()

func _owned_relic_summary(run: Dictionary) -> String:
	var relic_ids: Array = run.get("owned_relic_ids", [])
	if relic_ids.is_empty():
		return "无"
	var names: Array[String] = []
	for relic_id_variant: Variant in relic_ids.slice(0, min(3, relic_ids.size())):
		var relic: Dictionary = ContentDB.relic(str(relic_id_variant))
		names.append(str(relic.get("name", relic_id_variant)))
	var extra_count: int = relic_ids.size() - names.size()
	if extra_count > 0:
		names.append("+%d" % extra_count)
	return ", ".join(names)

func _inventory_summary(run: Dictionary) -> String:
	var inventory: Dictionary = run.get("inventory", {})
	var total: int = 0
	var types: int = 0
	for building_id: Variant in inventory.keys():
		var count: int = int(inventory.get(building_id, 0))
		if count <= 0:
			continue
		total += count
		types += 1
	return "%d 张 / %d 类" % [total, types]

func _first_recyclable_blueprint_id(run: Dictionary) -> String:
	var inventory: Dictionary = run.get("inventory", {})
	var best_id: String = ""
	var best_value: int = -1
	for building_id_variant: Variant in inventory.keys():
		var building_id: String = str(building_id_variant)
		if int(inventory.get(building_id, 0)) <= 0:
			continue
		var value: int = ShopRules.blueprint_recycle_value(ContentDB.building(building_id))
		if value > best_value:
			best_value = value
			best_id = building_id
	return best_id

func _choice_icon(choice: Dictionary) -> Texture2D:
	var kind := str(choice.get("kind", ""))
	var id := str(choice.get("id", ""))
	if kind == "RELIC":
		return _load_texture(ContentDB.relic_asset_path(id))
	return _load_texture(ContentDB.building_asset_path(id, "thumb"))

func _choice_kind_label(choice: Dictionary) -> String:
	var kind := str(choice.get("kind", choice.get("rarity", "")))
	if kind == "RELIC":
		return "遗物"
	if kind == "BLUEPRINT":
		return "蓝图"
	return _rarity_label(kind)

func _rarity_label(rarity: String) -> String:
	match rarity:
		"COMMON":
			return "普通"
		"RARE":
			return "稀有"
		"EPIC":
			return "史诗"
		"LEGENDARY":
			return "传说"
		_:
			return rarity

func _pack_icon_path(offer: Dictionary) -> String:
	var pack_id := str(offer.get("pack_id", offer.get("id", ""))).to_lower().replace("_", "-")
	var themed := ContentDB.ui_asset_path("blueprint-pack-%s" % pack_id)
	if themed != "":
		return themed
	return ContentDB.ui_asset_path("blueprint-pack")

func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path)
