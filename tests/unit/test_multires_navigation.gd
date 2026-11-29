extends TestCase
## Legal movement always uses the fine lattice. Intermediate routing can
## change AI choices but never invent a move or consume random rolls.


func test_three_resolutions_and_exact_local_movement() -> void:
	check_eq(MoveGrid.STEP,0.25)
	check_eq(LayeredPlanningEdges.STRIDE*MoveGrid.STEP,0.75)
	check_eq(FloorLayout.COARSE_STRIDE*MoveGrid.STEP,2.0)
	var b:=make_board([],Vector2(12,12))
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,12,12],"level":0}]}
	var f:=fig("knight",0,Vector2(5,5))
	f.surface_id="street"
	var c:=make_game(b,[f],Dice.new(2))
	var l:=b.floor_geometry()
	var grid:=LayeredGrid.new(l,f,c.state.figures)
	grid.memoize_edges=true
	var start:=l.node("street",f.pos)
	var q:=l.node("street",Vector2(5.25,5))
	var end:=l.node("street",Vector2(5.75,5))
	var exact:=LayeredReach.search(grid,start,0.25)
	check_eq(exact.cost.get(q),0.25)
	check(not exact.can_reach(end))
	var ignore:=func(_n: Vector3i) -> float:return INF
	var found:=false
	for edge in LayeredPlanningEdges.neighbors(grid,start,ignore):
		if edge["to"]==end:
			found=true
			check_eq(edge["cost"],0.75)
			check_eq(edge["steps"].size(),3)
			check_eq(edge["steps"][0],q)
	check(found)
	check_eq(f.pos,Vector2(5,5))


func test_intermediate_search_expands_to_exact_legal_steps() -> void:
	var b:=make_board([],Vector2(12,12))
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,12,12],"level":0}]}
	var f:=fig("knight",0,Vector2(2,5))
	f.surface_id="street"
	var c:=make_game(b,[f],Dice.new(2))
	var l:=b.floor_geometry()
	var grid:=LayeredGrid.new(l,f,c.state.figures)
	grid.memoize_edges=true
	var start:=l.node("street",f.pos)
	var goal:=l.node("street",Vector2(6.5,5))
	var estimate:=func(n: Vector3i) -> float:return l.point(n).distance_to(l.point(goal))
	var evaluate:=func(n: Vector3i) -> float:return 0.0 if n==goal else INF
	var fine:=LayeredCombatRoute.search_goal(grid,start,estimate,evaluate,false,100.0,100)
	var middle:=LayeredCombatRoute.search_goal(grid,start,estimate,evaluate,false,100.0,100,true)
	check_eq(middle.get("goal"),goal)
	check_eq(middle.get("cost"),fine.get("cost"))
	if middle.is_empty() or fine.is_empty():
		return
	check(int(middle["expanded"])<int(fine["expanded"]))
	var path: Array[Vector3i]=middle["path"]
	check_eq(path.size(),19)
	for i in range(1,path.size()):
		var target:=path[i]
		check(grid.neighbors(path[i-1]).any(func(edge: Dictionary) -> bool:return edge["to"]==target))
	check_eq(f.pos,Vector2(2,5))


func test_macro_edges_stop_on_contact_and_floor_links() -> void:
	var b:=make_board([],Vector2(12,12))
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,12,12],"level":0}]}
	var f:=fig("knight",0,Vector2(5,5))
	var foe:=fig("thug",1,Vector2(6.5,5))
	f.surface_id="street"
	foe.surface_id="street"
	var c:=make_game(b,[f,foe],Dice.new(2))
	var l:=b.floor_geometry()
	var grid:=LayeredGrid.new(l,f,c.state.figures)
	var start:=l.node("street",f.pos)
	var ignore:=func(_n: Vector3i) -> float:return INF
	for edge in LayeredPlanningEdges.neighbors(grid,start,ignore):
		var steps: Array[Vector3i]=edge["steps"]
		var previous:=start
		for i in steps.size():
			var target:=steps[i]
			check(not grid.stops(previous))
			check(grid.neighbors(previous).any(func(e: Dictionary) -> bool:return e["to"]==target))
			previous=target
		check(steps.size()<=LayeredPlanningEdges.STRIDE)
