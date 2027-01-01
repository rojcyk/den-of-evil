extends RefCounted
## Opt-in map content. The patrol has no combat AI or inventory. All movement,
## picking and damage use the same actors and owners as the rest of the world.

const Controller := preload("res://game/world/interaction_controller.gd")
const Mobile := preload("res://game/combat/melee_target.gd")
const Hit := preload("res://game/combat/damage_hit.gd")
const Pools := preload("res://game/characters/resource_pools.gd")

var id: StringName
var start: Vector2i
var end: Vector2i
var pause := 1.25
var speed := 1.4
var hostile := true
var evasion := 0.0
var block_chance := 0.0
var block_amount := 0.0
var hit: Hit
var rate := 1.0
var bonuses: Array[float] = []
var seed := 0


class Patrol:
	var actor: Controller
	var proxy: Mobile
	var goal: Vector2i
	var wait := 0.0

	func prepare(delta: float, route: RefCounted) -> void:
		if not actor.pools or not actor.pools.health or actor.walk.is_moving():
			return
		if actor.walk.tile == goal:
			goal = route.start if goal == route.end else route.end
			wait = route.pause
		wait = maxf(0.0, wait - delta)
		if wait == 0.0:
			var step := actor.walk.tile + (goal - actor.walk.tile).sign()
			if not actor.walk.follow([step], null, false) or actor.walk.steps_left() != 1:
				actor.walk.stop()
				wait = route.pause

	func snapshot(player: Controller) -> Dictionary:
		return {
			"id": proxy.placement_id, "tile": actor.walk.tile, "goal": goal, "wait": wait,
			"traveled": actor.walk.step_distance(), "facing": actor.walk.direction,
			"attack": player.melee.snapshot(),
		}


func initial() -> Dictionary:
	return {
		"id": id, "tile": start, "goal": end, "wait": pause,
		"traveled": 0.0, "facing": (end - start).sign(),
		"attack": Controller.Melee.new(null, {}).snapshot(),
	}


func bind(world: RefCounted, player: Controller, owner: Pools, definition: Hit.Stats.Definition,
		commit: Callable, data: Dictionary) -> Patrol:
	if not owner or not definition or not hit or not hit.valid_for(true):
		return null
	var patrol := Patrol.new()
	var cell := start
	var facing := (end - start).sign()
	var traveled := 0.0
	patrol.goal = end
	patrol.wait = pause
	if not data.is_empty():
		if data.size() != 7 or not data.get("id") is StringName or data.id != id \
				or not data.get("tile") is Vector2i or not data.get("goal") is Vector2i \
				or data.goal not in [start, end] or not data.get("facing") is Vector2i \
				or not data.get("attack") is Dictionary or not data.get("wait") is float \
				or not is_finite(data.wait) or data.wait < 0.0 or data.wait > pause \
				or not data.get("traveled") is float or not is_finite(data.traveled) \
				or data.traveled < 0.0 or data.traveled >= 1.0:
			return null
		cell = data.tile
		facing = data.facing
		traveled = data.traveled
		patrol.goal = data.goal
		patrol.wait = data.wait
		if cell != cell.clamp(start.min(end), start.max(end)) or facing != facing.sign():
			return null
	# Debug movement may have put the player on the patrol's occupied
	# tile. Restore that occupancy without relaxing any terrain checks.
	patrol.actor = world.add_actor_at(world.surface.at(cell), not data.is_empty())
	if not patrol.actor:
		return null
	patrol.actor.pools = owner
	var walk := patrol.actor.walk
	walk.speed = speed
	walk.direction = facing
	if traveled > 0.0:
		if patrol.wait > 0.0 or facing != (patrol.goal - cell).sign() \
				or not walk.resume_step(cell + facing, traveled):
			return null
	owner.depleted.connect(walk.stop)
	var proxy := Mobile.new(id, cell, owner, definition.name, hostile)
	proxy.description = definition.description
	proxy.evasion = evasion
	proxy.block_chance = block_chance
	proxy.block_amount = block_amount
	if not world.bind_mobile(patrol.actor, proxy):
		return null
	patrol.proxy = proxy
	player.melee.hit = hit
	player.melee.period = 1.0 / Controller.Melee.attacks_per_second(rate, bonuses)
	player.melee.commit = commit
	if not data.is_empty() and not player.melee.restore(data.attack, player.pools):
		return null
	return patrol
