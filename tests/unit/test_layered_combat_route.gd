extends TestCase

func test_goal_directed_contact_matches_exhaustive_cost() -> void:
	var b:=BoardLoader.from_dict({"shared_climbing":true,"size":[24,24],"pieces":[{"kind":"ruin","rect":[8,7,2,7]}]},terrain())
	var f:=fig("knight",0,Vector2(5,10))
	var enemy:=fig("thug",1,Vector2(14,10))
	f.surface_id="street"
	enemy.surface_id="street"
	var c:=make_game(b,[f,enemy],Dice.new(2))
	var l:=b.floor_geometry()
	var grid:=LayeredGrid.new(l,f,c.state.figures)
	var start:=l.node("street",f.pos)
	var foes: Array[Figure]=[enemy]
	var weights: Array[float]=[2.0]
	var targeted:=LayeredCombatRoute.search(grid,start,foes,weights)
	var all:=LayeredReach.search(grid,start,100.0)
	var best:=INF
	for n: Vector3i in all.cost:
		if Contact.touches_position(enemy,l.point(n),l.height(n),l.surface_id(n)):
			best=minf(best,float(all.cost[n])+2.0)
	check(not targeted.is_empty())
	if not targeted.is_empty():
		check(is_equal_approx(float(targeted["score"]),best))
		check(int(targeted["visited"])<all.cost.size())

func test_floor_cost_cache_respects_levitation_and_invalidation() -> void:
	var b:=BoardLoader.from_dict({"shared_climbing":true,"size":[16,16],"pieces":[{"kind":"rubble","rect":[5,5,4,4]}]},terrain())
	var f:=fig("knight",0,Vector2(6,6))
	f.surface_id="street"
	var c:=make_game(b,[f],Dice.new(2))
	var l:=b.floor_geometry()
	var a:=l.node("street",f.pos)
	var next:=l.node("street",Vector2(6,6)+Vector2.RIGHT*MoveGrid.STEP)
	var g:=LayeredGrid.new(l,f,c.state.figures)
	check_eq(g._terrain_cost(a,next,l.world(a),l.world(next)),2.0*MoveGrid.STEP)
	check(not b.floor_step_costs.is_empty())
	g.running=true
	check_eq(g._terrain_cost(a,next,l.world(a),l.world(next)),MoveGrid.STEP)
	b.pieces.clear()
	b.invalidate_terrain()
	check(b.floor_step_costs.is_empty())
	g.running=false
	check_eq(g._terrain_cost(a,next,l.world(a),l.world(next)),MoveGrid.STEP)


func test_treasure_and_library_exit_search_match_exhaustive() -> void:
	var b:=BoardLoader.load_id("underground_library",terrain())
	var f:=fig("knight",0,Vector2(18,5))
	f.surface_id="street"
	var c:=make_game(b,[f],Dice.new(2))
	c.state.scenario_special="underground_library"
	var t:=TreasureToken.new(0,Vector2(18,18))
	t.surface_id="street"
	c.state.treasures.append(t)
	var l:=b.floor_geometry()
	var grid:=LayeredGrid.new(l,f,c.state.figures)
	var start:=l.node("street",f.pos)
	var all:=LayeredReach.search(grid,start,100.0)
	var treasure:=LayeredObjectiveRoute.treasure_search(c.state,f,grid,start)
	var exit:=LayeredObjectiveRoute.exit_search(c.state,f,grid,start)
	var best_t:=INF
	var best_e:=INF
	for n: Vector3i in all.cost:
		if l.surface_id(n)==t.surface_id and l.point(n).distance_to(t.pos)<=0.8:
			best_t=minf(best_t,float(all.cost[n]))
		if LayeredLoot.is_exit(c.state,l,n,f.side):
			best_e=minf(best_e,float(all.cost[n]))
	check(not treasure.is_empty())
	check(not exit.is_empty())
	if not treasure.is_empty():
		check(is_equal_approx(float(treasure["cost"]),best_t))
		check(int(treasure["visited"])<all.cost.size())
	if not exit.is_empty():
		check(is_equal_approx(float(exit["cost"]),best_e))
		check(int(exit["visited"])<all.cost.size())
		check(LayeredLoot.is_exit(c.state,l,exit["goal"],f.side))


func test_bounded_search_returns_legal_prefix_without_limiting_player_reach() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0}]}
	var f:=fig("knight",0,Vector2(5,5))
	f.surface_id="street"
	var c:=make_game(b,[f],Dice.new(2))
	var l:=b.floor_geometry()
	var start:=l.node("street",f.pos)
	var goal:=l.node("street",Vector2(30,5))
	var grid:=LayeredGrid.new(l,f,c.state.figures)
	var heuristic:=func(n: Vector3i) -> float:return l.point(n).distance_to(l.point(goal))
	var evaluate:=func(n: Vector3i) -> float:return 0.0 if n==goal else INF
	var result:=LayeredCombatRoute.search_goal(grid,start,heuristic,evaluate,false,100.0,12)
	check(not result.is_empty())
	if not result.is_empty():
		check(result["partial"])
		check(int(result["expanded"])<=12)
		var path: Array[Vector3i]=result["path"]
		check_eq(path[0],start)
		for i in range(1,path.size()):
			var next:=path[i]
			check(grid.neighbors(path[i-1]).any(func(edge: Dictionary) -> bool:return edge["to"]==next))
	var limited:=LayeredReach.search(grid,start,100.0,false,12)
	var full:=LayeredReach.search(grid,start,100.0)
	check(limited.truncated)
	check(not full.truncated)
	check(limited.cost.size()<full.cost.size())
	check(full.can_reach(goal))
	check_eq(f.pos,Vector2(5,5))


func test_coarse_floor_navigation_tracks_directed_portals_and_invalidation() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0},{"id":"upper","rect":[8,8,8,8],"level":3}],"links":[{"from":["street",7,10],"to":["upper",9,10],"kind":"stairs","one_way":true}]}
	var l:=b.floor_geometry()
	var a:=l.node("street",Vector2(7,10))
	var goal:=l.node("upper",Vector2(10,10))
	check(l.coarse_hops(goal.z).has(a.z))
	check(not l.coarse_hops(a.z).has(goal.z))
	var distant:=l.node("street",Vector2(3,10))
	check(l.coarse_distance(a,goal)<l.coarse_distance(distant,goal))
	b.floor_layout["links"]=[]
	var revised:=b.floor_geometry()
	check(revised!=l)
	check(not revised.coarse_hops(goal.z).has(a.z))


func test_shared_planning_budget_is_not_player_movement_limit() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0}]}
	var f:=fig("knight",0,Vector2(5,5))
	f.surface_id="street"
	var c:=make_game(b,[f],Dice.new(2))
	var layout:=b.floor_geometry()
	var start:=layout.node("street",f.pos)
	var target:=layout.node("street",Vector2(30,5))
	var budget: Dictionary={"remaining":17}
	var grid:=LayeredGrid.new(layout,f,c.state.figures)
	grid.ai_work=budget
	var heuristic:=func(n: Vector3i) -> float:return layout.point(n).distance_to(layout.point(target))
	var evaluate:=func(n: Vector3i) -> float:return 0.0 if n==target else INF
	var first:=LayeredCombatRoute.search_goal(grid,start,heuristic,evaluate,false,100.0,12)
	check_eq(first.get("expanded"),12)
	check_eq(budget["remaining"],5)
	var next_grid:=LayeredGrid.new(layout,f,c.state.figures)
	next_grid.ai_work=budget
	var partial:=LayeredReach.search(next_grid,start,100.0,false,50)
	check(partial.truncated)
	check_eq(budget["remaining"],0)
	check(LayeredCombatRoute.search_goal(next_grid,start,heuristic,evaluate,false,100.0,12).is_empty())
	var local:=LayeredReach.search(next_grid,start,6.0)
	var independent:=LayeredReach.search(LayeredGrid.new(layout,f,c.state.figures),start,6.0)
	check_eq(local.cost,independent.cost)
	check_eq(local.prev,independent.prev)
	check(not local.truncated)
	check_eq(budget["remaining"],0)
	check_eq(f.pos,Vector2(5,5))


func test_coarse_same_floor_distance_guides_around_solid_wall() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0}],"solids":[[9,0,4,2,4,14]]}
	var l:=b.floor_geometry()
	var a:=l.node("street",Vector2(6,10))
	var target:=l.node("street",Vector2(14,10))
	var direct:=l.point(a).distance_to(l.point(target))
	var detour:=l.coarse_distance(a,target)
	check(detour>direct+4.0)
	var count:=l._horizontal_fields.size()
	check_eq(l.coarse_distance(a,target),detour)
	check_eq(l._horizontal_fields.size(),count)
	b.floor_layout["solids"]=[]
	var revised:=b.floor_geometry()
	check(revised!=l)
	check_eq(revised.coarse_distance(a,target),direct)


func test_fresh_reach_declaration_matches_regular_movement() -> void:
	for reuse in [false,true]:
		var b:=make_board()
		b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0}]}
		var f:=fig("knight",0,Vector2(5,5))
		f.surface_id="street"
		var c:=make_game(b,[f],Dice.new(2))
		c.state.active_id=f.id
		f.actions_left=2
		var reach:=c.layered_reach()
		var node:=b.floor_geometry().node("street",Vector2(7,5))
		check(reach.can_reach(node))
		var before:=LayeredGrid.evaluations
		var moved:=c.move_from_fresh_reach(node,reach) if reuse else c.move_on_floor(node)
		check(moved)
		check_eq(f.pos,Vector2(7,5))
		check_eq(f.moves_taken,1)
		check_eq(f.actions_left,1)
		check_eq(c.command_history[-1]["key"],"move_on_floor")
		if reuse:
			check_eq(LayeredGrid.evaluations,before)


func test_objective_shortlist_is_bounded_stable_and_retains_nearest() -> void:
	var f:=fig("knight",0,Vector2(5,5))
	var scores: Array[float]=[12.0,3.0,8.0,2.0,4.0,10.0,1.0,5.0]
	var selected:=BotPreference.objective_indices(f,scores)
	check(selected.size()>=3 and selected.size()<=5)
	check(selected.has(6))
	check_eq(selected,BotPreference.objective_indices(f,scores))
	check_eq(BotPreference.objective_indices(f,[1.0]),[0])


func test_reused_exit_reach_matches_standard_exit_and_avoids_repeated_searches() -> void:
	for reuse in [false,true]:
		var b:=make_board()
		b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0}]}
		var f:=fig("knight",0,Vector2(2,5))
		f.surface_id="street"
		var c:=make_game(b,[f],Dice.new(2))
		c.state.active_id=f.id
		f.actions_left=2
		var reach:=c.layered_reach()
		var n:=b.floor_geometry().node("street",Vector2(0.5,5))
		check(LayeredLoot.exit_nodes(c,reach).has(n))
		check_eq(LayeredLoot.exit_nodes(c,reach),LayeredLoot.exit_nodes(c))
		var before:=LayeredGrid.evaluations
		check(LayeredLoot.exit(c,n,reach) if reuse else LayeredLoot.exit(c,n))
		check(f.exited)
		check_eq(f.moves_taken,1)
		if reuse:
			check_eq(LayeredGrid.evaluations,before)


func test_local_goal_uses_exact_field_without_spending_search_budget() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0}]}
	var f:=fig("knight",0,Vector2(5,5))
	f.surface_id="street"
	var c:=make_game(b,[f],Dice.new(2))
	var layout:=b.floor_geometry()
	var grid:=LayeredGrid.new(layout,f,c.state.figures)
	grid.ai_work={"remaining":25}
	var start:=layout.node("street",f.pos)
	var target:=layout.node("street",Vector2(7,5))
	var local:=LayeredReach.search(grid,start,6.0)
	var estimate:=func(n: Vector3i) -> float:return layout.point(n).distance_to(layout.point(target))
	var evaluate:=func(n: Vector3i) -> float:return 0.0 if n==target else INF
	var before:=LayeredGrid.edge_evaluations
	var result:=LayeredCombatRoute.search_or_reuse(grid,start,estimate,evaluate,local,"test",false,25)
	check(result.get("local",false))
	check_eq(result.get("goal"),target)
	check_eq(result.get("path"),local.path_to(target))
	check_eq(grid.ai_work["remaining"],25)
	check_eq(LayeredGrid.edge_evaluations,before)


func test_second_move_route_reuse_checks_target_and_fresh_reach() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0}]}
	var f:=fig("knight",0,Vector2(5,5))
	f.surface_id="street"
	var c:=make_game(b,[f],Dice.new(2))
	c.state.active_id=f.id
	f.actions_left=2
	var layout:=b.floor_geometry()
	var grid:=LayeredGrid.new(layout,f,c.state.figures)
	var work: Dictionary={"remaining":1800}
	grid.ai_work=work
	var start:=layout.node("street",f.pos)
	var target:=layout.node("street",Vector2(20,5))
	var estimate:=func(n: Vector3i) -> float:return layout.point(n).distance_to(layout.point(target))
	var evaluate:=func(n: Vector3i) -> float:return 0.0 if n==target else INF
	var reach:=c.layered_reach()
	var first:=LayeredCombatRoute.search_or_reuse(grid,start,estimate,evaluate,reach,"test",false,1800)
	check_eq(first.get("goal"),target)
	if first.is_empty():
		return
	var path: Array[Vector3i]=first["path"]
	var step:=path[4]
	check(c.move_from_fresh_reach(step,reach))
	var next_grid:=LayeredGrid.new(layout,f,c.state.figures)
	next_grid.ai_work=work
	var next_reach:=c.layered_reach()
	var remaining:=int(work["remaining"])
	var second:=LayeredCombatRoute.search_or_reuse(next_grid,step,estimate,evaluate,next_reach,"test",false,1800)
	check(second.get("reused",false))
	check_eq(work["remaining"],remaining)
	check_eq(second.get("goal"),target)
	var invalid:=func(_n: Vector3i) -> float:return INF
	check(LayeredCombatRoute.reuse_route(next_grid,next_reach,invalid,"test").is_empty())
	b.floor_layout["solids"]=[[24,0,24,2,3,2]]
	var revised_grid:=LayeredGrid.new(b.floor_geometry(),f,c.state.figures)
	revised_grid.ai_work=work
	check(LayeredCombatRoute.reuse_route(revised_grid,next_reach,evaluate,"test").is_empty())


func test_indexed_treasure_goal_handles_off_lattice_tokens() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0},{"id":"upper","rect":[8,8,8,8],"level":3}]}
	var f:=fig("knight",0,Vector2(8,9))
	f.surface_id="street"
	var c:=make_game(b,[f],Dice.new(2))
	var token:=TreasureToken.new(0,Vector2(11.24,9.23))
	token.surface_id="street"
	c.state.treasures.append(token)
	var upper:=TreasureToken.new(1,Vector2(9,9))
	upper.surface_id="upper"
	c.state.treasures.append(upper)
	var layout:=b.floor_geometry()
	var grid:=LayeredGrid.new(layout,f,c.state.figures)
	var start:=layout.node(f.surface_id,f.pos)
	var reach:=LayeredReach.search(grid,start,6.0)
	var result:=LayeredObjectiveRoute.treasure_search(c.state,f,grid,start,false,reach)
	check(not result.is_empty())
	if result.is_empty():
		return
	var goal: Vector3i=result["goal"]
	check_eq(layout.surface_id(goal),"street")
	check(layout.point(goal).distance_to(token.pos)<=0.8)
	var best:=INF
	for n: Vector3i in reach.cost:
		if layout.surface_id(n)=="street" and layout.point(n).distance_to(token.pos)<=0.8:
			best=minf(best,float(reach.cost[n]))
	check_eq(result["cost"],best)
	check_eq(result["expanded"],0)


func test_spent_casting_action_uses_ordinary_goal_routing() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0}]}
	var f:=fig("wizard",0,Vector2(5,5))
	f.surface_id="street"
	var c:=make_game(b,[f],Dice.new(2))
	c.state.active_id=f.id
	f.actions_left=2
	c.state.spellbooks[0]={"teleport":10,"leap":8}
	check(not LayeredObjectiveRoute.eligible(c,f,false))
	f.acted=true
	f.non_moves=1
	f.actions_left=1
	check(not c.can_act())
	check(LayeredObjectiveRoute.eligible(c,f,false))


func test_direct_shortcut_considers_legal_teleport_without_wide_field() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0}]}
	var f:=fig("wizard",0,Vector2(5,5))
	f.surface_id="street"
	var c:=make_game(b,[f],Dice.new(2))
	c.state.active_id=f.id
	f.actions_left=2
	c.state.spell_catalog=JsonFile.read("res://data/spells.json")
	c.state.spellbooks[0]={"teleport":10}
	var token:=TreasureToken.new(0,Vector2(17,5))
	token.surface_id="street"
	c.state.treasures.append(token)
	var layout:=b.floor_geometry()
	var grid:=LayeredGrid.new(layout,f,c.state.figures)
	grid.ai_work={"remaining":240}
	var reach:=c.layered_reach()
	check(not LayeredTactics.needs_bridge_field(c,f))
	check(LayeredTactics.direct_shortcut(c,f,layout,reach,grid))
	check(c.history.any(func(e: GameEvent) -> bool:return e.type=="cast_roll"))
	check(int(grid.ai_work["remaining"])<240)
	check_eq(f.moves_taken,0)


func test_imperfect_extraction_aims_at_permitted_library_door() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0}]}
	var f:=fig("knight",0,Vector2(2,5))
	f.surface_id="street"
	var c:=make_game(b,[f],Dice.new(19))
	c.state.scenario_special="underground_library"
	var layout:=b.floor_geometry()
	var grid:=LayeredGrid.new(layout,f,c.state.figures)
	grid.ai_work={"remaining":25}
	var start:=layout.node("street",f.pos)
	var route:=LayeredObjectiveRoute.exit_search(c.state,f,grid,start,true)
	check(not route.is_empty())
	if route.is_empty():
		return
	var segments:=MagicBot._leap_exit_segments(c.state,layout,f.side)
	check(not segments.is_empty())
	check(MagicBot._leap_exit_distance(segments,layout.world(route["goal"]))<MagicBot._leap_exit_distance(segments,layout.world(start)))
	check(int(route["expanded"])<=25)


func test_closed_exits_do_not_consume_optional_search_budget() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0}]}
	var f:=fig("knight",0,Vector2(5,5))
	f.surface_id="street"
	var c:=make_game(b,[f],Dice.new(19))
	c.state.scenario_special="red_king_ringworld"
	var layout:=b.floor_geometry()
	var grid:=LayeredGrid.new(layout,f,c.state.figures)
	grid.ai_work={"remaining":500}
	var start:=layout.node("street",f.pos)
	check(LayeredObjectiveRoute.exit_search(c.state,f,grid,start,true).is_empty())
	check_eq(grid.ai_work["remaining"],500)

func test_cached_static_neighbors_match_exhaustive_geometry() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,24,24],"level":0},{"id":"deck","rect":[4,4,8,8],"level":3}],"solids":[[7,0,5,1,4,7]]}
	var l:=b.floor_geometry()
	for z in l.surfaces.size():
		for x in range(2,28,2):
			for y in range(2,28,2):
				var n:=Vector3i(x,y,z)
				var expected: Array[Vector3i]=[]
				if l.standable(n):
					for d: Vector2i in MoveGrid.NEIGHBORS:
						var next:=n+Vector3i(d.x,d.y,0)
						if l.standable(next) and l.neighbor_clear(n,next):
							expected.append(next)
				check_eq(l.walk_neighbors(n),expected)
				check_eq(l.walk_neighbors(n),expected)
	check(not l._walk_neighbors.is_empty())
	var start:=l.node("street",Vector2(7,9)-Vector2.RIGHT*MoveGrid.STEP)
	var across:=l.node("street",Vector2(7,9))
	check(not l.walk_neighbors(start).has(across))
	b.floor_layout["solids"]=[]
	var revised:=b.floor_geometry()
	check(revised._walk_neighbors.is_empty())
	check(revised.walk_neighbors(start).has(across))


func test_static_neighbors_do_not_cache_dynamic_occupation() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0}]}
	var f:=fig("knight",0,Vector2(5,5))
	var other:=fig("thug",1,Vector2(5,5)+Vector2.RIGHT*MoveGrid.STEP)
	f.surface_id="street"
	other.surface_id="street"
	var c:=make_game(b,[f,other],Dice.new(2))
	var l:=b.floor_geometry()
	var n:=l.node("street",f.pos)
	var blocked:=l.node("street",other.pos)
	check(l.walk_neighbors(n).has(blocked))
	var first:=LayeredGrid.new(l,f,c.state.figures)
	check(not first.open(blocked))
	other.pos=Vector2(20,20)
	var second:=LayeredGrid.new(l,f,c.state.figures)
	check(second.open(blocked))
	check(second.neighbors(n).any(func(edge: Dictionary) -> bool:return edge["to"]==blocked))
