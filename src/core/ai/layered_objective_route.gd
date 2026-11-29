class_name LayeredObjectiveRoute
extends RefCounted
## Targeted search to legal treasure contact or an actual scenario exit.
## Topological shortcuts need a different heuristic and retain the general
## solver. Spell-aware searches also retain their wider exploration.

static func eligible(c: GameController,f: Figure,extracting: bool) -> bool:
	if not c.state.board.floor_layout.get("jumps",[]).is_empty():
		return false
	if f.side<0 or extracting or not CasterLoadout.is_caster(f.def.role) or not c.can_act() or f.health<=3:
		return true
	for id: String in ["teleport","leap","bridge"]:
		if c._magic.available_spell(f,id):
			return false
	return true


static func treasure_search(s: GameState,f: Figure,grid: LayeredGrid,start: Vector3i,imperfect: bool=false,local: LayeredReach=null,local_only: bool=false) -> Dictionary:
	if f.side<0 or f.def.traits.has("animal") or RuleHooks.any("cannot_carry_treasure",[s,f]):
		return {}
	var layout:=grid.layout
	var tokens: Array[TreasureToken]=[]
	for t in s.treasures:
		if t.on_ground() and t.ring_side==f.ring_side:
			tokens.append(t)
	if tokens.is_empty():
		return {}
	var preferences: Dictionary={}
	if imperfect:
		var scores: Array[float]=[]
		for t in tokens:
			var n:=layout.node(t.surface_id,t.pos)
			var distance:=layout.point(start).distance_to(t.pos)
			if n.z>=0:
				distance=layout.world(start).distance_to(layout.world(n))
			var penalty:=2.0+2.0*BotPreference.variation(s,f,t.id,"treasure")+BotPreference.treasure_penalty(s,f,t)
			preferences[t.id]=penalty
			scores.append(distance+penalty)
		var selected: Array[TreasureToken]=[]
		for i in BotPreference.objective_indices(f,scores):
			selected.append(tokens[i])
		tokens=selected
	var penalties: Dictionary={}
	var goals: Dictionary={}
	for t in tokens:
		goals[t.id]=layout.node(t.surface_id,t.pos)
	if imperfect:
		layout.prepare_coarse_navigation()
	for t in tokens:
		penalties[t.id]=float(preferences.get(t.id,0.0))
	var guides: Dictionary={}
	if imperfect and BoardTopology.linked(s.board):
		for t in tokens:
			guides[t.id]=LayeredPlanningEdges.portal_guide(s.board,t.pos)
	var heuristic:=func(n: Vector3i) -> float:
		var at:=layout.point(n)
		var best:=INF
		for t in tokens:
			# Guardians allow a slightly wider contact region than normal loot.
			var radius:=1.5 if t.frozen and s.scenario_special=="complex_temple" else 0.8
			var distance:=layout.coarse_distance(n,goals[t.id]) if imperfect else at.distance_to(t.pos)
			if guides.has(t.id):
				var guide: Callable=guides[t.id]
				distance=float(guide.call(at))
			elif BoardTopology.linked(s.board):
				distance=LayeredPlanningEdges.distance(s.board,at,t.pos)
			best=minf(best,maxf(0.0,distance-radius)+float(penalties[t.id]))
		return best
	# Normal treasure contacts occupy just a small physical neighborhood. Keep
	# special column guardians on their original exact scenario evaluator.
	var contacts: Dictionary={}
	var guardians: Array[TreasureToken]=[]
	for t in tokens:
		if t.frozen and s.scenario_special=="complex_temple":
			guardians.append(t)
			continue
		var center: Vector3i=goals[t.id]
		if center.z<0:
			continue
		var radius:=ceili(0.8/MoveGrid.STEP)+1
		for dx in range(-radius,radius+1):
			for dy in range(-radius,radius+1):
				var n:=center+Vector3i(dx,dy,0)
				if t.pos.distance_to(layout.point(n))<=0.8 and not contacts.has(n):
					contacts[n]=float(penalties[t.id])
	var evaluate:=func(n: Vector3i) -> float:
		if guardians.is_empty():
			return float(contacts.get(n,INF))
		# Preserve authored token ordering when guardian and normal
		# objectives coexist, including the original guardian contact rule.
		for t in tokens:
			if t.surface_id!=layout.surface_id(n):
				continue
			if t.frozen and s.scenario_special=="complex_temple":
				var guardian:=ScenarioColumns.contact(s.board,layout.point(n),layout.height(n))
				if guardian!=null and guardian.rect.get_center().distance_to(t.pos)<0.01:
					return float(penalties[t.id])
			elif t.pos.distance_to(layout.point(n))<=0.8:
				return float(penalties[t.id])
		return INF
	if local_only:
		return LayeredCombatRoute.local_goal(local,evaluate,true) if local!=null else {}
	return LayeredCombatRoute.search_or_reuse(grid,start,heuristic,evaluate,local,"treasure",true,BotPreference.route_budget(f) if imperfect else 0)


static func exit_search(s: GameState,f: Figure,grid: LayeredGrid,start: Vector3i,imperfect: bool=false,local: LayeredReach=null) -> Dictionary:
	var layout:=grid.layout
	# The exact solver keeps its original admissible edge lower bound.
	# AI estimates aim at actual exits, including narrow library doors.
	var segments: Array[PackedVector3Array]=[]
	if imperfect:
		segments=MagicBot._leap_exit_segments(s,layout,f.side)
		if segments.is_empty():
			return {}
	var heuristic:=func(n: Vector3i) -> float:
		if BoardTopology.linked(s.board):
			# Any edge could be reached more cheaply through a transfer.
			return 0.0
		if imperfect:
			return MagicBot._leap_exit_distance(segments,layout.world(n))
		return maxf(0.0,TreasureRules.edge_distance(s.board,layout.point(n))-Figure.BASE_RADIUS-0.01)
	var evaluate:=func(n: Vector3i) -> float:
		if not LayeredLoot.is_exit(s,layout,n,f.side):
			return INF
		if imperfect and f.side>=0:
			for enemy in grid.others:
				if enemy.side!=f.side and Contact.touches_position(enemy,layout.point(n),layout.height(n),layout.surface_id(n)):
					return INF
		return 0.0
	return LayeredCombatRoute.search_or_reuse(grid,start,heuristic,evaluate,local,"exit",true,BotPreference.route_budget(f) if imperfect else 0)


static func move(c: GameController,f: Figure,layout: FloorLayout,reach: LayeredReach,grid: LayeredGrid,quarry: Figure,extracting: bool) -> bool:
	var tried_combat:=false
	if not extracting and BotPreference.prefers_combat(c.state,f):
		tried_combat=true
		if LayeredCombatRoute.move(c,f,layout,reach,grid,quarry):
			return true
		if c.awaiting_reaction() or c.state.active()!=f:
			return true
	var route:=exit_search(c.state,f,grid,reach.start,true,reach) if extracting else treasure_search(c.state,f,grid,reach.start,true,reach)
	if route.is_empty() or route["goal"]==reach.start:
		# If already beside a permitted exit, do not chase a random
		# opponent just because the final off-table step is unavailable.
		if extracting and LayeredLoot.is_exit(c.state,layout,reach.start,f.side):
			return false
		return not tried_combat and LayeredCombatRoute.move(c,f,layout,reach,grid,quarry)
	var path: Array[Vector3i]=route["path"]
	if f.treasure_id>=0 and RunForIt.ready(c,true):
		var run:=LayeredMovement.reach(c,false,true,true)
		for i in range(path.size()-1,0,-1):
			if reach.can_reach(path[i]):
				break
			if run.can_reach(path[i]) and c.commit_movement("run_talisman",path[i]):
				return true
	for i in range(path.size()-1,0,-1):
		if reach.can_reach(path[i]):
			return c.move_from_fresh_reach(path[i],reach)
	return false
