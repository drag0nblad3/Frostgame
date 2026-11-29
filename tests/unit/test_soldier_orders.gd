extends TestCase


func test_orders_are_individual_not_soldier_type_defaults() -> void:
	var a:=fig("thug",0,Vector2(10,10),1)
	var b:=fig("thug",0,Vector2(12,10),2)
	var wizard:=fig("wizard",0,Vector2(14,10),3)
	var orders:=SoldierOrders.new()
	check_eq(orders.order_for(a),"manual")
	check(orders.set_order(a,"escort"))
	check(orders.set_order(b,"retrieve"))
	check_eq(orders.order_for(a),"escort")
	check_eq(orders.order_for(b),"retrieve")
	check(not orders.set_order(wizard,"engage"))
	check(not orders.set_order(a,"invalid"))
	check(orders.set_order(a,"manual"))
	check_eq(orders.order_for(a),"manual")
	check_eq(orders.order_for(b),"retrieve")


func test_escort_moves_toward_carrier_without_spending_action() -> void:
	var units: Array[Figure]=[fig("thug",0,Vector2(10,10)),fig("wizard",0,Vector2(8,10)),fig("thug",0,Vector2(15,10)),fig("thug",1,Vector2(30,30))]
	var c:=make_game(make_board(),units,Dice.new(17))
	c.state.active_id=1
	c.state.active().actions_left=2
	units[2].treasure_id=0
	var bi:=BattleInput.new(c,null,null,null)
	bi.mode="move"
	bi.movement=c.movement_options()
	var before:=c.dice._rng.state
	var node: Variant=SoldierOrders.escort_node(bi)
	check(node!=null)
	if node!=null:
		check(bi.movement.cost.has(node))
		check(bi.movement.world(node).distance_to(BattleSpace.center(units[2]))<3.0)
	check_eq(units[0].pos,Vector2(10,10))
	check_eq(units[0].actions_left,2)
	check_eq(c.dice._rng.state,before)


func test_order_availability_respects_pending_reaction() -> void:
	var units: Array[Figure]=[fig("thug",0,Vector2(10,10)),fig("thug",1,Vector2(15,10))]
	var c:=make_game(make_board(),units,Dice.new(4))
	c.state.active_id=1
	c.state.active().actions_left=2
	var bi:=BattleInput.new(c,null,null,null)
	check(SoldierOrders.allowed(bi))
	c.state.pending_intercept={"mover":1}
	check(not SoldierOrders.allowed(bi))
