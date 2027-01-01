extends RefCounted
## One repeat command on the actor's clock. The recovery gate belongs to
## the actor, even when a new movement command interrupts the animation.

const Target := preload("res://game/world/interactable.gd")
const Mobile := preload("res://game/combat/melee_target.gd")
const Door := preload("res://game/world/door.gd")
const Walk := preload("res://game/world/grid_walk.gd")
const Hit := preload("res://game/combat/damage_hit.gd")
const CONTACT := 13.0 / 30.0
const EPSILON := 0.0000001

enum Phase { IDLE, APPROACH, WINDUP, RECOVERY }

signal started
signal resolved(victim: Target, result: Hit.Result)

var phase := Phase.IDLE
var target: Target
var command := 0
var remaining := 0.0
var cooldown := 0.0
var restricted := false:
	set(value):
		restricted = value
		if value:
			cancel()

var hit: Hit
var commit: Callable
var period := 1.0
var _walk: Walk
var _targets: Dictionary[Target, Dictionary]
var _goal: Vector2i


func _init(walk: Walk, registry: Dictionary[Target, Dictionary]) -> void:
	_walk = walk
	_targets = registry


static func attacks_per_second(base: float, bonuses: Array[float]) -> float:
	var increase := 0.0
	for points in bonuses:
		increase += points
	return base * (1.0 + increase / 100.0)


func progress() -> float:
	if phase == Phase.WINDUP:
		return clampf(CONTACT - remaining / period, 0.0, CONTACT)
	if phase == Phase.RECOVERY:
		return clampf(1.0 - remaining / period, CONTACT, 1.0)
	return 0.0


func cancel() -> void:
	_unbind()
	phase = Phase.IDLE
	remaining = 0.0


func _detach() -> void:
	cancel()
	commit = Callable()
	hit = null
	_targets = {}
	_walk = null


func _unbind() -> void:
	if target:
		target.removed.disconnect(cancel)
		target.damage_owner.depleted.disconnect(_on_depleted)
		target = null
		_walk.stop()


func _on_depleted() -> void:
	# A lethal contact has committed. Drop the repeat command immediately,
	# but keep the rest of the swing visible until interrupted or complete.
	if phase == Phase.RECOVERY:
		_unbind()
	else:
		cancel()


func begin(victim: Target, source: Target.Health) -> bool:
	if not _valid(victim, source):
		return false
	if victim == target:
		return true
	cancel()
	command += 1
	_bind(victim)
	return _approach()


func _bind(victim: Target) -> void:
	target = victim
	target.removed.connect(cancel)
	target.damage_owner.depleted.connect(_on_depleted)
	_goal = victim.tile


func _valid(victim: Target, source: Target.Health) -> bool:
	return not restricted and source and source.health > 0.0 and hit and commit.is_valid() \
		and _targets.has(victim) and victim.damage_owner and victim.damage_owner.health > 0.0 \
		and victim.damage_owner != source and victim.layer == _walk.layer \
		and _walk.grid.is_target_loaded(victim) and victim.allows(Target.ATTACK)


func _approach() -> bool:
	phase = Phase.APPROACH
	_goal = target.tile
	remaining = 0.0
	var goals: Array[Vector2i] = []
	if target is Door:
		for cell: Vector2i in target.approaches:
			if _walk.grid.reaches_door(cell, target):
				goals.append(cell)
	else:
		var cells := target.footprint_cells()
		for cell in cells:
			for x in range(-1, 2):
				for y in range(-1, 2):
					var tile := cell + Vector2i(x, y)
					if not cells.has(tile) and _walk.grid.melee_link(tile, cell, target.layer, cells[cell]):
						goals.append(tile)
	if not goals.is_empty() and _walk.follow(goals, null, false, Walk.Search.NORMAL, target.layer):
		return true
	cancel()
	return false


func _face() -> bool:
	if _walk.is_moving():
		return false
	if target is Door:
		if not _walk.grid.reaches_door(_walk.tile, target):
			return false
		_walk.direction = target.face_from(_walk.tile)
		return true
	var cells := target.footprint_cells()
	var best := Vector2i.ZERO
	for cell in cells:
		if _walk.grid.melee_link(_walk.tile, cell, target.layer, cells[cell]):
			best = cell - _walk.tile
			if best.length_squared() == 1:
				break
	if best == Vector2i.ZERO:
		return false
	_walk.direction = best
	return true


# All actors have finished moving. A released strike enters RECOVERY before
# the first HP observer runs. A missed swing still consumes its whole period.
func advance(delta: float, source: Target.Health) -> void:
	var left := cooldown - delta if cooldown > 0.0 else 0.0
	cooldown = maxf(0.0, left)
	if not target:
		if phase == Phase.RECOVERY:
			remaining = cooldown
			if remaining <= EPSILON:
				cancel()
		return
	if not _valid(target, source):
		cancel()
		return
	if phase == Phase.WINDUP:
		remaining -= delta
		if remaining <= EPSILON:
			_release()
		return
	if phase == Phase.RECOVERY:
		remaining = cooldown
		if remaining > EPSILON:
			return
		phase = Phase.APPROACH
	if target.tile != _goal and _walk.is_moving():
		_approach()
		return
	if _walk.is_moving():
		return
	if not _face():
		_approach()
		return
	if cooldown <= EPSILON:
		# Carry fractional tick overrun through a continuous attack sequence.
		phase = Phase.WINDUP
		cooldown = period + left
		remaining = period * CONTACT + left
		started.emit()


func _release() -> void:
	var victim := target
	var contact := Hit.Contact.new()
	contact.connected = _face()
	if victim is Mobile:
		contact.evasion = victim.evasion
		contact.block_chance = victim.block_chance
		contact.block_amount = victim.block_amount
	phase = Phase.RECOVERY
	remaining = cooldown
	var result: Hit.Result = commit.call(victim.damage_owner, hit, contact)
	if not result:
		cancel()
		return
	resolved.emit(victim, result)


func snapshot() -> Dictionary:
	return {
		"command": command, "target": target.placement_id if target else &"",
		"phase": phase, "remaining": remaining, "cooldown": cooldown,
		"facing": _walk.direction if _walk else Vector2i.ZERO, "restricted": restricted,
	}


func restore(data: Dictionary, source: Target.Health) -> bool:
	if data.size() != 7 or not data.get("command") is int or data.command < 0 \
			or not data.get("target") is StringName or not data.get("restricted") is bool \
			or not data.get("phase") is int or data.phase not in Phase.values() \
			or not data.get("facing") is Vector2i or data.facing != data.facing.sign() \
			or not data.get("remaining") is float or not is_finite(data.remaining) \
			or not data.get("cooldown") is float or not is_finite(data.cooldown) \
			or data.cooldown < 0.0 or data.cooldown > period + EPSILON:
		return false
	command = data.command
	restricted = data.restricted
	cooldown = data.cooldown
	remaining = data.remaining
	phase = data.phase
	_walk.direction = data.facing
	if phase == Phase.IDLE:
		return data.target == &"" and remaining == 0.0
	if command == 0 or restricted:
		return false
	if data.target == &"":
		return phase == Phase.RECOVERY and remaining > 0.0 and remaining == cooldown \
			and remaining <= period * (1.0 - CONTACT) + EPSILON
	for victim in _targets:
		if victim.placement_id == data.target and _valid(victim, source):
			_bind(victim)
			if phase == Phase.APPROACH:
				return remaining == 0.0 and _approach()
			var expected := cooldown - (period * (1.0 - CONTACT) if phase == Phase.WINDUP else 0.0)
			return remaining > 0.0 and absf(remaining - expected) < EPSILON \
				and (phase == Phase.WINDUP or remaining <= period * (1.0 - CONTACT) + EPSILON)
	return false
