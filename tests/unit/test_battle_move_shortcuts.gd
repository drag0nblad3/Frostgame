extends TestCase


func _draft(c: GameController) -> BattleInput:
	var bi:=BattleInput.new(c,null,null,null)
	bi.mode="move"
	bi.movement=c.movement_options()
	return bi


func test_engagement_suggestion_uses_legal_nodes() -> void:
	var units: Array[Figure]=[fig("thug",0,Vector2(10,10)),fig("thug",1,Vector2(14,10))]
	var c:=make_game(make_board(),units,Dice.new(4))
	c.state.active_id=1
	c.state.active().actions_left=2
	var bi:=_draft(c)
	var n: Variant=BattleMoveShortcuts.engagement(bi)
	check(n!=null)
	if n!=null:
		check(bi.movement.cost.has(n))
		var p:=bi.movement.world(n)
		check(Contact.touches_position(units[1],Vector2(p.x,p.z),p.y))
	check_eq(units[0].pos,Vector2(10,10))
	check_eq(units[0].actions_left,2)


func test_extraction_target_respects_scenario_door() -> void:
	var units: Array[Figure]=[fig("thug",0,Vector2(3,3)),fig("thug",1,Vector2(28,28))]
	var c:=make_game(make_board(),units,Dice.new(4))
	c.state.active_id=1
	c.state.active().actions_left=2
	c.state.scenario_special="underground_library"
	var bi:=_draft(c)
	var target: Variant=BattleMoveShortcuts.extraction_target(bi)
	check(target!=null)
	if target!=null:
		check(ScenarioObjectives.exit_allowed(c.state,Vector2(target.x,target.z),0))
		check(TreasureRules.edge_distance(c.state.board,Vector2(target.x,target.z))<=Figure.BASE_RADIUS+0.01)
	check_eq(units[0].pos,Vector2(3,3))


func test_cover_is_reachable_and_does_not_commit() -> void:
	var units: Array[Figure]=[fig("thug",0,Vector2(10,10)),fig("thug",1,Vector2(28,28))]
	var c:=make_game(make_board([["rubble",13,9,2,2]]),units,Dice.new(4))
	c.state.active_id=1
	c.state.active().actions_left=2
	var bi:=_draft(c)
	var n: Variant=BattleMoveShortcuts.cover(bi)
	check(n!=null)
	if n!=null:
		check(bi.movement.cost.has(n))
		var p:=bi.movement.world(n)
		check(Geom.point_rect_distance(Vector2(p.x,p.z),c.state.board.pieces[0].rect)<=LineOfSight.COVER_REACH)
	check_eq(units[0].pos,Vector2(10,10))
	check_eq(units[0].actions_left,2)
