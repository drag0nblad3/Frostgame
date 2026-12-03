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
