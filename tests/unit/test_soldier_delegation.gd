extends TestCase


func _game() -> GameController:
	var c:=make_game(make_board(),[fig("thug",0,Vector2(10,10)),fig("thug",1,Vector2(25,25))],Dice.new(17))
	c.state.active_id=1
	c.state.active().actions_left=2
	return c


func test_order_is_a_replayable_preference_and_survives_snapshot() -> void:
	var c:=_game()
	var rng:=c.dice._rng.state
	var checkpoint:=BattleSnapshot.capture(c)
	check(c.set_standing_order(1,"retrieve"))
	check_eq(c.state.active().standing_order,"retrieve")
	check_eq(c.state.active().actions_left,2)
	check_eq(c.dice._rng.state,rng)
	check_eq(c.history.size(),0)
	check_eq(c.command_history.size(),1)
	check(BattleReplay.verify(checkpoint,db(),c.command_history,[])["ok"])
	var restored:=BattleSnapshot.rebuild(BattleSnapshot.capture(c),db())
	check(restored!=null)
	if restored!=null:
		check_eq(restored.state.active().standing_order,"retrieve")


func test_campaign_orders_use_roster_ids_not_battle_ids() -> void:
	var c:=_game()
	var f:=c.state.active()
	f.campaign_id=8
	f.standing_order="escort"
	c.state.figure(2).campaign_id=3
	c.state.figure(2).standing_order="guard"
	var d: Dictionary={"units":[{"id":3,"standing_order":"cover"},{"id":8},{"id":9}]}
	CampaignOrders.record(d,c.state,0)
	check_eq(d["units"][0]["standing_order"],"cover")
	check_eq(d["units"][1]["standing_order"],"escort")
	check(not d["units"][2].has("standing_order"))
	check_eq(CampaignOrders.normalize("invalid"),"manual")


func test_safe_route_and_nearby_hostile() -> void:
	var c:=_game()
	var node:=MovePlanner.node_at(Vector2(12,10))
	var options:=c.movement_options()
	check(SoldierDelegation.safe_route(c,options,node))
	c.state.figure(2).pos=Vector2(12,11.5)
	options=c.movement_options()
	check(not SoldierDelegation.safe_route(c,options,node))
	c.state.figure(2).pos=Vector2(25,25)
	c.state.scenario_special="haunted_houses"
	check(not SoldierDelegation.safe_route(c,c.movement_options(),node))


func test_uninterrupted_move_stops_on_extra_event() -> void:
	var c:=_game()
	var f:=c.state.active()
	var p: Dictionary={"actor":f.id,"at":Vector3(12,0,10),"surface":f.surface_id,"turn":c.state.turn,"phase":c.state.phase,"actions":f.actions_left,"moves":f.moves_taken,"rng":c.dice._rng.state,"history":c.history.size(),"health":f.health,"items":f.items.duplicate(true),"used_gear":f.used_gear.duplicate(true)}
	check(c.commit_movement("move",MovePlanner.node_at(Vector2(12,10))))
	check(SoldierDelegation.uninterrupted(c,p))
	c.emit("test_extra_event",{})
	check(not SoldierDelegation.uninterrupted(c,p))
