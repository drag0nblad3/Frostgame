extends TestCase


func _equip(f: Figure) -> void:
	f.items.append({"gear":Spellcatcher.ITEM,"gear_info":PerilousRewards.catalog()[Spellcatcher.ITEM]})


func test_failed_catch_does_not_exhaust_glove() -> void:
	var a:=fig("wizard",0,Vector2(4,4))
	var b:=fig("thug",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([1,20,15]))
	_equip(a)
	check(not RuleHooks.any("spell_intercept",[c,a,"elemental_bolt"]))
	check(ActiveGear.ready(a,Spellcatcher.ITEM))
	check(RuleHooks.any("spell_intercept",[c,a,"elemental_bolt"]))
	check(not ActiveGear.ready(a,Spellcatcher.ITEM))
	check(not RuleHooks.any("spell_intercept",[c,a,"elemental_bolt"]))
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
	check(RuleHooks.any("spell_intercept",[c,a,"bone_dart"]))
	check(not ActiveGear.ready(b,Spellcatcher.ITEM))
	check(ActiveGear.ready(d,Spellcatcher.ITEM))
	check(ActiveGear.ready(e,Spellcatcher.ITEM))
	check(not RuleHooks.any("spell_intercept",[c,a,"elemental_ball"]))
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
