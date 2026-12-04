extends TestCase


func _game(id: String,rolls: Array=[]) -> GameController:
	var packs:=ContentProfile.registered().duplicate(true)
	packs["perilous_dark"]["status"]="playtest"
	var profile:=ContentProfile.new(["perilous_dark"],packs)
	var figures:=FigureDb.load_files(FigureDb.FIGURES,FigureDb.WEAPONS,profile)
	return GameController.new(ScenarioLoader.load_id(id,figures,terrain()),LoadedDice.new(rolls))


func test_clues_without_replacement() -> void:
	var c:=_game(Doorway.ID)
	var seen: Array[int]=[]
	for i in 8:
		var card:=ExpeditionClues.draw(c,"test_cards",Doorway.WEIGHTS)
		check(not seen.has(card))
		seen.append(card)
	check_eq(ExpeditionClues.draw(c,"test_cards",Doorway.WEIGHTS),-1)
	check_eq(seen.size(),8)


func test_doorway_unlock_and_exits() -> void:
	var c:=_game(Doorway.ID)
	var s:=c.state
	check_eq(s.treasures.size(),8)
	check(not Doorway.exit_allowed(s,Vector2(15,0.5)))
	check(Doorway.exit_allowed(s,Vector2(0.5,15)))
	s.scenario_data["pd_portal_open"]=true
	check(Doorway.exit_allowed(s,Vector2(15,0.5)))
	check_eq(Doorway.encounter(17),[["werewolf",0],["werewolf",5]])
	check_eq(Doorway.encounter(20).size(),4)


func test_fire_room_deck_and_sealed_exits() -> void:
	var c:=_game(FireAndAsh.ID)
	check(FireAndAsh.rooms(c.state).is_empty())
	check_eq(c.state.board.boundaries.size(),3)
	check(not ScenarioObjectives.exit_allowed(c.state,Vector2(0.5,7.5),0))
	FireAndAsh.start_turn(c)
	check_eq(FireAndAsh.rooms(c.state).size(),1)
	var count:=c.state.treasures.size()
	FireAndAsh.start_turn(c)
	check_eq(c.state.treasures.size(),count)
	FireAndAsh.reveal(c,1,true)
	check_eq(FireAndAsh.rooms(c.state).size(),2)
	check(FireAndAsh.rooms(c.state)[0]["card"]!=FireAndAsh.rooms(c.state)[1]["card"])
