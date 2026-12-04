extends TestCase


func _equip(f: Figure) -> void:
	f.items.append({"gear":RatFlute.ITEM,"gear_info":PerilousRewards.catalog()[RatFlute.ITEM]})


func test_flute_affects_visible_rats_only() -> void:
	var a:=fig("thug",0,Vector2(4,4))
	var rat:=fig("giant_rat",-1,Vector2(6,4))
	var other:=fig("giant_rat",-1,Vector2(4,6))
	var b:=fig("thug",1,Vector2(7,4))
	var c:=make_game(make_board(),[a,rat,other,b],LoadedDice.new([1,19,10]))
	c.state.turn=2
	c.state.active_id=a.id
	a.actions_left=2
	_equip(a)
	check(BattleScenarioAction.execute(c,"pd_rat_flute"))
	check_eq(a.actions_left,1)
	check_eq(rat.action_limit(),0)
	check(not RatFlute.skips(other))
	check(not RatFlute.skips(b))
	check_eq((c.dice as LoadedDice).queue,[10])
	check(ActiveGear.has(a,RatFlute.ITEM))
	check(not BattleScenarioAction.execute(c,"pd_rat_flute"))


func test_calm_allows_withdrawal_not_base_overlap() -> void:
	var a:=fig("thug",0,Vector2(4,4))
	var rat:=fig("giant_rat",-1,Vector2(5,4))
	var c:=make_game(make_board(),[a,rat],LoadedDice.new([]))
	c.state.turn=3
	rat.used_gear[RatFlute.CALM]=3
	rat.used_gear[RatFlute.SKIP]=true
	check(Contact.in_combat(c.state.figures,a))
	check(MoveRules.can_move(a,c.state.figures))
	var grid:=MoveGrid.new(c.state.board,a,c.state.figures)
	check(not grid.stops(Vector2i(16,16)))
	check(not grid.open(Vector2i(20,16)))
	check(not c._displacement.guard_can_intercept(a,rat,[]))
	RatFlute.finish_activation(rat)
	check(not RatFlute.skips(rat))
	check(MoveRules.can_move(a,c.state.figures))
	c.state.turn=4
	check(not MoveRules.can_move(a,c.state.figures))
	check(MoveGrid.new(c.state.board,a,c.state.figures).stops(Vector2i(16,16)))


func test_natural_twenty_interrupts_and_restores_activation() -> void:
	var a:=fig("thug",0,Vector2(4,4))
	var rat:=fig("giant_rat",-1,Vector2(6,4))
	var b:=fig("thug",1,Vector2(10,10))
	var c:=make_game(make_board(),[a,rat,b],LoadedDice.new([20,10,10,10,10]))
	c.state.active_id=a.id
	c.state.turn=2
	a.actions_left=2
	rat.activated=true
	_equip(a)
	check(BattleScenarioAction.execute(c,"pd_rat_flute"))
	check_eq(c.state.active(),rat)
	check_eq(c.state.current_side(),-1)
	check(not RatFlute.skips(rat))
	check(Bot.resume_activation(c))
	check_eq(c.state.active(),a)
	check_eq(c.state.turn,2)
	check_eq(a.actions_left,1)
	check(rat.activated)
	check(not RatFlute.interrupting(c.state))
	check(Contact.figures_touch(a,rat))


func test_layered_retaliation_preserves_group_and_control() -> void:
	var board:=make_board([],Vector2(20,16))
	board.floor_layout={"surfaces":[{"id":"street","rect":[0,0,20,16],"level":0},{"id":"roof","rect":[2,2,16,12],"level":3}],"solids":[[2,2.8,2,16,0.2,12]]}
	var a:=fig("wizard",0,Vector2(4,4))
	var rat:=fig("giant_rat",0,Vector2(6,4))
	var rival:=fig("thug",1,Vector2(10,10))
	for f in [a,rat,rival]:
		f.surface_id="roof"
		f.elevation=3.0
	var c:=make_game(board,[a,rat,rival],LoadedDice.new([20,10,10,10,10]))
	c.state.active_id=a.id
	c.state.turn=2
	c.state.group.stage=GroupActivation.SECOND
	c.state.group.side=0
	c.state.group.members.assign([a.id])
	c.state.group.pending.assign([a.id])
	a.actions_left=1
	rat.controller_id=a.id
	rat.activated=true
	_equip(a)
	check(BattleScenarioAction.execute(c,"pd_rat_flute"))
	check_eq(rat.side,-1)
	check_eq(c.state.active(),rat)
	check(Bot.resume_activation(c))
	check_eq(c.state.active(),a)
	check_eq(c.state.group.stage,GroupActivation.SECOND)
	check_eq(c.state.group.pending,[a.id])
	check_eq(a.actions_left,0)
	check_eq(rat.side,0)
	check_eq(rat.controller_id,a.id)
	check(rat.activated)
	check(Contact.figures_touch(a,rat))


func test_multiple_enraged_rats_resume_in_sequence() -> void:
	var a:=fig("thug",0,Vector2(8,8))
	var first:=fig("giant_rat",-1,Vector2(6,8))
	var second:=fig("giant_rat",-1,Vector2(10,8))
	var rival:=fig("thug",1,Vector2(16,16))
	var c:=make_game(make_board(),[a,first,second,rival],LoadedDice.new([20,20,10,10,10,10,10,10]))
	c.state.active_id=a.id
	c.state.turn=2
	a.actions_left=2
	_equip(a)
	check(BattleScenarioAction.execute(c,"pd_rat_flute"))
	check_eq(c.state.active(),first)
	check(Bot.resume_activation(c))
	check_eq(c.state.active(),second)
	check(Bot.resume_activation(c))
	check_eq(c.state.active(),a)
	check(not RatFlute.interrupting(c.state))
	check_eq(c.state.turn,2)
	check_eq(a.actions_left,1)


func test_bot_uses_flute_for_multiple_nearby_threats() -> void:
	var a:=fig("thug",0,Vector2(8,8))
	var first:=fig("giant_rat",-1,Vector2(6,8))
	var second:=fig("giant_rat",-1,Vector2(10,8))
	var c:=make_game(make_board(),[a,first,second],LoadedDice.new([1,1]))
	c.state.active_id=a.id
	a.actions_left=2
	_equip(a)
	check(RatFlute.bot_wants(c,a))
	second.side=0
	check(not RatFlute.bot_wants(c,a))
