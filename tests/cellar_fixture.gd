extends RefCounted
## Prepare unrelated cellar scenarios through the same hearth actions as the player.

const Game := preload("res://game/main.gd")
const Hearth := preload("res://game/world/light_fixture.gd")
const Passage := preload("res://game/world/passage.gd")
const Command := preload("res://tests/yard_fixture.gd")


static func reveal(game: Game) -> Passage:
	var stairs := game.yard.targets_by_id.get(&"cellar_steps") as Passage
	if not stairs or not stairs.concealed:
		return stairs
	var hearth := game.yard.targets_by_id.get(&"cottage_hearth") as Hearth
	if not hearth:
		return null
	var was_lit := hearth.lit
	var ready := (not was_lit or Command.resolve(game, hearth, &"Extinguish")) \
		and (hearth.discovered or Command.resolve(game, hearth, &"Examine")) \
		and Command.resolve(game, hearth, Hearth.PULL)
	var relit := not was_lit or hearth.lit or Command.resolve(game, hearth, &"Light")
	game._place_player(game.walk.position)
	return stairs if ready and relit and not stairs.concealed else null
