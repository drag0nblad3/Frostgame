extends TestCase


func _game(rolls: Array=[]) -> GameController:
	var packs:=ContentProfile.registered().duplicate(true)
	packs["perilous_dark"]["status"]="playtest"
	var profile:=ContentProfile.new(["perilous_dark"],packs)
	var figures:=FigureDb.load_files(FigureDb.FIGURES,FigureDb.WEAPONS,profile)
	return GameController.new(ScenarioLoader.load_id(HuntingGround.ID,figures,terrain()),LoadedDice.new(rolls))


func test_isolated_room_uses_shared_support_and_reward() -> void:
	var c:=_game([20])
	var s:=c.state
	var f:=s.figure(1)
	var before:=f.pos
	check_eq(ExpeditionHazards.count(s,HuntingGround.MATRIARCH),2)
	check(ExpeditionRooms.create(c,f))
	check(ExpeditionRooms.in_room(f))
	check_eq(f.ring_side,1)
	check_eq(s.treasures.size(),3)
	check_eq(s.treasures.back().ring_side,1)
	var room:=ExpeditionRooms.find(s,f.surface_id)
	check_eq(room["origin"],before)
	check(ExpeditionRooms.spider_alive(s,room))
	check(not LineOfSight.check_figures(s.board,f,s.figure(2)).clear)
	s.figure(room["spider"]).out_of_action=true
	check(not ExpeditionRooms.spider_alive(s,room))
	check(ExpeditionRooms.return_node(s,f,room)!=null)


func test_snow_and_movement_scope() -> void:
	var c:=_game()
	var f:=c.state.figure(1)
	check_eq(HuntingGround.shoot_modifier(f),-2)
	check(HuntingGround.no_slowdown(f))
	check(ScenarioObjectives.exit_allowed(c.state,Vector2(15,0.5),0))
	check(not ScenarioObjectives.exit_allowed(c.state,Vector2(0.5,15),0))
