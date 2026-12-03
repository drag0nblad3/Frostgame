extends TestCase


func _equip(f: Figure) -> void:
	f.items.append({"gear":PersistencePotion.ITEM,"gear_info":PerilousRewards.catalog()[PersistencePotion.ITEM],"campaign_item":true})


func _defeats(c: GameController) -> int:
	var count:=0
	for e in c.history:
		if e.type=="out_of_action":
			count+=1
	return count


func test_persistence_expires_after_three_subsequent_turns() -> void:
	var a:=fig("thug",0,Vector2(4,4))
	var b:=fig("thug",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([]))
	c.state.turn=2
	_equip(a)
	c._hurt(a,a.health,b,false)
	check(a.in_play())
	check_eq(a.health,0)
	check_eq(a.action_limit(),2)
	check(a.items.is_empty())
	check_eq(_defeats(c),0)
	for turn in [2,3,4]:
		c.state.turn=turn
		PersistencePotion.end_turn(c)
		check(a.in_play())
	c.state.turn=5
	PersistencePotion.end_turn(c)
	check(a.out_of_action)
	check_eq(_defeats(c),1)
	check(PersistencePotion.victory_after_turn(c.state))
	PersistencePotion.end_turn(c)
	check_eq(_defeats(c),1)


func test_next_damage_ends_persistence_even_after_healing() -> void:
	var a:=fig("thug",0,Vector2(4,4))
	var b:=fig("thug",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([]))
	_equip(a)
	c._hurt(a,a.health,b,false)
	c._magic._heal(a,5)
	c._hurt(a,0,b,false)
	check(a.in_play())
	c._hurt(a,1,b,false)
	check(a.out_of_action)
	check_eq(a.health,0)
	check(not PersistencePotion.active(a))
	check_eq(_defeats(c),1)


func test_checkpoint_and_final_settlement() -> void:
	var a:=fig("thug",0,Vector2(4,4))
	var b:=fig("thug",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],Dice.new(1))
	c.state.turn=4
	_equip(a)
	c._hurt(a,a.health,b,false)
	var saved:=BattleSnapshot.capture(c)
	var resumed:=BattleSnapshot.rebuild(saved,db())
	check(resumed!=null)
	if resumed==null:
		return
	var restored:=resumed.state.figure(a.id)
	check(PersistencePotion.active(restored))
	check(restored.in_play())
	check_eq(restored.used_gear[PersistencePotion.UNTIL],7)
	restored.exited=true
	resumed._flow._finish(0)
	check(restored.out_of_action)
	check(resumed.state.over)
	check_eq(_defeats(resumed),1)
	check(not PersistencePotion.active(restored))


func test_player_can_preserve_potion_without_action_cost() -> void:
	var a:=fig("thug",0,Vector2(4,4))
	var b:=fig("thug",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([]))
	c.state.active_id=a.id
	c.state.reaction_side=0
	a.actions_left=2
	_equip(a)
	check_eq(PersistencePotion.choice(c),"pd_persistence_save")
	check(BattleScenarioAction.execute(c,"pd_persistence_save"))
	check_eq(a.actions_left,2)
	check_eq(PersistencePotion.choice(c),"pd_persistence_arm")
	check(BattleScenarioAction.execute(c,"pd_persistence_arm"))
	check(BattleScenarioAction.execute(c,"pd_persistence_save"))
	c._hurt(a,a.health,b,false)
	check(a.out_of_action)
	check(not PersistencePotion.active(a))
	check(ActiveGear.has(a,PersistencePotion.ITEM))
