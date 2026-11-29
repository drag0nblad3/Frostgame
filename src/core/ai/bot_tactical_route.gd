class_name BotTacticalRoute
extends RefCounted
## Strategic intent -> bounded intermediate route -> legal fine prefix.
## No exhaustive local field on a successful plan. Only used inside a
## recorded bot decision; destination-only player commands remain exact.

static func try_move(c: GameController,f: Figure,grid: LayeredGrid) -> bool:
	var s:=c.state
	var l:=grid.layout
	if c.ai_work.is_empty() or not c.recording_command or not LayeredMovement.eligible(c) or PlaneWalk.uses_direct(f) or FuryRules.target(s,f)!=null:
		return false
	if ScenarioColumns.contact(s.board,f.pos,f.elevation)!=null or RedKingVeil.active(s) or RedKingHerded.active(s) or RealityCracks.id(s)==12:
		return false
	if LayeredTactics.needs_bridge_field(c,f):
		return false
	# Ranged units with an attack left keep their firing-position tactic.
	if f.ranged!=null and f.treasure_id<0 and f.actions_left>=2 and (not f.ranged.needs_reload or f.loaded):
		return false
	var start:=l.node(f.surface_id,f.pos)
	if not grid.open(start) or grid.stops(start):
		return false
	var goals:=strategic_goals(c,f,l,start)
	if goals.is_empty():
		return false
	_count(grid,"directed_attempts",1)
	var allowance:=MoveRules.allowance(f)
	var budget:=route_budget(f)
	for goal: Dictionary in goals:
		var target: Vector3i=goal["node"]
		var kind:=str(goal["kind"])
		var callbacks:=route_callbacks(c,f,grid,goal)
		var rank: Callable=callbacks["rank"]
		var evaluate: Callable=callbacks["evaluate"]
		var heuristic: Callable=callbacks["heuristic"]
		# Flyers use the same strategic target but validate only a small
		# ranked sample of air routes, before considering ordinary walking.
		var route:=BotRouteMemo.route(c,f,grid,start,goal,heuristic,evaluate,budget)
		_count(grid,"directed_expanded",int(route.get("expanded",0)))
		var reach:=prefix(grid,start,route.get("path",[]),allowance,rank,evaluate)
		if f.def.traits.has("flying"):
			var air_rank:=func(at: Vector3) -> float:
				return MagicBot._leap_exit_distance(goal["segments"],at) if kind=="exit" else at.distance_to(l.world(target))
			LayeredFlight.add(s,f,grid,reach,allowance,air_rank,12)
		var best: Variant=null
		var best_score:=INF
		var initial:=float(rank.call(start))
		for n: Vector3i in reach.cost:
			if n==start or BattleBoundary.blocks_end(s.board.boundaries,l.point(n)):
				continue
			var reached:=is_finite(float(evaluate.call(n)))
			var score:=float(rank.call(n))+0.02*float(reach.cost[n])
			if reached:
				score=-100.0+float(reach.cost[n])
			if (reached or score<initial-0.35 or (not route.get("partial",true) and float(reach.cost[n])>=allowance-1.0)) and score<best_score:
				best=n
				best_score=score
		if best==null:
			continue
		if f.side<0 and kind=="enemy":
			PackRules.remember(s,f,goal["enemy"])
		if kind=="exit" and LayeredLoot.exit_nodes(c,reach).has(best):
			_count(grid,"directed_moves",1)
			return BattleRecord.run(c,"exit_on_floor",{"node":best},func() -> bool:return LayeredLoot.exit(c,best,reach))
		_count(grid,"directed_moves",1)
		return c.move_from_fresh_reach(best,reach)
	_count(grid,"directed_fallbacks",1)
	return false



static func route_budget(f: Figure) -> int:
	return roundi(lerpf(72.0,144.0,BotPreference.trait_value(f,"deliberation")))


## Identical pure callbacks for the live and speculative search. They close
## over only the supplied controller (an isolated clone on the planner).
static func route_callbacks(c: GameController,f: Figure,grid: LayeredGrid,goal: Dictionary) -> Dictionary:
	var s:=c.state
	var l:=grid.layout
	var target: Vector3i=goal["node"]
	var kind:=str(goal["kind"])
	var guide:=LayeredPlanningEdges.portal_guide(s.board,l.point(target))
	var rank:=func(n: Vector3i) -> float:
		if kind=="exit":
			return MagicBot._leap_exit_distance(goal["segments"],l.world(n))
		return float(guide.call(l.point(n))) if BoardTopology.linked(s.board) else l.coarse_distance(n,target)
	var evaluate:=func(n: Vector3i) -> float:
		if kind=="exit":
			return 0.0 if LayeredLoot.is_exit(s,l,n,f.side) and not grid.stops(n) else INF
		if kind=="loot":
			var token: TreasureToken=goal["token"]
			return 0.0 if l.surface_id(n)==token.surface_id and l.point(n).distance_to(token.pos)<=0.8 else INF
		var enemy: Figure=goal["enemy"]
		return 0.0 if Contact.touches_position(enemy,l.point(n),l.height(n),l.surface_id(n)) else INF
	var heuristic:=func(n: Vector3i) -> float:
		if kind=="exit" and BoardTopology.linked(s.board):
			return 0.0
		return maxf(0.0,float(rank.call(n))-(0.8 if kind=="loot" else Contact.CONTACT if kind=="enemy" else 0.0))
	return {"rank":rank,"evaluate":evaluate,"heuristic":heuristic}

static func _strategic_distance(board: Board,l: FloorLayout,a: Vector3i,b: Vector3i) -> float:
	if BoardTopology.linked(board):
		var guide:=LayeredPlanningEdges.portal_guide(board,l.point(b))
		return float(guide.call(l.point(a)))
	return l.coarse_distance(a,b)


static func strategic_goals(c: GameController,f: Figure,l: FloorLayout,start: Vector3i) -> Array[Dictionary]:
	var s:=c.state
	var goals: Array[Dictionary]=[]
	if f.treasure_id>=0 or (f.side>=0 and RedKingInvestigations.active(s) and not RedKingInvestigations.has_objectives(s)):
		var segments:=MagicBot._leap_exit_segments(s,l,f.side)
		if not segments.is_empty():
			goals.append({"kind":"exit","node":start,"segments":segments})
		return goals
	var combat:=f.side<0 or BotPreference.prefers_combat(s,f)
	if not combat and not f.def.traits.has("animal") and not RuleHooks.any("cannot_carry_treasure",[s,f]):
		for token in s.treasures:
			if not token.on_ground() or token.frozen or token.ring_side!=f.ring_side:
				continue
			var n:=l.node(token.surface_id,token.pos)
			if n.z>=0:
				var value:=_strategic_distance(s.board,l,start,n)+BotPreference.treasure_penalty(s,f,token)+2.0*BotPreference.variation(s,f,token.id,"treasure")
				goals.append({"kind":"loot","node":n,"token":token,"score":value})
	if goals.is_empty():
		var quarry:=PackRules.pursuit(s,f) if f.side<0 else null
		if f.side<0 and quarry==null:
			quarry=CreatureBot.closest(c,f)
		if f.side<0 and quarry==null:
			return goals
		for enemy in s.figures:
			if not enemy.in_play() or enemy.side==f.side or enemy.ring_side!=f.ring_side or (quarry!=null and enemy!=quarry) or WormRider.ignored(f,enemy) or RingworldBot.protected_key(s,f,enemy) or (RedKingMadMan.hunter(f) and RedKingMadMan.is_ryce(enemy)) or not IllusionRules.visible_to(s.figures,f,enemy):
				continue
			var n:=l.node(enemy.surface_id,enemy.pos)
			if n.z>=0:
				var value:=_strategic_distance(s.board,l,start,n)+BotPreference.charge_penalty(s,f,enemy)+(0.0 if BotTargets.can_harm(f,enemy,f.melee) else 20.0)
				goals.append({"kind":"enemy","node":n,"enemy":enemy,"score":value})
	goals.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:return float(a["score"])<float(b["score"]))
	return goals.slice(0,2)


## Every returned node has a complete fine path and exact paid movement.
## Refine only the last two legal positions, not the entire movement disk.
static func prefix(grid: LayeredGrid,start: Vector3i,path: Array,allowance: float,rank: Callable,evaluate: Callable) -> LayeredReach:
	var r:=LayeredReach.new()
	r.start=start
	r.cost[start]=0.0
	var previous:=start
	var paid:=0.0
	for i in range(1,path.size()):
		var n: Vector3i=path[i]
		if grid.stops(previous):
			break
		var step:=INF
		for edge in grid.neighbors(previous):
			if edge["to"]==n:
				step=minf(step,float(edge["cost"]))
		if paid+step>allowance+0.001 or r.cost.has(n):
			break
		paid+=step
		r.cost[n]=paid
		r.prev[n]=previous
		previous=n
	var seeds: Array[Vector3i]=[previous]
	if r.prev.has(previous):
		seeds.append(r.prev[previous])
	for depth in 2:
		var next_seeds: Array[Vector3i]=[]
		var scores: Dictionary={}
		for seed in seeds:
			if grid.stops(seed):
				continue
			for edge in grid.neighbors(seed):
				var n: Vector3i=edge["to"]
				var total:=float(r.cost[seed])+float(edge["cost"])
				if total>allowance+0.001 or r.cost.has(n):
					continue
				r.cost[n]=total
				r.prev[n]=seed
				scores[n]=(-100.0 if is_finite(float(evaluate.call(n))) else float(rank.call(n)))+0.02*total
				next_seeds.append(n)
		next_seeds.sort_custom(func(a: Vector3i,b: Vector3i) -> bool:return scores[a]<scores[b])
		seeds=next_seeds.slice(0,3)
	return r


static func _count(grid: LayeredGrid,key: String,amount: int) -> void:
	if not grid.ai_work.is_empty():
		grid.ai_work[key]=int(grid.ai_work.get(key,0))+amount
