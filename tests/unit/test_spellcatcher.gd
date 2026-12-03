extends TestCase


func _equip(f: Figure) -> void:
	f.items.append({"gear":Spellcatcher.ITEM,"gear_info":PerilousRewards.catalog()[Spellcatcher.ITEM]})


func test_failed_catch_does_not_exhaust_glove() -> void:
	var a:=fig("wizard",0,Vector2(4,4))
	var b:=fig("thug",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([1,20,15]))
	_equip(a)
	check(not Spellcatcher.intercept(c,a,"elemental_bolt"))
	check(ActiveGear.ready(a,Spellcatcher.ITEM))
	check(Spellcatcher.intercept(c,a,"elemental_bolt"))
	check(not ActiveGear.ready(a,Spellcatcher.ITEM))
	check(not Spellcatcher.intercept(c,a,"elemental_bolt"))
	check_eq((c.dice as LoadedDice).queue,[15])


func test_nearby_allies_can_protect_target_not_distant_figures() -> void:
	var a:=fig("wizard",0,Vector2(4,4))
	var b:=fig("thug",0,Vector2(5.5,4))
	var d:=fig("wizard",0,Vector2(9,4))
	var e:=fig("wizard",1,Vector2(4,5.5))
	var c:=make_game(make_board(),[a,b,d,e],LoadedDice.new([20,11]))
	_equip(b)
	_equip(d)
	_equip(e)
	check(Spellcatcher.intercept(c,a,"bone_dart"))
	check(not ActiveGear.ready(b,Spellcatcher.ITEM))
	check(ActiveGear.ready(d,Spellcatcher.ITEM))
	check(ActiveGear.ready(e,Spellcatcher.ITEM))
	check(not Spellcatcher.intercept(c,a,"elemental_ball"))
	check_eq((c.dice as LoadedDice).queue,[11])


func test_intercept_precedes_spell_attack_rolls() -> void:
	var a:=fig("wizard",0,Vector2(4,4))
	var b:=fig("wizard",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([20,15,12]))
	_equip(b)
	var old:=b.health
	c._magic._shot(a,b,8,null,true,true,"elemental_bolt")
	check_eq(b.health,old)
	check_eq((c.dice as LoadedDice).queue,[15,12])
	check(not ActiveGear.ready(b,Spellcatcher.ITEM))


func test_decline_resumes_original_attack_without_catch_roll() -> void:
	var a:=fig("wizard",0,Vector2(4,4))
	var b:=fig("wizard",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([20,1,14]))
	c.state.reaction_side=1
	_equip(b)
	var old:=b.health
	c._magic._shot(a,b,8,null,true,true,"elemental_bolt")
	check(not Spellcatcher.pending(c).is_empty())
	check_eq((c.dice as LoadedDice).queue,[20,1,14])
	check(BattleScenarioAction.execute(c,"pd_catch_no"))
	check(b.health<old)
	check_eq((c.dice as LoadedDice).queue,[14])
	check(ActiveGear.ready(b,Spellcatcher.ITEM))
	check(Spellcatcher.pending(c).is_empty())


func test_empowered_interception_cancels_attack() -> void:
	var a:=fig("wizard",0,Vector2(4,4))
	var b:=fig("wizard",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([15,20,1]))
	c.state.reaction_side=1
	_equip(b)
	var old:=b.health
	c._magic._shot(a,b,8,null,true,true,"elemental_bolt")
	check(BattleScenarioAction.execute(c,"pd_catch_yes"))
	var p:=c.state.pending_resistance
	check(not p.is_empty())
	if p.is_empty():
		return
	var needed:=int(p["tn"])-int(p["raw"])-int(p["mod"])
	check(needed>0)
	check(c._magic.resistance.answer(needed))
	check_eq(b.health,old-needed)
	check(not ActiveGear.ready(b,Spellcatcher.ITEM))
	check_eq((c.dice as LoadedDice).queue,[20,1])
	check(not c.awaiting_reaction())
