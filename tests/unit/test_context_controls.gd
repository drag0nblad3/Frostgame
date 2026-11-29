extends TestCase


func test_context_attack_choices_are_legal_and_do_not_roll() -> void:
	var figs: Array[Figure]=[fig("thug",0,Vector2(10,10)),fig("thug",1,Vector2(11,10))]
	var c:=make_game(make_board(),figs,LoadedDice.new([15,10]))
	c.state.active_id=1
	c.state.active().actions_left=2
	var bi:=BattleInput.new(c,null,null,null)
	bi.available.assign(["fight","shoot"])
	check_eq(BattleInputTap.context_attack_options(bi,2),["fight"])
	check(BattleInputTap.context_attack_options(bi,1).is_empty())
	check_eq((c.dice as LoadedDice).queue,[15,10])
	check_eq(c.state.active().actions_left,2)


func test_context_shortcut_does_not_interrupt_an_existing_draft() -> void:
	var figs: Array[Figure]=[fig("thug",0,Vector2(10,10)),fig("thug",1,Vector2(11,10))]
	var c:=make_game(make_board(),figs,LoadedDice.new([15,10]))
	c.state.active_id=1
	c.state.active().actions_left=2
	var bi:=BattleInput.new(c,null,null,null)
	bi.mode="move"
	bi.available.assign(["fight","collect"])
	bi.move_plan.destination=Vector2i(1,1)
	check(not BattleInputTap.context_attack(bi,Vector2.ZERO))
	check(not BattleInputTap.context_collect(bi,Vector2.ZERO))
	check_eq(bi.move_plan.destination,Vector2i(1,1))
	check_eq((c.dice as LoadedDice).queue,[15,10])


func test_treasure_approach_is_a_legal_non_mutating_suggestion() -> void:
	var figs: Array[Figure]=[fig("thug",0,Vector2(10,10)),fig("thug",1,Vector2(30,30))]
	var c:=make_game(make_board(),figs,LoadedDice.new([15,10]))
	c.state.active_id=1
	c.state.active().actions_left=2
	c.state.treasures.append(TreasureToken.new(0,Vector2(20,10)))
	var bi:=BattleInput.new(c,null,null,null)
	bi.mode="move"
	bi.reach=c.reach()
	bi.movement=BattleSpace.movement(c,bi.mode,bi.reach)
	var node: Variant=bi.move_plan.suggest_treasure_node(bi)
	check(node!=null,"has an approaching node")
	if node!=null:
		check(bi.movement.cost.has(node))
		var target:=c._magic.treasure_magic.origin_world(c.state.treasure(0))
		check(bi.movement.world(node).distance_to(target)<TableSpace.to_world(Vector2(10,10),0.0).distance_to(target))
	check_eq(c.state.active().pos,Vector2(10,10))
	check_eq(c.state.active().actions_left,2)
	check_eq((c.dice as LoadedDice).queue,[15,10])
	check(bi.move_plan.destination==null)
