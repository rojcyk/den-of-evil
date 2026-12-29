extends RefCounted

const ASHWICK_WIND := "res://game/audio/ashwick/wind.ogg"
const ASHWICK_WOLF := "res://game/audio/ashwick/wolf.ogg"
const ASHWICK_AMBIENCE := [ASHWICK_WIND, ASHWICK_WOLF]


static func wait_for_release(tree: SceneTree, paths: Array) -> bool:
	var cached := func(path: String) -> bool: return ResourceLoader.has_cached(path)
	# The dummy mixer advances in real time even when the runner fixes the frame delta.
	for frame in 200:
		if not paths.any(cached):
			return true
		OS.delay_usec(1000)
		await tree.process_frame
	return not paths.any(cached)
