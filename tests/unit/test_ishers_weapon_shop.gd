extends TestCase


func _game(rolls: Array=[]) -> GameController:
	var packs:=ContentProfile.registered().duplicate(true)
	packs["perilous_dark"]["status"]="playtest"
	var profile:=ContentProfile.new(["perilous_dark"],packs)
	var figures:=FigureDb.load_files(FigureDb.FIGURES,FigureDb.WEAPONS,profile)
	return GameController.new(ScenarioLoader.load_id(IshersWeaponShop.ID,figures,terrain()),LoadedDice.new(rolls))


func test_two_locks_and_hidden_treasure() -> void:
	var c:=_game()
	var s:=c.state
	check_eq(s.side_figures(-1).size(),10)
	check(not s.treasures[0].on_ground())
	var markers:=IshersWeaponShop.locks(s)
	s.figure(1).pos=markers[0]
	IshersWeaponShop.start_turn(c)
	check(not s.scenario_data["pd_cabinet_open"])
	s.figure(2).pos=markers[1]
	IshersWeaponShop.start_turn(c)
	check(s.scenario_data["pd_cabinet_open"])
	check(s.treasures[0].on_ground() and s.treasures[1].on_ground())
	var count:=c.history.size()
	IshersWeaponShop.start_turn(c)
	check_eq(c.history.size(),count)
	check(ScenarioObjectives.exit_allowed(s,Vector2(15,0.5),0))
	check(not ScenarioObjectives.exit_allowed(s,Vector2(15,29.5),0))


func test_guaranteed_borock_and_no_duplicate() -> void:
	var c:=_game([1])
	c.state.turn=5
	IshersWeaponShop.end_turn(c)
	check(c.state.scenario_data["pd_borock_arrived"])
	check_eq(IshersWeaponShop.encounter(17,true)["types"],[IshersWeaponShop.KNIGHT,IshersWeaponShop.ARCHER])
	check_eq(IshersWeaponShop.encounter(17,false)["types"],[IshersWeaponShop.BOROCK])
	var found:=0
	for f in c.state.figures:
		if f.def.id==IshersWeaponShop.BOROCK:
			found+=1
	check_eq(found,1)
