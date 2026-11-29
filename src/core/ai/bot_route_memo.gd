class_name BotRouteMemo
extends RefCounted
## Deterministic route memoization. Prediction affects latency, not choices.
## Cache only ordinary walking searches; activation-dependent mechanics
## remain live. Every accepted path is refined and revalidated by prefix().

const VOLATILE_FIGURE_FIELDS := ["actions_left","moves_taken","acted","non_moves","used_stored_action","activated"]


## Route inputs, not the activation scheduler or random stream. The six
## excluded counters are not read by the ordinary route callbacks/grid.
## Retain effects, health, positions, gear, visibility, phase and scenario
## state conservatively. A changed target/terrain/occupant invalidates.
static func context(c: GameController) -> Dictionary:
	var s:=c.state
	var state:=BattleSnapshot.pack(s,BattleSnapshot.STATE)
	state.erase("active_id")
	state.erase("order_index")
	var figures: Array=[]
	for f in s.figures:
		var row:=BattleSnapshotParts.figure_data(f)
		for key in VOLATILE_FIGURE_FIELDS:
			row.erase(key)
		figures.append(row)
	var tokens: Array=[]
	for token in s.treasures:
		tokens.append(BattleSnapshot.pack(token,BattleSnapshot.TOKEN))
	return {"state":state,"board":BattleSnapshotParts.board_data(s.board),"figures":figures,"treasures":tokens}


## Share the board and mover checks, not the old occupancy map. Require
## identical scenario state, terrain and actor (apart from action counters).
## Local contact/visibility checks are recalculated whenever any figure is
## near the queried node, so remote true-sight/beauty changes cannot leak in.
static func seed_empty_checks(c: GameController,f: Figure,grid: LayeredGrid) -> void:
	var memo:=c.ai_route_hints
	if memo.is_empty() or int(memo.get("figure",-1))!=f.id or not memo.has("empty_checks") or grid.board==null or BoardTopology.linked(grid.board) or grid.running or grid.avoid_lethal or f.is_demon() or f.is_undead():
		return
	var old: Dictionary=memo["context"]
	var state:=BattleSnapshot.pack(c.state,BattleSnapshot.STATE)
	state.erase("active_id")
	state.erase("order_index")
	if old["state"]!=state or old["board"]!=BattleSnapshotParts.board_data(c.state.board):
		return
	var actor:=BattleSnapshotParts.figure_data(f)
	for key in VOLATILE_FIGURE_FIELDS:
		actor.erase(key)
	for row: Dictionary in old["figures"]:
		if int(row["id"])==f.id:
			if row==actor:
				grid.speculative_empty=memo["empty_checks"]
			return


## Air clearance depends on every figure's location (including wards).
## Unlike empty ground checks, require the complete original context.
static func seed_flight(c: GameController,f: Figure,grid: LayeredGrid) -> void:
	var memo:=c.ai_route_hints
	if not f.def.traits.has("flying") or memo.is_empty() or int(memo.get("figure",-1))!=f.id or not memo.has("flight") or grid.running or memo["context"]!=context(c):
		return
	var saved: Dictionary=memo["flight"]
	if saved["start"]!=grid.layout.node(f.surface_id,f.pos):
		return
	grid.flight_origin=saved["start"]
	grid.flight_checks=saved["checks"]


static func goal_key(goal: Dictionary) -> Array:
	var kind:=str(goal["kind"])
	if kind=="loot":
		return [kind,goal["token"].id,goal["node"]]
	if kind=="enemy":
		return [kind,goal["enemy"].id,goal["node"]]
	return [kind,goal["node"],goal.get("segments",[])]


static func route(c: GameController,f: Figure,grid: LayeredGrid,start: Vector3i,goal: Dictionary,heuristic: Callable,evaluate: Callable,budget: int) -> Dictionary:
	var memo:=c.ai_route_hints
	if not memo.is_empty() and int(memo.get("figure",-1))==f.id and int(memo.get("budget",0))==budget and not grid.ai_work.is_empty():
		# A full allowance is required: a truncated budget would have
		# produced a different prefix without precomputation.
		if int(grid.ai_work.get("remaining",0))>=budget and memo["context"]==context(c):
			for entry: Dictionary in memo["routes"]:
				if entry["key"]!=goal_key(goal) or entry["start"]!=start:
					continue
				var units:=int(entry["units"])
				if not grid.spend_ai_work(units):
					break
				_count(grid,"speculative_hits",1)
				_count(grid,"speculative_units",units)
				return entry["route"].duplicate(true)
		_count(grid,"speculative_misses",1)
	return LayeredCombatRoute.search_goal(grid,start,heuristic,evaluate,false,100.0,budget,true)


## Only complete ordinary ground fields, with exact context and allowance.
static func walking(c: GameController,f: Figure,grid: LayeredGrid,start: Vector3i,allowance: float) -> LayeredReach:
	var memo:=c.ai_route_hints
	if memo.is_empty() or int(memo.get("figure",-1))!=f.id or not memo.has("walking") or grid.running or grid.avoid_lethal or memo["context"]!=context(c):
		return null
	var saved: Dictionary=memo["walking"]
	if saved["start"]!=start or not is_equal_approx(float(saved["allowance"]),allowance):
		return null
	var r:=LayeredReach.new()
	r.start=start
	r.cost=saved["cost"].duplicate(true)
	r.prev=saved["prev"].duplicate(true)
	_count(grid,"speculative_walk_hits",1)
	return r


static func firing(c: GameController,f: Figure,reach: LayeredReach) -> Dictionary:
	var memo:=c.ai_route_hints
	if memo.is_empty() or int(memo.get("figure",-1))!=f.id or not memo.has("shot") or not memo.has("walking") or memo["context"]!=context(c):
		return {}
	if not reach.air_paths.is_empty() or reach.cost!=memo["walking"]["cost"] or reach.cost.keys()!=memo["shot"]["keys"]:
		return {}
	if not c.ai_work.is_empty():
		c.ai_work["speculative_shot_hits"]=int(c.ai_work.get("speculative_shot_hits",0))+1
	return {"node":memo["shot"]["node"]}


static func _count(grid: LayeredGrid,key: String,amount: int) -> void:
	if not grid.ai_work.is_empty():
		grid.ai_work[key]=int(grid.ai_work.get(key,0))+amount
