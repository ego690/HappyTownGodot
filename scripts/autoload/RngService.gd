extends Node

var rng := RandomNumberGenerator.new()
var run_seed: int = 0
var world_map_seed: int = 0

func _ready() -> void:
	randomize_seed()

func set_seed_value(seed_value: int) -> void:
	rng.seed = seed_value

func set_run_seed(seed_value: int) -> void:
	run_seed = seed_value
	set_seed_value(seed_value)

func set_world_map_seed(seed_value: int) -> void:
	world_map_seed = seed_value

func randomize_seed() -> void:
	rng.randomize()
	run_seed = rng.seed

func randf() -> float:
	return rng.randf()

func randi_range(from: int, to: int) -> int:
	return rng.randi_range(from, to)

func pick(items: Array) -> Variant:
	if items.is_empty():
		return null
	return items[randi_range(0, items.size() - 1)]

func weighted_pick(items: Array, weight_key: String = "weight") -> Variant:
	if items.is_empty():
		return null
	var total_weight: float = 0.0
	for item: Variant in items:
		if typeof(item) == TYPE_DICTIONARY:
			total_weight += max(0.0, float(item.get(weight_key, 0.0)))
	if total_weight <= 0.0:
		return pick(items)
	var roll: float = rng.randf_range(0.0, total_weight)
	var cursor: float = 0.0
	for item: Variant in items:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		cursor += max(0.0, float(item.get(weight_key, 0.0)))
		if roll <= cursor:
			return item
	return items.back()
