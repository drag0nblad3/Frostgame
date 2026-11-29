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



func test_macro_route_keeps_wrapped_transfer_and_fine_path() -> void:
	var b:=make_board([],Vector2(12,12))
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,12,12],"level":0}]}
	b.wrap_short_edges=true
	var f:=fig("knight",0,Vector2(5,1))
	f.surface_id="street"
	var c:=make_game(b,[f],Dice.new(2))
	var l:=b.floor_geometry()
	var grid:=LayeredGrid.new(l,f,c.state.figures)
	var start:=l.node("street",f.pos)
	var target:=l.node("street",Vector2(5,11))
	var evaluate:=func(n: Vector3i) -> float:return 0.0 if n==target else INF
	var estimate:=func(n: Vector3i) -> float:return LayeredPlanningEdges.distance(b,l.point(n),l.point(target))
	var route:=LayeredCombatRoute.search_goal(grid,start,estimate,evaluate,false,10.0,100,true)
	check_eq(route.get("goal"),target)
	if route.is_empty():
		return
	check(float(route["cost"])<3.0)
	var path: Array[Vector3i]=route["path"]
	var transfers:=0
	for i in range(1,path.size()):
		var next:=path[i]
		check(grid.neighbors(path[i-1]).any(func(e: Dictionary) -> bool:return e["to"]==next))
		if BoardTopology.is_transfer(b,l.point(path[i-1]),l.point(next)):
			transfers+=1
	check_eq(transfers,1)
	var field:=LayeredPlanningEdges.field(grid,start,10.0,false,100,evaluate)
	check(field.truncated)
	check(field.can_reach(target))
	if field.can_reach(target):
		check_eq(field.path_to(target),path)



func test_tactical_prefix_preserves_fine_cost_and_contact() -> void:
	var b:=make_board([],Vector2(12,12))
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,12,12],"level":0}]}
	var f:=fig("knight",0,Vector2(2,5))
	var foe:=fig("thug",1,Vector2(5,5))
	f.surface_id="street"
	foe.surface_id="street"
	var c:=make_game(b,[f,foe],Dice.new(2))
	var l:=b.floor_geometry()
	var grid:=LayeredGrid.new(l,f,c.state.figures)
	grid.memoize_edges=true
	var start:=l.node("street",f.pos)
	var goal:=l.node("street",foe.pos)
	var rank:=func(n: Vector3i) -> float:return l.point(n).distance_to(foe.pos)
	var evaluate:=func(n: Vector3i) -> float:return 0.0 if Contact.touches_position(foe,l.point(n),l.height(n),l.surface_id(n)) else INF
	var route:=LayeredCombatRoute.search_goal(grid,start,rank,evaluate,false,10.0,60,true)
	var r:=BotTacticalRoute.prefix(grid,start,route.get("path",[]),2.0,rank,evaluate)
	var exact:=LayeredReach.search(grid,start,2.0)
	check(r.cost.size()<exact.cost.size())
	for n: Vector3i in r.cost:
		check(exact.can_reach(n))
		check(float(r.cost[n])<=2.001)
		var path:=r.path_to(n)
		var paid:=0.0
		for i in range(1,path.size()):
			check(not grid.stops(path[i-1]))
			var step:=grid.walk_edge_cost(path[i-1],path[i])
			check(is_finite(step))
			paid+=step
		check(is_equal_approx(paid,float(r.cost[n])))
	check_eq(f.pos,Vector2(2,5))


func test_directed_portal_guide_preserves_progress_to_transfer() -> void:
	var b:=make_board([],Vector2(36,36))
	b.edge_links=BoardTopology.mobius(b.size,0)
	var target:=Vector2(18,4)
	var guide:=LayeredPlanningEdges.portal_guide(b,target)
	check(float(guide.call(Vector2(6,35)))<float(guide.call(Vector2(6,32))))
	check(float(guide.call(Vector2(6,35)))<Vector2(6,35).distance_to(target))
	check_eq(float(guide.call(target)),0.0)
	check_eq(LayeredPlanningEdges.distance(b,Vector2(6,35),target),0.0)
