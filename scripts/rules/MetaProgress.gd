class_name MetaProgress
extends RefCounted

const DEFAULT_EXTRA_BUILDING_IDS := [
	"CHAIN",
	"TAVERN",
	"CAFE",
	"PLAZA",
	"WAREHOUSE",
	"QUIET_LIBRARY",
	"GREENHOUSE_ROW",
	"STRIP_MALL",
	"SUBSTATION",
	"METRO_EXIT",
	"PROMENADE",
]

const DEFAULT_RELIC_IDS := [
	"TAG_ECON",
	"EXTRA_GRID",
	"BOOST_AMPLIFIER",
	"CROWD_GUIDE",
	"LONG_DAY",
	"HASTE_CORE",
	"INSTANT_REBATE",
	"BAD_NEIGHBOR_TAX",
	"TIN_COIN_BOX",
	"CLIPPED_COUPON",
	"RED_SALE_TAG",
]

const BUILDING_UNLOCK_COST_BY_RARITY := {
	"COMMON": 20,
	"RARE": 45,
	"EPIC": 90,
	"LEGENDARY": 160,
}

const RELIC_UNLOCK_COST_BY_ID := {
	"TAG_ECON": 30,
	"TAG_MID": 45,
	"TAG_LUX": 70,
	"GLOBAL_INC": 120,
	"EXTRA_GRID": 60,
	"RANDOM_BUFF": 80,
	"BOOST_AMPLIFIER": 90,
	"AURA_LENS": 80,
	"CROWD_GUIDE": 90,
	"LONG_DAY": 95,
	"BIG_SITE": 110,
	"COMPASS": 85,
	"HASTE_CORE": 110,
	"INSTANT_REBATE": 90,
	"CHAIN_COUPON": 95,
	"BAD_NEIGHBOR_TAX": 105,
	"CRUMPLED_RED_ENVELOPE": 30,
	"TIN_COIN_BOX": 30,
	"CLIPPED_COUPON": 35,
	"OLD_ADDRESS_BOOK": 40,
	"RED_SALE_TAG": 40,
	"ROLLED_FAIRY_LIGHTS": 35,
	"PLASTIC_MENU": 40,
	"TOOTHPICK_SAMPLE_CUP": 40,
	"NUMBER_07_TOKEN": 45,
	"MINI_NEON_LAMP": 45,
	"BRASS_POCKET_COMPASS": 45,
	"WARNING_TAPE_PIECE": 40,
	"THICK_ENVELOPE": 60,
	"POCKET_CASH_REGISTER": 60,
	"PIN_NAME_BADGE": 65,
	"GOLD_CARD_HOLDER": 68,
	"VELVET_RESERVED_SIGN": 72,
	"FLIP_DESK_CALENDAR": 68,
	"WORN_MEMBER_CARD": 68,
	"SMALL_MEGAPHONE": 72,
	"TINY_COPPER_LOCK": 72,
	"FOLDED_TOWN_MAP": 68,
	"OLD_MEASURING_TAPE": 68,
	"GOLDEN_SMALL_SCISSORS": 75,
	"RECEIPT_CLIP": 95,
	"WIND_UP_ALARM_CLOCK": 98,
	"BLANK_IOU_NOTE": 95,
	"BLACK_MAGNETIC_CARD": 105,
	"OLD_POCKET_WATCH": 105,
	"LITTLE_HAMMER_CHARM": 105,
	"STACK_OF_POSTCARDS": 145,
	"SOUVENIR_BADGE_BOX": 165,
}


static func default_unlocked_building_ids() -> Array[String]:
	var ids: Array[String] = []
	for hero_id: Variant in ContentDB.hero_starting_blueprints_by_id.keys():
		for building_id: Variant in ContentDB.hero_starting_blueprints(str(hero_id)).keys():
			_add_unique(ids, str(building_id))
	for building_id: String in DEFAULT_EXTRA_BUILDING_IDS:
		_add_unique(ids, building_id)
	for id: Variant in ContentDB.all_building_ids():
		var building_id: String = str(id)
		var building: Dictionary = ContentDB.building(building_id)
		if bool(building.get("supplement_only", building.get("supplementOnly", false))):
			_add_unique(ids, building_id)
		elif str(building.get("draft_pack_name", building.get("draftPackName", ""))) != "" and not bool(building.get("not_in_packs", building.get("notInPacks", false))):
			_add_unique(ids, building_id)
	return _valid_building_ids(ids)


static func default_unlocked_relic_ids() -> Array[String]:
	var ids: Array[String] = []
	for relic_id: String in DEFAULT_RELIC_IDS:
		_add_unique(ids, relic_id)
	return _valid_relic_ids(ids)


static func merge_default_unlocks(profile: Dictionary) -> Dictionary:
	var next_profile: Dictionary = profile.duplicate(true)
	next_profile["unlocked_building_ids"] = _valid_building_ids(_with_defaults(
		next_profile.get("unlocked_building_ids", []),
		default_unlocked_building_ids()
	))
	next_profile["unlocked_relic_ids"] = _valid_relic_ids(_with_defaults(
		next_profile.get("unlocked_relic_ids", []),
		default_unlocked_relic_ids()
	))
	return next_profile


static func building_unlock_cost(building: Dictionary) -> int:
	return int(BUILDING_UNLOCK_COST_BY_RARITY.get(str(building.get("rarity", "COMMON")), 30))


static func relic_unlock_cost(relic_id: String) -> int:
	if RELIC_UNLOCK_COST_BY_ID.has(relic_id):
		return int(RELIC_UNLOCK_COST_BY_ID[relic_id])
	var relic: Dictionary = ContentDB.relic(relic_id)
	return max(30, int(round(float(int(relic.get("cost", 50))) * 0.75)))


static func all_unlockable_building_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: Variant in ContentDB.all_building_ids():
		ids.append(str(id))
	ids.sort()
	return ids


static func all_unlockable_relic_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: Variant in ContentDB.all_relic_ids():
		var relic_id: String = str(id)
		var relic: Dictionary = ContentDB.relic(relic_id)
		if not bool(relic.get("isRoleRelic", relic.get("is_role_relic", false))):
			ids.append(relic_id)
	ids.sort()
	return ids


static func _with_defaults(values: Array, defaults: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for id: Variant in values:
		_add_unique(result, str(id))
	for id: String in defaults:
		_add_unique(result, id)
	return result


static func _valid_building_ids(values: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for id: String in values:
		if ContentDB.buildings_by_id.has(id):
			_add_unique(result, id)
	return result


static func _valid_relic_ids(values: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for id: String in values:
		var relic: Dictionary = ContentDB.relics_by_id.get(id, {})
		if not relic.is_empty() and not bool(relic.get("isRoleRelic", relic.get("is_role_relic", false))):
			_add_unique(result, id)
	return result


static func _add_unique(values: Array[String], id: String) -> void:
	if id != "" and not values.has(id):
		values.append(id)
