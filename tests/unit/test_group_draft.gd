extends TestCase


func _group() -> GameController:
	var units: Array[Figure]=[fig("wizard",0,Vector2(5,5)),fig("thug",0,Vector2(8,5)),fig("thug",0,Vector2(5,8)),fig("wizard",1,Vector2(30,30))]
	var c:=make_game(make_board(),units,LoadedDice.new([12,4,15,10]))
	c.start_game()
	check(c.begin_group([1,2]))
	return c


func test_multiple_destinations_are_only_intentions() -> void:
	var c:=_group()
	var bi:=BattleInput.new(c,null,null,null)
	bi.group_draft.sync(c.state)
	var rng:=c.dice._rng.state
	var events:=c.history.size()
	check(bi.group_draft.assign_point(bi,1,Vector2(4,5)))
	check(bi.group_draft.assign_point(bi,2,Vector2(9,5)))
	check(not bi.group_draft.assign_point(bi,3,Vector2(6,8)))
	check_eq(bi.group_draft.destinations.size(),2)
	check_eq(c.state.active_id,-1)
	check_eq(c.state.figure(2).pos,Vector2(8,5))
	check_eq(c.history.size(),events)
	check_eq(c.dice._rng.state,rng)


func test_resolve_group_point_after_activation() -> void:
	var c:=_group()
	var bi:=BattleInput.new(c,null,null,null)
	bi.group_draft.sync(c.state)
	check(bi.group_draft.assign_point(bi,2,Vector2(9,5)))
	var p: Dictionary=bi.group_draft.destinations[2]
	check(c.activate(2))
	bi.mode="move"
	bi.movement=c.movement_options()
	check_eq(BattleGroupDraft.resolve_node(bi,p),MovePlanner.node_at(Vector2(9,5)))
	c.state.figure(4).pos=Vector2(9,5)
	bi.movement=c.movement_options()
	check(BattleGroupDraft.resolve_node(bi,p)==null,"occupied destination is rejected")


func test_group_intentions_expire_before_second_pass() -> void:
	var c:=_group()
	var bi:=BattleInput.new(c,null,null,null)
	bi.group_draft.sync(c.state)
	check(bi.group_draft.assign_point(bi,2,Vector2(9,5)))
	check(c.activate(2))
	c.end_activation()
	check(c.activate(1))
	c.end_activation()
	check_eq(c.state.group.stage,GroupActivation.SECOND)
	bi.group_draft.sync(c.state)
	check(bi.group_draft.destinations.is_empty())
