extends TestCase


func _archer() -> GameController:
	var units: Array[Figure]=[fig("archer",0,Vector2(10,10)),fig("thug",1,Vector2(20,10))]
	var c:=make_game(make_board(),units,Dice.new(17))
	c.state.active_id=1
	c.state.active().actions_left=2
	return c


func _plan(c: GameController) -> Dictionary:
	return {"actor":1,"at":Vector3(11,0,10),"surface":"","turn":c.state.turn,"phase":c.state.phase,"actions":2,"moves":0,"rng":c.dice._rng.state,"history":c.history.size(),"key":"shoot","target":2}


func test_plain_move_allows_followup() -> void:
	var c:=_archer()
	var p:=_plan(c)
	check(c.commit_movement("move",MovePlanner.node_at(Vector2(11,10))))
	check(BattleFollowup.ready(c,p),"uninterrupted movement permits legal shot")
	check_eq(c.state.active().actions_left,1)
	check_eq(c.dice._rng.state,p["rng"])


func test_new_event_or_roll_invalidates_followup() -> void:
	var c:=_archer()
	var p:=_plan(c)
	check(c.commit_movement("move",MovePlanner.node_at(Vector2(11,10))))
	check(BattleFollowup.ready(c,p))
	c.dice.d20()
	check(not BattleFollowup.ready(c,p),"a roll interrupts the plan")
	c.dice._rng.state=p["rng"]
	c.emit("discovery")
	check(not BattleFollowup.ready(c,p),"new information interrupts the plan")


func test_displacement_or_illegal_target_invalidates_followup() -> void:
	var c:=_archer()
	var p:=_plan(c)
	check(c.commit_movement("move",MovePlanner.node_at(Vector2(11,10))))
	c.state.active().pos=Vector2(12,10)
	check(not BattleFollowup.ready(c,p))
	c.state.active().pos=Vector2(11,10)
	c.state.figure(2).out_of_action=true
	check(not BattleFollowup.ready(c,p))


func test_draft_lists_shot_without_consuming_actions_or_rng() -> void:
	var c:=_archer()
	var bi:=BattleInput.new(c,null,null,null)
	bi.mode="move"
	bi.movement=c.movement_options()
	bi.move_plan.destination=MovePlanner.node_at(Vector2(11,10))
	var rng:=c.dice._rng.state
	bi.followup.build(bi)
	check_eq(bi.followup.options.size(),1)
	if not bi.followup.options.is_empty():
		check_eq(bi.followup.options[0]["key"],"shoot")
	check_eq(c.state.active().pos,Vector2(10,10))
	check_eq(c.state.active().actions_left,2)
	check_eq(c.dice._rng.state,rng)
