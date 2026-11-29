extends TestCase
## Movement caches must give the same answers as the uncached rules.


func test_piece_index_finds_every_nearby_piece() -> void:
	var b := ScenarioLoader.load_id("treasure_skirmish", db(), terrain()).board
	for x in range(-2, 75, 3):
		for y in range(-2, 75, 3):
			var p := Vector2(x, y) * 0.5
			var near := b.pieces_near(p)
			for piece in b.pieces:
				if piece.rect.grow(BoardPieceIndex.REACH - 0.001).has_point(p):
					check(near.has(piece), "%s missing near %s" % [piece.kind.id, p])


func test_cached_step_costs_match_uncached_for_each_mover_kind() -> void:
	var s := ScenarioLoader.load_id("treasure_skirmish", db(), terrain())
	check(s.board.has_ramps or s.board.has_ground_profiles, "board exercises terrain travel")
	for type in ["thug", "snow_leopard", "animated_skull"]:
		var mover := fig(type, 0, Vector2(18, 18), 99)
		var grid := MoveGrid.new(s.board, mover, s.figures)
		var mismatches := 0
		for x in range(0, int(36.0/MoveGrid.STEP)+1, 4):
			for y in range(0, int(36.0/MoveGrid.STEP)+1, 4):
				var a := Vector2i(x, y)
				for d: Vector2i in MoveGrid.NEIGHBORS:
					var expected := grid.segment_cost(MoveGrid.to_pos(a), MoveGrid.to_pos(a + d))
					var first := grid.step_cost(a, a + d)
					var second := grid.step_cost(a, a + d)
					if not (_same(expected, first) and _same(expected, second)):
						mismatches += 1
		check_eq(mismatches, 0, type)


func test_terrain_change_clears_mover_step_cache() -> void:
	var b := make_board([], Vector2(12, 12))
	var mover := fig("thug", 0, Vector2(2, 2), 1)
	var a := MovePlanner.node_at(Vector2(4,4))
	var next := a+Vector2i.RIGHT
	check(is_equal_approx(MoveGrid.new(b, mover).step_cost(a, next), MoveGrid.STEP))
	var rough := BoardLoader.from_dict({"size": [12, 12], "pieces": [{"kind": "rubble", "rect": [3, 3, 3, 3]}]}, terrain()).pieces[0]
	check(rough.kind.move_mult > 1.0, "rubble is rough ground")
	b.pieces.append(rough)
	b.invalidate_terrain()
	check(MoveGrid.new(b, mover).step_cost(a, next) > MoveGrid.STEP + 0.001)
	check(b.pieces_near(Vector2(4.5, 4.5)).has(rough))


func _same(x: float, y: float) -> bool:
	return (is_inf(x) and is_inf(y)) or is_equal_approx(x, y)
