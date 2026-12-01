extends TestCase


func _game(id: String,rolls: Array=[]) -> GameController:
	var packs:=ContentProfile.registered().duplicate(true)
	packs["perilous_dark"]["status"]="playtest"
	var profile:=ContentProfile.new(["perilous_dark"],packs)
	var figures:=FigureDb.load_files(FigureDb.FIGURES,FigureDb.WEAPONS,profile)
	return GameController.new(ScenarioLoader.load_id(id,figures,terrain()),LoadedDice.new(rolls))


func test_crypt_rat_objective_and_reward() -> void:
	var c:=_game(ReaversCrypt.ID)
	var s:=c.state
	check_eq(ExpeditionHazards.count(s,ReaversCrypt.RAT),6)
	check_eq(ExpeditionHazards.count(s,ReaversCrypt.WIGHT),4)
	var standing: Array[int]=[0]
	check_eq(ReaversCrypt.victory(c,standing),{})
	for f in s.figures:
		if f.def.id==ReaversCrypt.RAT:
			f.out_of_action=true
	check_eq(ReaversCrypt.victory(c,standing),{"winner":0})
	check_eq(ExpeditionHazards.count(s,ReaversCrypt.WIGHT),0)
	check_eq(s.secured_count(0),2)
	for roll in range(1,21):
		check_eq(ReaversCrypt.trap_id(roll),ReaversCrypt.TRAPS[(roll-1)/2])


func test_warrens_quarters_and_spell_counter() -> void:
	var c:=_game(TheWarrens.ID)
	var s:=c.state
	check_eq(ExpeditionHazards.count(s,TheWarrens.WORM),8)
	check_eq(ExpeditionHazards.count(s,"white_gorilla"),3)
	var f:=s.figure(1)
	f.pos=Vector2(15,15)
	for q in 4:
		check(TheWarrens.in_quarter(s,f,q))
	TheWarrens.cast(c,true)
	TheWarrens.cast(c,false)
	check_eq(s.scenario_data["pd_casts_this_turn"],1)
	check(TheWarrens.exit_allowed(s,Vector2(15,0.5)))
	check(not TheWarrens.exit_allowed(s,Vector2(0.5,15)))
