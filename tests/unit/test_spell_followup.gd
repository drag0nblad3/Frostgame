extends TestCase


func _game(layered: bool=false) -> GameController:
	var b:=make_board([],Vector2(24,24))
	if layered:
		b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,24,24],"level":0},{"id":"roof","rect":[0,0,24,24],"level":3}],"solids":[[0,2.8,0,24,0.2,24]]}
	var c:=make_game(b,[fig("wizard",0,Vector2(5,5)),fig("thug",0,Vector2(12,5)),fig("thug",1,Vector2(16,5))],Dice.new(91))
	c.state.spell_catalog=JsonFile.read("res://data/spells.json")
	c.state.spellbooks[0]={"heal":10,"elemental_bolt":12,"teleport":10}
	c.state.active_id=1
	c.state.active().actions_left=2
	c.state.figure(2).health-=3
	if layered:
		for f in c.state.figures:
			f.surface_id="street"
	return c


func test_projected_heal_and_bolt_do_not_move_or_roll() -> void:
	var c:=_game()
	var f:=c.state.active()
	var rng:=c.dice._rng.state
	check(not SpellFollowup.candidate(c,f,c.state.figure(2),"heal",BattleSpace.center(f),""))
	var entries:=SpellFollowup.options(c,Vector3(8,0,5),"")
	var ids: Array[String]=[]
	for p in entries:
		ids.append(p["spell"])
	check(ids.has("heal"))
	check(ids.has("elemental_bolt"))
	check(not ids.has("teleport"))
	check_eq(f.pos,Vector2(5,5))
	check_eq(f.actions_left,2)
	check_eq(c.dice._rng.state,rng)


func test_spell_roll_waits_for_exact_arrival_and_manual_empowerment() -> void:
	var c:=_game()
	var f:=c.state.active()
	var p: Dictionary={"actor":1,"at":Vector3(8,0,5),"surface":"","turn":c.state.turn,"phase":c.state.phase,"actions":2,"moves":0,"rng":c.dice._rng.state,"history":c.history.size(),"key":"cast","spell":"heal","target":2}
	check(c.commit_movement("move",MovePlanner.node_at(Vector2(8,5))))
	check(BattleFollowup.ready(c,p))
	f.next_cast_gear="gear_gloves_casting"
	check(not BattleFollowup.ready(c,p))
	f.next_cast_gear=""
	check(BattleFollowup.ready(c,p))
	var health:=f.health
	check(BattleAction.execute(c,"cast",2,"heal"))
	check(not c.state.pending_cast.is_empty())
	check_eq(f.health,health)
	check_eq(c.state.figure(2).health,c.state.figure(2).def.health-3)
	check_eq(f.actions_left,0)


func test_floor_blocks_projected_cast_and_scroll_only_is_excluded() -> void:
	var c:=_game(true)
	var f:=c.state.active()
	var ally:=c.state.figure(2)
	ally.pos=Vector2(8,5)
	ally.surface_id="roof"
	ally.elevation=3.0
	check(not SpellFollowup.candidate(c,f,ally,"heal",Vector3(8,0,5),"street"))
	ally.surface_id="street"
	ally.elevation=0.0
	check(SpellFollowup.candidate(c,f,ally,"heal",Vector3(7,0,5),"street"))
	c.state.spellbooks[0].erase("heal")
	f.items.append({"scroll":"heal"})
	check(not SpellFollowup.candidate(c,f,ally,"heal",Vector3(7,0,5),"street"))


func test_invalidated_target_and_extra_events_cancel_followup() -> void:
	var c:=_game()
	var p: Dictionary={"actor":1,"at":Vector3(8,0,5),"surface":"","turn":c.state.turn,"phase":c.state.phase,"actions":2,"moves":0,"rng":c.dice._rng.state,"history":c.history.size(),"key":"cast","spell":"heal","target":2}
	check(c.commit_movement("move",MovePlanner.node_at(Vector2(8,5))))
	check(BattleFollowup.ready(c,p))
	var ally:=c.state.figure(2)
	ally.health=ally.def.health
	check(not BattleFollowup.ready(c,p))
	ally.health-=3
	c.emit("discovery")
	check(not BattleFollowup.ready(c,p))
