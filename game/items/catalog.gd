extends RefCounted
## Items refer to stable IDs. A stack limit of one means one item per slot.

const ITEMS := {
	&"coins": {
		"name": "Coins",
		"description": "Gold coins stamped with a star.",
		"icon": "res://game/ui/icons/coins.svg",
		"stack_limit": 9999,
	},
}
