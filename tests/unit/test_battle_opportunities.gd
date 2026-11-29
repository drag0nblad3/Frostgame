extends TestCase


func _game() -> GameController:
	var c:=make_game(make_board(),[fig("wizard",0,Vector2(5,5)),fig("thug",0,Vector2(8,5)),fig("thug",1,Vector2(18,5))],Dice.new(91))
	c.state.active_id=1
	c.state.active().actions_left=2
	c.state.spell_catalog=JsonFile.read("res://data/spells.json")
	c.state.spellbooks[0]={"heal":10}
	return c


func _titles(entries: Array[Dictionary]) -> Array[String]:
	var result: Array[String]=[]
	for p in entries:
		result.append(p["title"])
	return result


func test_contextual_heal_requires_available_spell_and_wounded_ally() -> void:
	var c:=_game()
	var ally:=c.state.figure(2)
	ally.health-=3
	var rng:=c.dice._rng.state
	var available: Array[String]=["move","cast","end"]
	var spells: Array[String]=["heal"]
	var items: Array[String]=[]
	var entries:=BattleOpportunities.inspect(c,available,items,spells)
	check(_titles(entries).has("Heal a wounded ally"))
	check_eq(c.dice._rng.state,rng)
	check_eq(c.state.active().actions_left,2)
	check_eq(c.history.size(),0)
	ally.health=ally.def.health
	check(not _titles(BattleOpportunities.inspect(c,available,items,spells)).has("Heal a wounded ally"))
	ally.health-=3
	available.erase("cast")
	check(not _titles(BattleOpportunities.inspect(c,available,items,spells)).has("Heal a wounded ally"))


func test_extraction_requires_carried_treasure_and_reachable_exit() -> void:
	var c:=_game()
	var available: Array[String]=["move","exit","end"]
	var empty: Array[String]=[]
	check(BattleOpportunities.inspect(c,available,empty,empty).is_empty())
	c.state.active().treasure_id=0
	var entries:=BattleOpportunities.inspect(c,available,empty,empty)
	check_eq(entries.size(),1)
	if not entries.is_empty():
		check_eq(entries[0]["action"],"exit")
	available.erase("exit")
	check(not _titles(BattleOpportunities.inspect(c,available,empty,empty)).has("Secure carried treasure"))


func test_no_advice_during_reaction_and_no_direct_command_shortcuts() -> void:
	var c:=_game()
	var available: Array[String]=["collect","reload","drink_well"]
	var empty: Array[String]=[]
	var entries:=BattleOpportunities.inspect(c,available,empty,empty)
	check_eq(entries.size(),3)
	check(not BattleOpportunities.REVIEWABLE.has("reload"))
	check(not BattleOpportunities.REVIEWABLE.has("drink_well"))
	check(not BattleOpportunities.REVIEWABLE.has("use_stored_action"))
	c.state.pending_intercept={"mover":1}
	check(BattleOpportunities.inspect(c,available,empty,empty).is_empty())


func test_quiet_normal_activation_has_no_generic_prompt() -> void:
	var c:=_game()
	var available: Array[String]=["move","end","ruler_open"]
	var empty: Array[String]=[]
	check(BattleOpportunities.inspect(c,available,empty,empty).is_empty())
