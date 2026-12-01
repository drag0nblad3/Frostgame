extends TestCase


func _game(rolls: Array=[]) -> GameController:
	var packs:=ContentProfile.registered().duplicate(true)
	packs["perilous_dark"]["status"]="playtest"
	var profile:=ContentProfile.new(["perilous_dark"],packs)
	var figures:=FigureDb.load_files(FigureDb.FIGURES,FigureDb.WEAPONS,profile)
	return GameController.new(ScenarioLoader.load_id(DogDays.ID,figures,terrain()),LoadedDice.new(rolls))


func test_crystals_not_loot_and_can_be_attacked() -> void:
	var c:=_game([20,1])
	var s:=c.state
	check_eq(DogDays.remaining(s),4)
	check_eq(DogDays.hounds(s),5)
	check_eq(s.secured_count(0),0)
	var f:=s.figure(1)
	var token:=s.treasures[0]
	f.pos=token.pos+Vector2(0,0.75)
	f.elevation=TreasureRules.token_height(s,token)
	s.active_id=f.id
	f.actions_left=2
	check(not c._loot.can_pick_up(token.id))
	check(not c._loot.can_claim_free(f,token))
	check(DogDays.reachable(c).has(token.id))
	check(BattleScenarioAction.execute(c,"pd_smash_crystal_0"))
	check_eq(DogDays.remaining(s),3)
	check_eq(s.scenario_data["pd_crystals_destroyed"],1)
	check(not ScenarioObjectives.exit_allowed(s,Vector2(0.5,1),0))


func test_respawn_then_final_rewards_only_once() -> void:
	var c:=_game([1])
	var s:=c.state
	for f in s.figures:
		if f.def.id==DogDays.HOUND:
			f.out_of_action=true
			break
	DogDays.end_turn(c)
	check_eq(DogDays.hounds(s),5)
	for token in s.treasures:
		if DogDays.crystal(s,token):
			token.lost=true
	for f in s.figures:
		if f.def.id==DogDays.HOUND:
			f.out_of_action=true
	DogDays.end_turn(c)
	check_eq(DogDays.hounds(s),0)
	var standing: Array[int]=[0]
	check_eq(DogDays.victory(c,standing),{"winner":0})
	check_eq(s.secured_count(0),2)
	var count:=c.history.size()
	DogDays.victory(c,standing)
	check_eq(c.history.size(),count)


func test_hound_senses_and_wounding() -> void:
	var c:=_game()
	var hound:=c.state.side_figures(-1)[0]
	var wizard:=c.state.figure(1)
	wizard.spell_effects["invisibility"]=true
	check(CreatureSenses.detects(hound,wizard))
	check(CreatureSenses.may_contact(hound,wizard))
	hound.health=1
	c.state.wounded_rules=true
	check(not hound.wounded())
	check(hound.immune_to_poison())
