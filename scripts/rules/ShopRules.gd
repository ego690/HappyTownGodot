class_name ShopRules
extends RefCounted

const RelicEffectsLib := preload("res://scripts/rules/RelicEffects.gd")

const BLUEPRINT_PACK_MIN_COST := 30
const BLUEPRINT_PACK_MAX_COST := 60
const RELIC_PACK_COST := 85
const CONSUMABLE_OFFER_COUNT := 2
const BASE_REFRESH_COST := 15
const REFRESH_COST_STEP := 10
const INVESTOR_REFRESH_COST := 5
const RARITY_ORDER := ["COMMON", "RARE", "EPIC", "LEGENDARY"]
const BLUEPRINT_RECYCLE_VALUE_BY_RARITY := {
	"COMMON": 8,
	"RARE": 18,
	"EPIC": 36,
	"LEGENDARY": 72,
}

static func create_shop_state(run_state: Dictionary, offer_count: int = 4) -> Dictionary:
	var day: int = int(run_state.get("day", 1))
	var refresh_count: int = int(run_state.get("shop_refresh_count", 0))
	var offers: Array[Dictionary] = []
	offers.append_array(create_blueprint_pack_offers(day + refresh_count * 7, offer_count, run_state.get("unlocked_building_ids", [])))
	var relic_offer: Dictionary = create_relic_offer(day, run_state)
	if not relic_offer.is_empty():
		offers.append(relic_offer)
	offers.append_array(create_consumable_offers(day + refresh_count * 3))
	for idx in range(offers.size()):
		var offer: Dictionary = offers[idx]
		offer["cost"] = apply_relic_shop_discount(int(offer.get("cost", 0)), run_state)
		offers[idx] = offer
	return {
		"day": day,
		"offers": offers,
		"purchased_offer_ids": [],
		"opened_pack": {},
		"refresh_count": refresh_count,
		"refresh_cost": refresh_cost(run_state),
		"feedback_timer": 0.0,
	}

static func refresh_cost(run_state: Dictionary) -> int:
	if run_state.get("owned_relic_ids", []).has("ROLE_INVESTOR_REFRESH"):
		return INVESTOR_REFRESH_COST
	var refresh_count: int = int(run_state.get("shop_refresh_count", 0))
	return BASE_REFRESH_COST + refresh_count * REFRESH_COST_STEP

static func can_buy_offer(shop_state: Dictionary, offer_id: String, gold: int) -> Dictionary:
	var offer: Dictionary = find_offer(shop_state, offer_id)
	if offer.is_empty():
		return {"ok": false, "reason": "missing_offer"}
	if shop_state.get("purchased_offer_ids", []).has(offer_id):
		return {"ok": false, "reason": "already_purchased", "offer": offer}
	var cost: int = int(offer.get("cost", 0))
	if gold < cost:
		return {"ok": false, "reason": "not_enough_gold", "offer": offer}
	return {"ok": true, "offer": offer}

static func open_pack_choices(offer: Dictionary) -> Array[Dictionary]:
	var kind: String = str(offer.get("kind", ""))
	if kind == "BLUEPRINT_PACK":
		return _choice_dicts_for_buildings(offer.get("building_ids", []), str(offer.get("id", "")))
	if kind == "RELIC_PACK":
		return _choice_dicts_for_relics(offer.get("relic_ids", []), str(offer.get("id", "")))
	return []

static func find_pack_choice(opened_pack: Dictionary, choice_id: String) -> Dictionary:
	for choice: Dictionary in opened_pack.get("choices", []):
		if str(choice.get("id", "")) == choice_id:
			return choice
	return {}

static func find_offer(shop_state: Dictionary, offer_id: String) -> Dictionary:
	for offer: Dictionary in shop_state.get("offers", []):
		if str(offer.get("id", "")) == offer_id:
			return offer
	return {}

static func create_blueprint_pack_offers(day: int, count: int = 4, unlocked_building_ids: Array = []) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	var pack_names: Array[String] = _pack_names_for_unlocked(unlocked_building_ids)
	if pack_names.is_empty():
		return offers
	var start: int = (day * 3) % pack_names.size()
	var cursor: int = start
	while offers.size() < min(count, pack_names.size()):
		var pack_name: String = pack_names[cursor]
		var building_ids: Array[String] = _building_ids_for_pack_unlocked(pack_name, unlocked_building_ids)
		if not building_ids.is_empty():
			offers.append({
				"id": "pack_%d_%d" % [_stable_offset(pack_name, 100000), day],
				"kind": "BLUEPRINT_PACK",
				"name": "%s Pack" % pack_name,
				"desc": "Choose 1 of 3 blueprints.",
				"cost": blueprint_pack_cost(building_ids),
				"pack_name": pack_name,
				"building_ids": building_ids,
				"building_count": building_ids.size(),
			})
		cursor = (cursor + 5) % pack_names.size()
	return offers

static func create_relic_offer(day: int, run_state: Dictionary) -> Dictionary:
	var owned: Array = run_state.get("owned_relic_ids", [])
	var unlocked: Array = run_state.get("unlocked_relic_ids", [])
	var relic_ids: Array[String] = []
	for id: Variant in ContentDB.all_relic_ids():
		var relic_id: String = str(id)
		var relic: Dictionary = ContentDB.relic(relic_id)
		if relic.is_empty() or bool(relic.get("isRoleRelic", relic.get("is_role_relic", false))):
			continue
		if not unlocked.is_empty() and not unlocked.has(relic_id):
			continue
		if owned.has(relic_id):
			continue
		relic_ids.append(relic_id)
	relic_ids.sort()
	if relic_ids.is_empty():
		return {}
	var rotated: Array[String] = _rotated_strings(relic_ids, day * 4)
	return {
		"id": "relic_pack_%d" % day,
		"kind": "RELIC_PACK",
		"name": "Relic Case",
		"desc": "Choose 1 of 3 relics.",
		"cost": RELIC_PACK_COST,
		"relic_ids": rotated,
		"relic_count": rotated.size(),
	}

static func create_consumable_offers(day: int) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	var ids: Array[String] = []
	for id: Variant in ContentDB.all_consumable_ids():
		ids.append(str(id))
	ids.sort()
	if ids.is_empty():
		return offers
	var rotated: Array[String] = _rotated_strings(ids, day)
	for idx in range(min(CONSUMABLE_OFFER_COUNT, rotated.size())):
		var item_id: String = rotated[idx]
		var item: Dictionary = ContentDB.consumables_by_id.get(item_id, {})
		offers.append({
			"id": "item_%s_%d" % [item_id, day],
			"kind": "CONSUMABLE",
			"consumable_id": item_id,
			"name": item.get("name", item_id),
			"desc": item.get("desc", ""),
			"cost": int(item.get("cost", 20)),
			"count": 1,
		})
	return offers

static func blueprint_shop_cost(building: Dictionary) -> int:
	var base: int = int(building.get("blueprint_cost", building.get("blueprintCost", 0)))
	if base <= 0:
		base = max(5, int(ceil(float(int(building.get("cost", 10))) * 0.55)))
	return max(5, base)

static func blueprint_pack_cost(building_ids: Array[String]) -> int:
	if building_ids.is_empty():
		return BLUEPRINT_PACK_MIN_COST
	var total: int = 0
	for building_id: String in building_ids:
		total += blueprint_shop_cost(ContentDB.building(building_id))
	var average: float = float(total) / float(building_ids.size())
	var rounded: int = int(round((average * 0.35 + 30.0) / 5.0) * 5.0)
	return clampi(rounded, BLUEPRINT_PACK_MIN_COST, BLUEPRINT_PACK_MAX_COST)

static func blueprint_recycle_value(building: Dictionary) -> int:
	var rarity: String = str(building.get("rarity", "COMMON"))
	return int(BLUEPRINT_RECYCLE_VALUE_BY_RARITY.get(rarity, BLUEPRINT_RECYCLE_VALUE_BY_RARITY["COMMON"]))

static func apply_relic_shop_discount(cost: int, run_state: Dictionary) -> int:
	return RelicEffectsLib.blueprint_pack_cost(cost, run_state.get("owned_relic_ids", []))

static func _shop_candidate_building_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: Variant in ContentDB.all_building_ids():
		var building_id: String = str(id)
		var building: Dictionary = ContentDB.building(building_id)
		if building.is_empty():
			continue
		if bool(building.get("not_in_packs", building.get("notInPacks", false))):
			continue
		if bool(building.get("supplement_only", building.get("supplementOnly", false))):
			continue
		if bool(building.get("not_in_supplement_pack", building.get("notInSupplementPack", false))):
			continue
		ids.append(building_id)
	ids.sort()
	return ids

static func _unlocked_shop_candidate_building_ids(unlocked_building_ids: Array) -> Array[String]:
	var ids: Array[String] = []
	for building_id: String in _shop_candidate_building_ids():
		if unlocked_building_ids.is_empty() or unlocked_building_ids.has(building_id):
			ids.append(building_id)
	return ids

static func _pack_names() -> Array[String]:
	return _pack_names_for_unlocked([])

static func _pack_names_for_unlocked(unlocked_building_ids: Array) -> Array[String]:
	var names: Array[String] = []
	for building_id: String in _unlocked_shop_candidate_building_ids(unlocked_building_ids):
		var building: Dictionary = ContentDB.building(building_id)
		var pack_name: String = str(building.get("draft_pack_name", building.get("draftPackName", "")))
		if pack_name == "" or names.has(pack_name):
			continue
		names.append(pack_name)
	names.sort()
	return names

static func _building_ids_for_pack(pack_name: String) -> Array[String]:
	return _building_ids_for_pack_unlocked(pack_name, [])

static func _building_ids_for_pack_unlocked(pack_name: String, unlocked_building_ids: Array) -> Array[String]:
	var ids: Array[String] = []
	for building_id: String in _unlocked_shop_candidate_building_ids(unlocked_building_ids):
		var building: Dictionary = ContentDB.building(building_id)
		if str(building.get("draft_pack_name", building.get("draftPackName", ""))) == pack_name:
			ids.append(building_id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		var rarity_a: int = RARITY_ORDER.find(str(ContentDB.building(a).get("rarity", "COMMON")))
		var rarity_b: int = RARITY_ORDER.find(str(ContentDB.building(b).get("rarity", "COMMON")))
		if rarity_a == rarity_b:
			return a < b
		return rarity_a < rarity_b
	)
	return ids

static func _choice_dicts_for_buildings(building_ids: Array, salt: String) -> Array[Dictionary]:
	var ids: Array[String] = []
	for id: Variant in building_ids:
		ids.append(str(id))
	ids = _rotated_strings(ids, _stable_offset(salt, ids.size()))
	var choices: Array[Dictionary] = []
	for building_id: String in ids:
		if choices.size() >= min(3, ids.size()):
			break
		var building: Dictionary = ContentDB.building(building_id)
		choices.append({
			"id": "choice_%s" % building_id,
			"kind": "BLUEPRINT",
			"building_id": building_id,
			"name": building.get("name", building_id),
			"desc": building.get("desc", ""),
			"rarity": building.get("rarity", "COMMON"),
		})
	return choices

static func _choice_dicts_for_relics(relic_ids: Array, salt: String) -> Array[Dictionary]:
	var ids: Array[String] = []
	for id: Variant in relic_ids:
		ids.append(str(id))
	ids = _rotated_strings(ids, _stable_offset(salt, ids.size()))
	var choices: Array[Dictionary] = []
	for relic_id: String in ids:
		if choices.size() >= min(3, ids.size()):
			break
		var relic: Dictionary = ContentDB.relic(relic_id)
		choices.append({
			"id": "choice_%s" % relic_id,
			"kind": "RELIC",
			"relic_id": relic_id,
			"name": relic.get("name", relic_id),
			"desc": relic.get("desc", ""),
		})
	return choices

static func _rotated_strings(values: Array[String], offset: int) -> Array[String]:
	var result: Array[String] = []
	if values.is_empty():
		return result
	var start: int = posmod(offset, values.size())
	for idx in range(values.size()):
		result.append(values[(start + idx) % values.size()])
	return result

static func _stable_offset(value: String, modulo: int) -> int:
	if modulo <= 0:
		return 0
	var total: int = 0
	for idx in range(value.length()):
		total += value.unicode_at(idx)
	return total % modulo
