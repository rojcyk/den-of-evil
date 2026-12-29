extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- footprint.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Actor := preload("res://game/world/interaction_controller.gd")
const Game := preload("res://game/main.gd")
const YardScene := preload("res://tests/fixtures/test_yard.tscn")
const Interactable := preload("res://game/world/interactable.gd")
const InteractableView := preload("res://game/world/interactable_view.gd")
const MainScene := preload("res://game/main.tscn")
const ChestModel := preload("res://game/world/obstacles/chest.glb")
const ViewportInput := preload("res://tests/viewport_input.gd")
const World := preload("res://game/world/world_simulation.gd")
const STEP := 1.0 / 60.0
const BOUNDS := Rect2i(-5, -5, 12, 12)
# Each pair gives the expected world directions for local right and forward.
const BASES := [
	[Vector2i.RIGHT, Vector2i.DOWN], [Vector2i.UP, Vector2i.RIGHT],
	[Vector2i.LEFT, Vector2i.UP], [Vector2i.DOWN, Vector2i.LEFT],
]

class Fixture extends Interactable:
	const EXAMINE_TEXT := "The object looks intact."
	var _approaches: Array[Vector2i]
	var extra_context: Array[Vector2i] = []
	var performed := 0
	var ticks := 0

	func _init(anchor: Vector2i, axis: Vector2i, cells: Dictionary[Vector2i, bool],
			approaches: Array[Vector2i] = []) -> void:
		super(anchor, axis, "Footprint fixture", cells)
		_approaches = approaches

	func actions() -> Array[StringName]:
		return [&"Examine"]

	func action_cells(_action: StringName) -> Array[Vector2i]:
		return world_cells(_approaches)

	func extra_context_cells() -> Array[Vector2i]:
		return extra_context

	func perform(action: StringName) -> Result:
		performed += 1
		return Result.new(action == &"Examine", EXAMINE_TEXT)

	func advance(_delta: float) -> bool:
		ticks += 1
		return false

var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_check_l_shape()
	_check_rotated_arches()
	_check_pivot_hole()
	_check_removal()
	_check_invalid_placement()
	await _check_viewport_feedback()
	print("Footprint tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_l_shape() -> void:
	var anchor := Vector2i(-1, 1)
	var cells: Dictionary[Vector2i, bool] = {
		Vector2i(0, 0): true, Vector2i(0, 1): true, Vector2i(0, 2): true,
		Vector2i(1, 2): true, Vector2i(2, 2): true,
	}
	for axes: Array in BASES:
		var right: Vector2i = axes[0]
		var forward: Vector2i = axes[1]
		var ruin := Fixture.new(anchor, forward, cells)
		var world := World.new({}, {}, {}, [ruin], BOUNDS)
		var registered := world.has_target(ruin)
		var blocked: Array[Vector2i] = []
		for offset in cells:
			var cell := anchor + right * offset.x + forward * offset.y
			blocked.append(cell)
			var context := world.pick(cell)
			var hit := world.pick(cell, ruin)
			registered = registered and not world.grid.has_floor(cell) and not context.ground \
				and context.targets == [ruin] and hit.primary == ruin and hit.tile == cell
		_record(registered, "Every blocked tile in the L shape facing %s selects the same object" % forward)

		var holes_are_free := true
		for offset: Vector2i in [Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(2, 1)]:
			var cell := anchor + right * offset.x + forward * offset.y
			var pick := world.pick(cell)
			holes_are_free = holes_are_free and world.grid.has_floor(cell) and pick.ground and pick.targets.is_empty()
		var inside := anchor + right + forward
		var start := anchor + right * 2 + forward
		var actor := world.add_actor(start)
		var entered := actor.move_to(inside) and _finish(world, actor) and actor.walk.tile == inside
		_record(holes_are_free and entered, "The player can enter the empty inside of the L shape facing %s" % forward)

		var outside := anchor + right * 3 + forward * 2
		var back_at_start := actor.move_to(start) and _finish(world, actor) and actor.walk.tile == start
		var requested := actor.move_to(outside)
		var planned := actor.walk.remaining_route()
		var clear := true
		for tick in 180:
			world.advance(STEP)
			for cell in blocked:
				clear = clear and not actor.walk.occupies(cell)
			if not actor.walk.is_moving():
				break
		_record(back_at_start and requested and not world.grid.connected(start, outside)
			and planned.size() > 1 and clear and actor.walk.tile == outside and not actor.walk.is_moving(),
			"A diagonal at the L shape facing %s detours without occupying its blocked corner" % forward)


func _check_rotated_arches() -> void:
	var anchor := Vector2i(1, -1)
	var cells: Dictionary[Vector2i, bool] = {
		Vector2i(-2, 0): true, Vector2i(-1, 0): false, Vector2i.ZERO: false,
		Vector2i(1, 0): false, Vector2i(2, 0): true,
	}
	for axes: Array in BASES:
		var right: Vector2i = axes[0]
		var forward: Vector2i = axes[1]
		var arch := Fixture.new(anchor, forward, cells, [Vector2i(-2, -1)])
		var neighbor := Fixture.new(anchor + right, forward, {})
		var pivot_neighbor := Fixture.new(anchor, forward, {})
		var world := World.new({}, {}, {}, [arch, neighbor, pivot_neighbor], BOUNDS)
		var floor_matches := world.has_target(arch)
		for col in range(-2, 3):
			var cell := anchor + right * col
			var passage := absi(col) < 2
			var pick := world.pick(cell, arch)
			var neighbors: Array[Interactable] = [arch]
			if col == 1:
				neighbors.append(neighbor)
			elif col == 0:
				neighbors.append(pivot_neighbor)
			floor_matches = floor_matches and pick.tile == cell and pick.ground == passage \
				and world.grid.has_floor(cell) == passage and pick.targets == neighbors and pick.primary == arch
		_record(floor_matches, "An arch facing %s owns two blocked pillars and three walkable cells" % forward)
		var overlap := world.pick(neighbor.tile, arch)
		_record(overlap.tile == neighbor.tile and overlap.ground and overlap.primary == arch
			and overlap.targets == [arch, neighbor],
			"Picking the side opening of an arch facing %s keeps its floor and both distinct targets" % forward)
		var overhang := world.pick(anchor + right * 3, arch)
		_record(overhang.tile == anchor + right * 2 and not overhang.ground
			and overhang.primary == arch and overhang.targets == [arch],
			"An overhang on an arch facing %s picks its nearby pillar and leaves the pivot's targets out" % forward)

		var crossed := true
		for col in range(-1, 2):
			var passage := anchor + right * col
			var start := passage + forward
			var goal := passage - forward
			var actor := world.add_actor(start)
			var moved := actor.move_to(goal) and actor.walk.remaining_route() == [passage, goal]
			var arrived := moved and _finish(world, actor) and actor.walk.tile == goal
			var returned := arrived and actor.move_to(start) and actor.walk.remaining_route() == [passage, start] \
				and _finish(world, actor) and actor.walk.tile == start
			crossed = crossed and returned
			world.remove_actor(actor)
		_record(crossed, "The player can walk both ways through all three openings of an arch facing %s" % forward)

		var pillar := anchor - right * 2
		var approach := pillar - forward
		var actor := world.add_actor(pillar + forward * 2)
		var resolutions: Array[bool] = []
		actor.resolved.connect(func(target: Interactable, action: StringName, result: Interactable.Result) -> void:
			resolutions.append(target == arch and action == &"Examine" and result.success))
		var requested := actor.interact(arch, &"Examine")
		world.advance(STEP)
		var on_the_way := actor.walk.is_moving() and arch.performed == 0 and resolutions.is_empty()
		var arrived := _finish(world, actor) and actor.walk.tile == approach
		world.advance(STEP)
		_record(requested and on_the_way and arrived and actor.walk.direction == forward
			and arch.performed == 1 and resolutions == [true],
			"Examine on an arch facing %s reaches its rotated far-side approach and faces the near pillar" % forward)


func _check_pivot_hole() -> void:
	var pivot := Vector2i(1, 1)
	var cells: Dictionary[Vector2i, bool] = {Vector2i(-2, 0): false, Vector2i.RIGHT: true}
	var object := Fixture.new(pivot, Vector2i.DOWN, cells)
	var world := World.new({}, {}, {}, [object], BOUNDS)
	var ground := world.pick(pivot)
	var hit := world.pick(pivot, object)
	_record(world.grid.has_floor(pivot) and ground.ground and ground.targets.is_empty()
		and hit.tile == pivot + Vector2i.RIGHT and hit.primary == object and not hit.ground,
		"A hole at the pivot keeps its floor while overhanging geometry selects the nearest owned cell")


func _check_removal() -> void:
	var anchor := Vector2i.RIGHT
	var shared := Vector2i(2, 0)
	var fixed := Vector2i(3, 0)
	var walkable := Vector2i.ONE
	var shape: Dictionary[Vector2i, bool] = {
		Vector2i.ZERO: true, Vector2i.RIGHT: true, Vector2i(2, 0): true, Vector2i.DOWN: false,
	}
	var first := Fixture.new(anchor, Vector2i.DOWN, shape, [Vector2i.DOWN])
	var second := Fixture.new(shared, Vector2i.DOWN, {Vector2i.ZERO: true, Vector2i.DOWN: true})
	var original_context := Vector2i(-1, 0)
	var changed_context := Vector2i(-1, 1)
	first.extra_context = [original_context, original_context]
	var world := World.new({fixed: &"rock"}, {}, {}, [first, second, first], BOUNDS)
	var graph := world.grid
	var pick := world.pick(shared, second)
	world.advance(STEP)
	_record(pick.targets == [second, first] and not pick.ground and first.ticks == 1 and second.ticks == 1
		and world.pick(original_context).targets == [first],
		"Overlapping footprints offer each target once and tick each registered object once")
	pick = null

	shape.clear()
	shape[Vector2i(0, -3)] = true
	first.extra_context = [changed_context]
	_record(world.pick(anchor).targets == [first] and world.pick(anchor + Vector2i(0, -3)).targets.is_empty()
		and not graph.has_floor(anchor) and graph.has_floor(walkable)
		and world.pick(original_context).targets == [first] and world.pick(changed_context).targets.is_empty(),
		"Changing the source cells or context leaves the registered placement intact")

	var actor := world.add_actor(Vector2i(0, -2))
	var refused: Array[bool] = []
	actor.resolved.connect(func(_target: Interactable, _action: StringName, result: Interactable.Result) -> void:
		refused.append(not result.success))
	var requested := actor.interact(first, &"Examine")
	world.advance(STEP)
	var diagonal_was_blocked := not graph.connected(Vector2i.ZERO, walkable)
	var removals := [0]
	first.removed.connect(func() -> void: removals[0] += 1)
	world.remove_target(first)
	world.remove_target(first)
	_record(removals == [1] and world.grid == graph and not world.has_target(first)
		and world.pick(anchor).targets.is_empty() and world.pick(walkable).targets.is_empty()
		and world.pick(fixed).targets.is_empty() and world.pick(original_context).targets.is_empty()
		and world.pick(changed_context).targets.is_empty() and world.pick(shared).targets == [second],
		"Removal clears every context tile for one object and preserves the overlapping target")
	_record(diagonal_was_blocked and graph.connected(Vector2i.ZERO, walkable) and graph.has_floor(anchor)
		and not graph.has_floor(shared) and not graph.has_floor(fixed),
		"Removal restores a freed diagonal while overlap and fixed terrain keep their cells blocked")

	first.actions_changed.emit()
	var removed_target: WeakRef = weakref(first)
	var completed := _finish(world, actor)
	_record(requested and completed and refused == [true] and first.performed == 0,
		"Removing the multi-tile target cancels a pending action without performing it")
	first = null
	_record(removed_target.get_ref() == null, "Removing a footprint releases the object and its tile references")

	world.remove_target(second)
	_record(graph.has_floor(shared) and graph.has_floor(shared + Vector2i.DOWN) and not graph.has_floor(fixed)
		and world.pick(shared).targets.is_empty() and world.pick(shared + Vector2i.DOWN).targets.is_empty(),
		"Removing the last blocker restores all its cleared floor cells and context entries")


func _check_invalid_placement() -> void:
	var bounds := Rect2i(12, -5, 4, 4)
	var edge := Vector2i(15, -4)
	var shape: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true, Vector2i.RIGHT: true}
	var outside := Fixture.new(edge, Vector2i.DOWN, shape)
	var world := World.new({}, {}, {}, [outside], bounds)
	_record(not world.placement_error.is_empty() and not world.has_target(outside)
		and world.grid.has_floor(edge) and world.pick(edge).targets.is_empty()
		and world.pick(edge + Vector2i.RIGHT).targets.is_empty(),
		"A footprint crossing the current map boundary is rejected without partial registration")

	var diagonal := Fixture.new(edge + Vector2i.LEFT, Vector2i.ONE, shape)
	world = World.new({}, {}, {}, [diagonal], bounds)
	_record(not world.placement_error.is_empty() and not world.has_target(diagonal)
		and world.grid.has_floor(diagonal.tile) and world.pick(diagonal.tile).targets.is_empty(),
		"A noncardinal placement leaves no occupied floor or context entries")

	var corrected := Fixture.new(edge, Vector2i.UP, shape)
	var border := Fixture.new(bounds.position, Vector2i.DOWN, {Vector2i.ZERO: false},
		[Vector2i.LEFT, Vector2i.DOWN])
	world = World.new({}, {}, {}, [corrected, border], bounds)
	var approach := border.tile + Vector2i.DOWN
	var actor := world.add_actor(approach)
	var requested := actor.interact(border, &"Examine")
	world.advance(STEP)
	_record(world.placement_error.is_empty() and world.has_target(corrected) and world.has_target(border)
		and not world.grid.has_floor(edge) and world.pick(edge + Vector2i.LEFT).targets == [corrected]
		and requested and actor.walk.tile == approach and border.performed == 1,
		"A corrected rotation places the shape and an off-map approach leaves a valid border action usable")


func _check_viewport_feedback() -> void:
	var pivot := Vector2i(-2, 1)
	var passage := Vector2i(1, 1)
	var approach := passage + Vector2i.UP
	var cells: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true, passage - pivot: false}
	var target := Fixture.new(pivot, Vector2i.DOWN, cells, [approach - pivot])
	var game := MainScene.instantiate() as Game
	var settings_path := "user://den-of-evil-footprint-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	game.get_node("HUD").settings_path = settings_path
	var yard = YardScene.instantiate()
	yard.name = "Map"
	yard.targets.append(target)
	game.get_node("WorldManager").add_child(yard)
	root.size = Vector2i(1056, 672)
	root.add_child(game)
	game.camera._orbit(Vector2(230, 520))
	var view := InteractableView.new(target, ChestModel)
	view.model.position.x = passage.x - pivot.x
	game.yard.add_child(view)
	for frame in 4:
		await physics_frame

	var screen := game.camera.unproject_position(Vector3(1.05, 0.42, 1.08))
	var pick := game._pick(screen)
	var expected_pick := root.get_visible_rect().has_point(screen) and pick != null \
		and pick.tile == passage and pick.ground and pick.primary == target
	# Headless has no desktop cursor. Feed the camera ray pick to the hover presenter.
	game._update_hint(pick)
	var hint := game.hud.action_hint
	_record(expected_pick and hint.text == target.hint() and _hint_over(game, passage),
		"A camera pick on a non-anchor passage places hover feedback over the clicked cell")

	ViewportInput.click(root, screen)
	for tick in 90:
		await physics_frame
		if target.performed > 0:
			break
	await process_frame
	_record(target.performed == 1 and game.walk.tile == approach and not game.walk.is_moving()
		and hint.text == Fixture.EXAMINE_TEXT and _hint_over(game, passage),
		"Clicking the passage moves to its approach and places the result over the nearby cell")

	game.queue_free()
	await process_frame
	if FileAccess.file_exists(settings_path):
		DirAccess.remove_absolute(settings_path)


func _hint_over(game: Game, cell: Vector2i) -> bool:
	var height := game.ground.height_at(Vector2(cell)) + 1.85
	var expected_x := game.camera.unproject_position(Vector3(cell.x, height, cell.y)).x
	var hint := game.hud.action_hint
	return hint.visible and absf(hint.get_global_rect().get_center().x - expected_x) <= 1.0


func _finish(world: World, actor: Actor) -> bool:
	for tick in 180:
		world.advance(STEP)
		if not actor.walk.is_moving():
			return true
	return false


func _record(passed: bool, label: String) -> void:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
