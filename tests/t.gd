# Shared assertions and reporting for the SILONG game tests.
#
# Deliberately small. Each case file extends SceneTree, makes a Runner,
# calls check() a few times, and finishes. The output is laid out like the
# website's Jest output so the two sets of figures read the same way.

class_name SilongTest


class Runner:
	var _name := ""
	var _passes := 0
	var _failures: Array[String] = []
	var _started := 0

	func _init(case_name: String) -> void:
		_name = case_name
		_started = Time.get_ticks_msec()

	## One assertion. Prints nothing unless it fails.
	func check(description: String, condition: bool) -> void:
		if condition:
			_passes += 1
		else:
			_failures.append(description)

	func equal(description: String, got, expected) -> void:
		if typeof(got) == TYPE_FLOAT or typeof(expected) == TYPE_FLOAT:
			check(description + "  (got %s, expected %s)" % [got, expected],
				is_equal_approx(float(got), float(expected)))
		else:
			check(description + "  (got %s, expected %s)" % [got, expected],
				got == expected)

	func near(description: String, got: float, expected: float, tolerance: float) -> void:
		check(description + "  (got %f, expected %f +/- %f)" % [got, expected, tolerance],
			absf(got - expected) <= tolerance)

	## Prints the result and returns the exit code.
	func finish(title: String) -> int:
		var ms := Time.get_ticks_msec() - _started
		if _failures.is_empty():
			print("PASS  tests/%s.gd" % _name)
			print("  ✓ %s (%d ms)" % [title, ms])
			print("")
			print("Tests:       %d passed, %d total" % [_passes, _passes])
			print("Time:        %.3f s" % (ms / 1000.0))
			return 0

		print("FAIL  tests/%s.gd" % _name)
		print("  ✕ %s (%d ms)" % [title, ms])
		for f in _failures:
			print("      - %s" % f)
		print("")
		print("Tests:       %d passed, %d failed, %d total"
			% [_passes, _failures.size(), _passes + _failures.size()])
		return 1


## Loads the real game scene and hands back the real player node, so the
## farm tests call the same functions the hoe and plant buttons call.
## Nothing here reimplements a rule -- it only puts the player where a
## tapping finger would have put them.
class Farm:
	const GRASS := 0
	const SOIL := 2

	var scene: Node
	var player: Node
	var tilemap: TileMapLayer

	func _init(tree_root: Node) -> void:
		scene = load("res://scenes/game.tscn").instantiate()
		tree_root.add_child(scene)
		for n in scene.get_children():
			var s = n.get_script()
			if s != null and str(s.resource_path).ends_with("player.gd"):
				player = n
		if player != null:
			tilemap = player.tilemap

	## A farm plot that is free, in the order the plots are laid out.
	func free_plot(index: int = 0) -> Vector2i:
		# Explicitly typed: player is a plain Node here, so the compiler
		# cannot infer what get_plantable_tiles() returns.
		var plots: Array = player.get_plantable_tiles()
		return plots[index]

	## Any tile that is NOT one of the marked planting plots.
	func tile_outside_the_plots() -> Vector2i:
		var plots: Array = player.get_plantable_tiles()
		var candidate := Vector2i(-40, -40)
		while plots.has(candidate):
			candidate += Vector2i(1, 0)
		return candidate

	## Puts the player where they would be standing to use a tool here.
	func stand_on(tile: Vector2i) -> void:
		player.global_position = tilemap.to_global(tilemap.map_to_local(tile))

	func tile_kind(tile: Vector2i) -> int:
		return tilemap.get_cell_source_id(tile)

	func make_grass(tile: Vector2i) -> void:
		tilemap.set_cell(tile, GRASS, Vector2i(0, 0))

	func make_soil(tile: Vector2i) -> void:
		tilemap.set_cell(tile, SOIL, Vector2i(3, 3))

	## Plants a real tree node on a tile, the way use_plant() records one,
	## for the tests that need a plot to be already occupied.
	func put_tree_on(tile: Vector2i) -> Node:
		var tree = load("res://scenes/tree.tscn").instantiate()
		scene.add_child(tree)
		tree.global_position = tilemap.to_global(tilemap.map_to_local(tile))
		player.planted_trees[tile] = {"node": tree, "stage": 0, "seed_type": "narra_seed"}
		return tree
