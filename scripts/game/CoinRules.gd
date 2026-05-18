class_name CoinRules
extends RefCounted

const MAX_VISIBLE_COINS := 48
const PICKUP_RADIUS := 28.0
const GRAVITY := 420.0

static func create_coin(id: String, value: int, position: Vector2, velocity: Vector2 = Vector2.ZERO) -> Dictionary:
	return {
		"id": id,
		"value": value,
		"position": position,
		"velocity": velocity,
		"collected": false,
	}

static func step_coin(coin: Dictionary, delta: float, bounds: Rect2) -> Dictionary:
	var next := coin.duplicate(true)
	var velocity: Vector2 = next.get("velocity", Vector2.ZERO)
	var position: Vector2 = next.get("position", Vector2.ZERO)
	velocity.y += GRAVITY * delta
	position += velocity * delta
	position.x = clampf(position.x, bounds.position.x, bounds.position.x + bounds.size.x)
	position.y = clampf(position.y, bounds.position.y, bounds.position.y + bounds.size.y)
	next["velocity"] = velocity
	next["position"] = position
	return next

static func collect_near(coins: Array, pointer: Vector2, radius: float = PICKUP_RADIUS) -> Dictionary:
	var collected_value: int = 0
	var collected_count: int = 0
	var remaining: Array = []
	for coin: Dictionary in coins:
		var position: Vector2 = coin.get("position", Vector2.ZERO)
		if position.distance_to(pointer) <= radius:
			collected_value += int(coin.get("value", 0))
			collected_count += 1
		else:
			remaining.append(coin)
	return {
		"collected_value": collected_value,
		"collected_count": collected_count,
		"remaining": remaining,
	}

static func cap_visible(coins: Array) -> Array:
	if coins.size() <= MAX_VISIBLE_COINS:
		return coins
	return coins.slice(coins.size() - MAX_VISIBLE_COINS, coins.size())
