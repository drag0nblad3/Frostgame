extends TestCase


func test_sight_from_draft_does_not_reposition_actor() -> void:
	var units: Array[Figure]=[fig("archer",0,Vector2(10,10)),fig("thug",1,Vector2(20,10)),fig("thug",0,Vector2(11,10))]
	var c:=make_game(make_board([["ruin",14,8,2,4]]),units,LoadedDice.new([10,11]))
	check(MovementSight.visible_enemies(c.state,units[0],Vector3(10,0,10)).is_empty())
	check_eq(MovementSight.visible_enemies(c.state,units[0],Vector3(17,0,10)),[units[1]])
	units[1].spell_effects["invisibility"]=true
	check(MovementSight.visible_enemies(c.state,units[0],Vector3(17,0,10)).is_empty())
	check_eq(units[0].pos,Vector2(10,10))
	check_eq((c.dice as LoadedDice).queue,[10,11])


func test_sight_uses_layered_geometry() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0}]}
	var units: Array[Figure]=[fig("archer",0,Vector2(10,10)),fig("thug",1,Vector2(20,10))]
	var c:=make_game(b,units,Dice.new(1))
	for f in units:
		f.surface_id="street"
	var at:=Vector3(12,0,10)
	check_eq(MovementSight.visible_enemies(c.state,units[0],at),[units[1]])
	units[1].ring_side=1
	check(MovementSight.visible_enemies(c.state,units[0],at).is_empty())
