extends TestCase


func _equip(f: Figure) -> void:
	f.items.append({"gear":Spellcatcher.ITEM,"gear_info":PerilousRewards.catalog()[Spellcatcher.ITEM]})


func test_failed_catch_does_not_exhaust_glove() -> void:
	var a:=fig("wizard",0,Vector2(4,4))
	var b:=fig("thug",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([1,20,15]))
	_equip(a)
	check(not Spellcatcher.offer(c,a,"elemental_bolt",{}))
	check(ActiveGear.ready(a,Spellcatcher.ITEM))
	check(Spellcatcher.offer(c,a,"elemental_bolt",{}))
	check(not ActiveGear.ready(a,Spellcatcher.ITEM))
	check(not Spellcatcher.offer(c,a,"elemental_bolt",{}))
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
	check(Spellcatcher.offer(c,a,"bone_dart",{}))
	check(not ActiveGear.ready(b,Spellcatcher.ITEM))
	check(ActiveGear.ready(d,Spellcatcher.ITEM))
	check(ActiveGear.ready(e,Spellcatcher.ITEM))
	check(not Spellcatcher.offer(c,a,"elemental_ball",{}))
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


func test_offer_checkpoint_and_hotseat_handoff() -> void:
	var a:=fig("wizard",0,Vector2(4,4))
	var b:=fig("wizard",1,Vector2(8,4))
	var c:=make_game(make_board(),[a,b],Dice.new(13))
	c.state.side_names.assign(["One","Two"])
	c.state.local_hotseat=true
	c.state.reaction_side=0
	c.state.active_id=a.id
	_equip(b)
	c._magic._shot(a,b,8,null,true,true,"elemental_bolt")
	check_eq(HotseatOwnership.owner(c),1)
	check(c.awaiting_reaction())
	var saved:=BattleSnapshot.capture(c)
	check(not saved.is_empty())
	var restored:=BattleSnapshot.rebuild(saved,db())
	check(restored!=null)
	if restored==null:
		return
	check_eq(HotseatOwnership.owner(restored),1)
	check(BattleScenarioAction.execute(c,"pd_catch_no"))
	check(BattleScenarioAction.execute(restored,"pd_catch_no"))
	check_eq(restored.state.figure(b.id).health,b.health)
	check_eq(restored.dice._rng.state,c.dice._rng.state)
	check_eq(HotseatOwnership.owner(restored),0)
	check_eq(BattleRecord.pack(restored.history),BattleRecord.pack(c.history))


func test_scatter_resumes_remaining_targets_after_catch() -> void:
	var a:=fig("wizard",0,Vector2(4,4))
	var b:=fig("thug",1,Vector2(8,4))
	var d:=fig("thug",1,Vector2(8,8))
	var c:=make_game(make_board(),[a,b,d],LoadedDice.new([20,20,1,14]))
	c.state.reaction_side=1
	_equip(b)
	c.state.scenario_data["pd_scatter_queue"]={"caster":a.id,"targets":[b.id,d.id]}
	SpellResolution.continue_scatter(c._magic)
	check_eq(Spellcatcher.pending(c).get("owner",-1),b.id)
	check(BattleScenarioAction.execute(c,"pd_catch_yes"))
	check(not ActiveGear.ready(b,Spellcatcher.ITEM))
	check_eq(b.health,b.def.health)
	check(d.health<d.def.health)
	check(not c.state.scenario_data.has("pd_scatter_queue"))
	check_eq((c.dice as LoadedDice).queue,[14])
