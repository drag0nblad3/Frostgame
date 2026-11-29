extends TestCase


func test_hotseat_both_human_sides_and_snapshot() -> void:
	var c:=make_game(make_board(),[fig("wizard",0,Vector2(10,10)),fig("wizard",1,Vector2(20,20))],Dice.new(3))
	c.state.side_names.assign(["One","Two"])
	c.state.reaction_side=0
	check(c.state.human_controls(0))
	check(not c.state.human_controls(1))
	c.state.local_hotseat=true
	check(c.state.human_controls(0))
	check(c.state.human_controls(1))
	check(not c.state.human_controls(-1))
	c.state.active_id=2
	check_eq(HotseatOwnership.owner(c),1)
	var saved:=BattleSnapshot.capture(c)
	check(saved["state"]["local_hotseat"])
	var restored:=BattleSnapshot.rebuild(saved,db())
	check(restored!=null)
	if restored!=null:
		check(restored.state.local_hotseat)
		check_eq(HotseatOwnership.owner(restored),1)


func test_hotseat_interception_returns_to_moving_player() -> void:
	var c:=make_game(make_board(),[fig("thug",0,Vector2(12,11.5)),fig("thug",1,Vector2(10,10))],LoadedDice.new([8,1]))
	c.state.side_names.assign(["One","Two"])
	c.state.local_hotseat=true
	c.state.reaction_side=1
	c.state.forced_combat=true
	c.state.active_id=2
	c.state.active().actions_left=2
	check(c.move_to(MovePlanner.node_at(Vector2(14,10))))
	check(c.awaiting_reaction())
	check_eq(HotseatOwnership.owner(c),0)
	check(c.answer_intercept(false))
	check_eq(HotseatOwnership.owner(c),1)
	check_eq(c.state.active().pos,Vector2(14,10))


func test_both_players_get_fate_choice_before_damage() -> void:
	var a:=fig("thug",0,Vector2(10,10),1)
	var b:=fig("thug",1,Vector2(11,10),2)
	a.items.append({"gear":"gear_fate_stone"})
	b.items.append({"gear":"gear_fate_stone"})
	var c:=make_game(make_board(),[a,b],LoadedDice.new([12,12]))
	c.state.side_names.assign(["One","Two"])
	c.state.local_hotseat=true
	c.state.reaction_side=0
	c.state.active_id=1
	a.actions_left=2
	check(c.fight(2))
	check_eq(HotseatOwnership.owner(c),0)
	check(c.answer_fate_combat(false))
	check_eq(HotseatOwnership.owner(c),1)
	check_eq(a.health,10)
	check_eq(b.health,10)
	check(c.answer_fate_combat(false))
	check(c.state.pending_combat.is_empty())
	check(ActiveGear.ready(a,"gear_fate_stone"))
	check(ActiveGear.ready(b,"gear_fate_stone"))


func test_both_telescope_owners_decide_before_rolls() -> void:
	var a:=fig("wizard",0,Vector2(10,10),1)
	var b:=fig("wizard",1,Vector2(20,20),2)
	var c:=make_game(make_board(),[a,b],LoadedDice.new([10,12]))
	c.state.side_names.assign(["One","Two"])
	c.state.local_hotseat=true
	c.state.telescope_ready={0:true,1:true}
	c.start_game()
	check(c.state.pending_initiative)
	check_eq(HotseatOwnership.owner(c),0)
	check(c.answer_initiative(false))
	check_eq(HotseatOwnership.owner(c),1)
	check_eq((c.dice as LoadedDice).queue,[10,12])
	check(c.answer_initiative(true))
	check(not c.state.pending_initiative)
	check(c.state.telescope_ready.has(0))
	check(not c.state.telescope_ready.has(1))
