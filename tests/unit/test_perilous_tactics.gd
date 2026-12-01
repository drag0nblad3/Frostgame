extends TestCase


func _game() -> GameController:
	var figs: Array[Figure]=[fig("wizard",0,Vector2(8,4)),fig("thug",0,Vector2(5,4)),fig("snow_troll",-1,Vector2(4,4))]
	var c:=make_game(make_board(),figs,LoadedDice.new([]))
	c.state.side_names.assign(["Expedition"])
	var packs:=ContentProfile.registered().duplicate(true)
	packs["perilous_dark"]["status"]="playtest"
	c.state.content_profile=ContentProfile.new(["perilous_dark"],packs)
	c.state.scenario_data["pd_solo"]=true
	return c


func test_contact_priority_and_single_opponent_grid() -> void:
	var c:=_game()
	var s:=c.state
	var f:=s.figure(3)
	s.figure(2).pos=Vector2(6,4)
	s.figure(1).pos=Vector2(8,4)
	var grid:=MoveGrid.new(s.board,f,s.figures)
	var double_contact:=MovePlanner.node_at(Vector2(7,4))
	check(not grid.open(double_contact))
	var targets:=PerilousTactics.opponents(s,f)
	check(not targets.is_empty())
	if not targets.is_empty():
		check_eq(targets[0].id,1)
	s.scenario_data.erase("pd_solo")
	var core:=MoveGrid.new(s.board,f,s.figures)
	check(core.open(double_contact))


func test_flaming_contact_damage_once() -> void:
	var c:=_game()
	var s:=c.state
	var f:=s.figure(3)
	var t:=s.figure(2)
	f.spell_effects["pd_flaming"]=true
	var old:=t.health
	PerilousCreatureTraits.after_move(c,f,false)
	check_eq(t.health,old-2)
	PerilousCreatureTraits.after_move(c,f,true)
	check_eq(t.health,old-2)
