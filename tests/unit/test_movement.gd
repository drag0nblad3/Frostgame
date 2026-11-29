extends TestCase


func _reach(c: GameController, id: int) -> MoveReach:
	c.state.active_id = id
	c.state.active().actions_left = 2
	return c.reach()


func test_open_ground_full_move() -> void:
	var c := make_game(make_board(), [fig("thug", 0, Vector2(10, 10))], Dice.new(1))
	var r := _reach(c, 1)
	check(r.can_reach(MovePlanner.node_at(Vector2(16, 10))), "6\" straight is reachable")
	check(not r.can_reach(MovePlanner.node_at(Vector2(17, 10))), "7\" is too far")


func test_rough_terrain_costs_double() -> void:
	var board := make_board([["rubble", 11, 0, 10, 36]])
	var c := make_game(board, [fig("thug", 0, Vector2(10, 10))], Dice.new(1))
	var r := _reach(c, 1)
	check(r.can_reach(MovePlanner.node_at(Vector2(13, 10))), "1\" clear + 2\" rough = 5\"")
	check(not r.can_reach(MovePlanner.node_at(Vector2(14.5, 10))), "1\" clear + 3.5\" rough = 8\"")


func test_ruins_block_movement() -> void:
	var board := make_board([["ruin", 12, 0, 2, 36]])
	var c := make_game(board, [fig("thug", 0, Vector2(10, 10))], Dice.new(1))
	var r := _reach(c, 1)
	check(not r.can_reach(MovePlanner.node_at(Vector2(15, 10))), "can't pass a wall across the table")


func test_move_stops_on_contact() -> void:
	var c := make_game(make_board(), [fig("thug", 0, Vector2(10, 10)), fig("thug", 1, Vector2(13, 10))], Dice.new(1))
	var r := _reach(c, 1)
	check(r.can_reach(MovePlanner.node_at(Vector2(12, 10))), "can reach contact")
	check(not r.can_reach(MovePlanner.node_at(Vector2(13, 10))), "can't stand on the enemy")
	check(not r.can_reach(MovePlanner.node_at(Vector2(15, 10))), "can't pass through contact")


func test_second_move_is_half() -> void:
	var c := make_game(make_board(), [fig("thug", 0, Vector2(10, 10))], Dice.new(1))
	c.state.active_id = 1
	var f := c.state.active()
	f.actions_left = 2
	check(c.move_to(MovePlanner.node_at(Vector2(16, 10))), "first move")
	check_eq(MoveRules.allowance(f), 3.0, "second move allowance")
	check(not c.reach().can_reach(MovePlanner.node_at(Vector2(20, 10))), "4\" second move too far")
	check(c.move_to(MovePlanner.node_at(Vector2(19, 10))), "3\" second move")
	check(not c.can_move(), "out of actions")


func test_cannot_move_in_combat() -> void:
	var c := make_game(make_board(), [fig("thug", 0, Vector2(10, 10)), fig("thug", 1, Vector2(11, 10))], Dice.new(1))
	c.state.active_id = 1
	c.state.active().actions_left = 2
	check(not c.can_move(), "engaged figures stay put")


func test_run_for_it_and_talisman() -> void:
	var f := fig("wizard",0,Vector2(10,10))
	var t := fig("thug",1,Vector2(10,14))
	var c := make_game(make_board(),[f,t],Dice.new(2))
	c.state.active_id=f.id
	f.actions_left=f.action_limit()
	f.items.append({"gear":RunForIt.TALISMAN,"gear_info":RedKingRewards.catalog()[RunForIt.TALISMAN]})
	check(RunForIt.ready(c))
	check(not RunForIt.reach(c).can_reach(MovePlanner.node_at(Vector2(15,10))))
	check(RunForIt.reach(c,true).can_reach(MovePlanner.node_at(Vector2(15,10))))
	check(not RunForIt.reach(c,true).can_reach(MovePlanner.node_at(Vector2(10,13.5))))
	check(RunForIt.apply(c,MovePlanner.node_at(Vector2(15,10)),true))
	check_eq(f.pos,Vector2(15,10))
	check_eq(f.actions_left,0)
	check(not ActiveGear.ready(f,RunForIt.TALISMAN))

## The fresh AI route must be identical to normal movement, while avoiding
## a second reach search. A previous action invalidates the decision.
func test_fresh_flat_route_matches_normal_move() -> void:
	var a:=make_game(make_board(),[fig("thug",0,Vector2(10,10))],Dice.new(7))
	var b:=make_game(make_board(),[fig("thug",0,Vector2(10,10))],Dice.new(7))
	var r:=_reach(a,1)
	_reach(b,1)
	var n:=MovePlanner.node_at(Vector2(13,10))
	check(r.can_reach(n))
	check(not b.move_from_fresh_flat_reach(n,r),"foreign controller rejected")
	var before:=MoveGrid.evaluations
	check(a.move_from_fresh_flat_reach(n,r))
	check_eq(MoveGrid.evaluations,before,"no repeated reach search")
	check(b.move_to(n))
	check_eq(a.state.active().pos,b.state.active().pos)
	check_eq(a.state.active().actions_left,b.state.active().actions_left)
	check_eq(a.dice._rng.state,b.dice._rng.state)
	check_eq(BattleRecord.pack(a.history),BattleRecord.pack(b.history))
	check_eq(a.command_history,b.command_history)
	check(not a.move_from_fresh_flat_reach(n,r),"stale reach rejected")


func test_fresh_flat_route_rejects_unreachable_destination() -> void:
	var c:=make_game(make_board(),[fig("thug",0,Vector2(10,10))],Dice.new(7))
	var r:=_reach(c,1)
	check(not c.move_from_fresh_flat_reach(MovePlanner.node_at(Vector2(35,35)),r))
	check_eq(c.state.active().actions_left,2)


func test_fresh_flat_exit_matches_normal_exit() -> void:
	var a:=make_game(make_board(),[fig("thug",0,Vector2(2,10))],Dice.new(7))
	var b:=make_game(make_board(),[fig("thug",0,Vector2(2,10))],Dice.new(7))
	var r:=_reach(a,1)
	_reach(b,1)
	var n:=MovePlanner.node_at(Vector2(0.5,10))
	check(a.can_exit_table(n,r))
	check(a.exit_from_fresh_flat_reach(n,r))
	check(b.exit_table(n))
	check(a.state.figure(1).exited)
	check_eq(BattleRecord.pack(a.history),BattleRecord.pack(b.history))
	check_eq(a.command_history,b.command_history)

func test_distance_fields_keep_precise_targets_and_recent_entries() -> void:
	var b:=make_board([],Vector2(5,5))
	var a:=Vector2(2,2)
	var offset:=Vector2(2.1,2)
	var node:=MovePlanner.node_at(a)
	var first:=MovePlanner.distance_field(b,a)
	var second:=MovePlanner.distance_field(b,offset)
	check_eq(first[node],0.0)
	check(is_equal_approx(float(second[node]),0.1))
	var builds:=MovePlanner.field_builds
	check_eq(MovePlanner.distance_field(b,a),first)
	check_eq(MovePlanner.field_builds,builds)
	# Synthetic entries exercise eviction without a full cache of board searches.
	for i in MovePlanner.FIELD_CACHE_LIMIT-2:
		MovePlanner._store_field(b,"fixture:"+str(i),{})
	MovePlanner.distance_field(b,a)
	MovePlanner._store_field(b,"new",{})
	check_eq(b.field_cache.size(),MovePlanner.FIELD_CACHE_LIMIT)
	check(b.field_cache.has(a),"hot target survives eviction")
	check(not b.field_cache.has(offset),"least recent field evicted")
	b.invalidate_terrain()
	check(b.field_cache.is_empty())


func test_exit_fields_follow_current_permitted_edges() -> void:
	var b:=make_board([],Vector2(12,12))
	var c:=make_game(b,[fig("thug",0,Vector2(6,6))],Dice.new(1))
	var corner:=MovePlanner.node_at(Vector2(0.5,0.5))
	var doorway:=MovePlanner.node_at(Vector2(0.5,6))
	var normal:=MovePlanner.exit_field(c.state,0)
	check_eq(normal[corner],0.0)
	c.state.scenario_special="underground_library"
	var library:=MovePlanner.exit_field(c.state,0)
	check(float(library[corner])>0.0,"corner no longer an exit")
	check_eq(library[doorway],0.0)
	var builds:=MovePlanner.field_builds
	check_eq(MovePlanner.exit_field(c.state,0),library)
	check_eq(MovePlanner.field_builds,builds)
	c.state.scenario_special=""
	check_eq(MovePlanner.exit_field(c.state,0),normal)
