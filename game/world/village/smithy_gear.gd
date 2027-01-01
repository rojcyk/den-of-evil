extends RefCounted
## One bundle beside the village anvil. Only a fresh start creates these copies.

const TILE := Vector2i(11, 4)
const CONTENTS := [
	[&"iron_ring", 1, {
		"instance_id": &"smithy_strength", "level": 1, "identified": true, "inherent": {},
		"magical": [{"id": &"strength", "tier": &"base", "value": 15}],
	}],
	[&"iron_breastplate", 1, {
		"instance_id": &"smithy_plate", "level": 1, "identified": true, "inherent": {},
		"magical": [{"id": &"lighter", "tier": &"base", "value": 25}],
	}],
	[&"iron_sword", 1, {
		"instance_id": &"smithy_sword", "level": 1, "identified": true,
		"inherent": {"id": &"edge", "tier": &"base", "value": 5}, "magical": [],
	}],
	[&"iron_shield", 1, {
		"instance_id": &"smithy_shield", "level": 1, "identified": true, "inherent": {}, "magical": [],
	}],
	[&"iron_two_handed_sword", 1, {
		"instance_id": &"smithy_longsword", "level": 1, "identified": true, "inherent": {},
		"magical": [{"id": &"balanced", "tier": &"base", "value": 5}],
	}],
	[&"iron_ring", 1, {
		"instance_id": &"smithy_ring_a", "level": 1, "identified": true, "inherent": {},
		"magical": [
			{"id": &"max_health", "tier": &"base", "value": 20},
			{"id": &"max_mana", "tier": &"base", "value": 20},
		],
	}],
	[&"iron_ring", 1, {
		"instance_id": &"smithy_ring_b", "level": 1, "identified": true, "inherent": {},
		"magical": [
			{"id": &"max_health", "tier": &"base", "value": 20},
			{"id": &"max_mana", "tier": &"base", "value": 20},
		],
	}],
	[&"iron_sword", 1, {
		"instance_id": &"smithy_unknown", "level": 3, "identified": false,
		"inherent": {"id": &"edge", "tier": &"base", "value": 7},
		"magical": [{"id": &"strength", "tier": &"minor", "value": 2}],
	}],
]
