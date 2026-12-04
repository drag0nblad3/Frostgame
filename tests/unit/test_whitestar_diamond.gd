extends TestCase


func _equip(f: Figure) -> void:
	f.items.append({"gear":WhitestarDiamond.ITEM,"gear_info":PerilousRewards.catalog()[WhitestarDiamond.ITEM],"campaign_item":true})


func test_use_before_roll_consumes_diamond_not_randomness() -> void:
	var a:=fig("wizard",0,Vector2(4,4))
	var b:=fig("thug",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([1,20]))
	c.state.reaction_side=0
	_equip(a)
	var outcomes: Array[bool]=[]
	c._magic.resistance.attempt(a,24,func(ok: bool) -> void: outcomes.append(ok))
	check(c.state.pending_resistance.get("pre_roll",false))
	check(not BattleSnapshot.can_save(c))
	check(outcomes.is_empty())
	check_eq((c.dice as LoadedDice).queue,[1,20])
	check(not c._magic.resistance.answer(0))
	check(not c._magic.resistance.reroll_fate())
	check(BattleSpellAction.execute(c,"will_substitution",{"use":true}))
	check_eq(outcomes,[true])
	check_eq((c.dice as LoadedDice).queue,[1,20])
	check(a.items.is_empty())
	check(c.state.pending_resistance.is_empty())
	check(not BattleSpellAction.execute(c,"will_substitution",{"use":true}))


func test_decline_keeps_diamond_and_resolves_normal_roll() -> void:
	var a:=fig("thug",0,Vector2(4,4))
	var b:=fig("thug",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([1,20]))
	c.state.reaction_side=0
	_equip(a)
	var outcomes: Array[bool]=[]
	c._magic.resistance.attempt(a,16,func(ok: bool) -> void: outcomes.append(ok))
	check(BattleSpellAction.execute(c,"will_substitution",{"use":false}))
	check_eq(outcomes,[false])
	check(WhitestarDiamond.ready(a))
	check_eq((c.dice as LoadedDice).queue,[20])


func test_substitute_minimum_and_untargeted_roll() -> void:
	var a:=fig("wizard",0,Vector2(4,4))
	var b:=fig("thug",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([]))
	_equip(a)
	check_eq(WhitestarDiamond.use(c,a,16,4),12)
	check_eq(WhitestarDiamond.use(c,a,16,4),null)
	_equip(a)
	check_eq(WhitestarDiamond.use(c,a,-1,4),16)
	_equip(a)
	check_eq(WhitestarDiamond.use(c,a,40,4),20)


func test_raw_only_choice_returns_substituted_roll_without_empowerment() -> void:
	var a:=fig("wizard",0,Vector2(4,4))
	var b:=fig("thug",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([1,20]))
	c.state.reaction_side=0
	_equip(a)
	var rolls: Array[int]=[]
	c._magic.resistance.attempt_raw(a,-1,4,func(raw: int) -> void: rolls.append(raw))
	check(c.state.pending_resistance.get("raw_only",false))
	check(BattleSpellAction.execute(c,"will_substitution",{"use":true}))
	check_eq(rolls,[16])
	check_eq((c.dice as LoadedDice).queue,[1,20])
	check(a.items.is_empty())


func test_armed_diamond_only_replaces_next_will_roll() -> void:
	var a:=fig("thug",0,Vector2(4,4))
	var b:=fig("thug",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([1,13,4]))
	c.state.reaction_side=0
	c.state.active_id=a.id
	a.actions_left=2
	_equip(a)
	check(BattleScenarioAction.execute(c,"pd_whitestar_arm"))
	check_eq(a.actions_left,2)
	check_eq(c.dice.d20(),1)
	check_eq(StatRoll.will_raw(c,a,18,2),16)
	check(a.items.is_empty())
	check(not a.used_gear.has(WhitestarDiamond.ARMED))
	check_eq(StatRoll.will_raw(c,a,18,2),13)
