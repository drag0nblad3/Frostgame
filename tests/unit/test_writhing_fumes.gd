extends TestCase


func _scenario(rolls: Array) -> GameController:
	var packs:=ContentProfile.registered().duplicate(true)
	packs["perilous_dark"]["status"]="playtest"
	var profile:=ContentProfile.new(["perilous_dark"],packs)
	var figures:=FigureDb.load_files(FigureDb.FIGURES,FigureDb.WEAPONS,profile)
	var s:=ScenarioLoader.load_id(WrithingFumes.ID,figures,terrain())
	return GameController.new(s,LoadedDice.new(rolls))


func test_authored_encounter_and_locked_door() -> void:
	var c:=_scenario([20])
	var s:=c.state
	check_eq(s.side_count(),1)
	check_eq(s.board.size,Vector2(30,30))
	check_eq(s.side_figures(-1).size(),7)
	check_eq(s.treasures.size(),2)
	check(WrithingFumes.active(s))
	check(not ScenarioObjectives.exit_allowed(s,Vector2(29.5,29.5),0))
	check(s.board.can_stand(Vector2(29.5,29.5),Figure.BASE_RADIUS),"exit must not be filled by gate terrain")
	var f:=s.figure(1)
	f.pos=Vector2(28.5,28.5)
	f.elevation=s.board.height_at(f.pos)
	s.active_id=f.id
	f.actions_left=2
	check(ExpeditionGate.can_open(c))
	check(BattleScenarioAction.execute(c,"expedition_open_gate"))
	check(ScenarioObjectives.exit_allowed(s,Vector2(29.5,29.5),0))
	check(not ScenarioObjectives.exit_allowed(s,Vector2(0.5,15),0))
	check(not ExpeditionGate.can_open(c))


func test_spawn_table_boundaries() -> void:
	for i in range(1,26):
		var e:=WrithingFumes.encounter(i)
		check_eq(e["point"],(i-1)%5)
		check_eq(e["types"].size(),1 if i<=5 or (i>=11 and i<=15) else 2)
	check_eq(WrithingFumes.encounter(16)["types"],[WrithingFumes.LARGE,WrithingFumes.SMALL])


func test_spawn_respects_occupied_marker_and_save_scope() -> void:
	var c:=_scenario([6])
	var s:=c.state
	var before:=s.figures.size()
	WrithingFumes.end_turn(c)
	check_eq(s.figures.size(),before+2)
	for f in s.figures.slice(before):
		check_eq(f.def.id,WrithingFumes.SMALL)
		check(f.pos.distance_to(Vector2(15,15))<=3.001)
		for other in s.figures:
			if other!=f and other.in_play():
				check(f.pos.distance_to(other.pos)>=2.0*Figure.BASE_RADIUS-0.001)
	var carrier:=s.figure(1)
	carrier.treasure_id=0
	check_eq(MoveRules.allowance(carrier),float(carrier.effective_move()))
	s.scenario_data.erase("pd_solo")
	check_eq(MoveRules.allowance(carrier),float(carrier.effective_move())*0.5)


func test_creature_traits_and_rewards() -> void:
	var c:=_scenario([])
	var s:=c.state
	var snake:=s.side_figures(-1)[0]
	var ballista:=s.side_figures(-1)[5]
	check_eq(PerilousCreatureTraits.missile_damage(snake,"bow",8),1)
	check_eq(PerilousCreatureTraits.missile_damage(snake,"bone_dart",8),1)
	check_eq(PerilousCreatureTraits.missile_damage(snake,"elemental_bolt",8),8)
	check_eq(PerilousCreatureTraits.shot_bonus(ballista),2)
	PerilousCreatureTraits.after_shot(c,ballista,snake,1,snake.health)
	check(ballista.used_gear.get("pd_empty_quiver",false))
	check(snake.def.traits.has("immune_mind_control"))
	var prior:=snake.health
	snake.health-=1
	PerilousCreatureTraits.after_spell_shot(c,snake,"elemental_bolt",prior)
	check(snake.spell_effects.has("pd_flaming"))
	var wizard:=s.figure(1)
	wizard.campaign_id=0
	wizard.exited=true
	c._loot.secure(s.treasures[0],0)
	c.emit("expedition_gate_test",{"id":wizard.id,"side":0,"success":true})
	c.emit("out_of_action",{"id":ballista.id,"by":wizard.id})
	check_eq(WrithingFumes.xp(c,0),65)
