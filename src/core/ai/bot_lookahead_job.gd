class_name BotLookaheadJob
extends RefCounted
## Worker-owned clone; only plain value results are handed back after join.
var snapshot: Dictionary
var db: FigureDb
## No live board references; a series of joined jobs may share this store.
var geometry: BotPlanningGeometry
var figure_id: int
var result: Dictionary={}
var elapsed_ms:=0.0
var _cancel_mutex:=Mutex.new()
var _cancel_requested:=false


## Called by the main-thread scheduler; the worker checks at bounded search
## expansion boundaries. Never interrupt an authoritative controller action.
func cancel() -> void:
	_cancel_mutex.lock()
	_cancel_requested=true
	_cancel_mutex.unlock()


func cancelled() -> bool:
	_cancel_mutex.lock()
	var requested:=_cancel_requested
	_cancel_mutex.unlock()
	return requested


func run() -> void:
	var started:=Time.get_ticks_usec()
	if cancelled():
		return
	var isolated_board: Board=null
	if geometry!=null:
		isolated_board=geometry.board_for(snapshot["board"])
	var c:=BattleSnapshot.rebuild(snapshot,db,isolated_board)
	if c==null:
		return
	var f:=c.state.figure(figure_id)
	if f==null or not f.in_play() or c.state.board.floor_layout.is_empty():
		return
	var s:=c.state
	var l:=s.board.floor_geometry()
	var start:=l.node(f.surface_id,f.pos)
	var grid:=LayeredGrid.new(l,f,s.figures)
	grid.memoize_edges=true
	grid.count_evaluations=false
	grid.cancel_ai=cancelled
	if start.z<0 or not grid.open(start) or grid.stops(start):
		return
	var context:=BotRouteMemo.context(c)
	var budget:=BotTacticalRoute.route_budget(f)
	var routes: Array[Dictionary]=[]
	for goal: Dictionary in BotTacticalRoute.strategic_goals(c,f,l,start):
		if cancelled():
			return
		grid.ai_work={"remaining":budget}
		var callbacks:=BotTacticalRoute.route_callbacks(c,f,grid,goal)
		var route:=LayeredCombatRoute.search_goal(grid,start,callbacks["heuristic"],callbacks["evaluate"],false,100.0,budget,true)
		# A completed unsuccessful search is also a deterministic result.
		# Caching it avoids repeating the same expensive dead end.
		routes.append({"key":BotRouteMemo.goal_key(goal),"start":start,"units":budget-int(grid.ai_work["remaining"]),"route":route})
	if cancelled():
		return
	result={"figure":figure_id,"budget":budget,"context":context,"routes":routes}
	# For a ranged unit, precompute a complete small walking field and
	# firing shortlist when possible. Never publish a truncated field as
	# exact; large searches remain the ordinary live tactic.
	if f.ranged!=null and f.treasure_id<0 and not f.def.traits.has("flying") and not PlaneWalk.uses_direct(f) and FuryRules.target(s,f)==null and ScenarioColumns.contact(s.board,f.pos,f.elevation)==null:
		f.moves_taken=0
		var allowance:=MoveRules.allowance(f)
		grid.ai_work={}
		var walk:=LayeredReach.search(grid,start,allowance,false,640)
		if not walk.truncated:
			result["walking"]={"start":start,"allowance":allowance,"cost":walk.cost,"prev":walk.prev}
			result["shot"]={"keys":walk.cost.keys(),"node":LayeredBattleBot._shooting_spot_inner(c,f,l,walk)}
	if not cancelled() and f.def.traits.has("flying"):
		# Prepare the normal fallback shortlist on the isolated board. The
		# executor ranks again and uses only matching origin/destination
		# trajectories after its own landing and segment checks.
		grid.record_flight_checks=true
		grid.flight_origin=start
		var aerial:=LayeredReach.new()
		aerial.start=start
		aerial.cost[start]=0.0
		var rank:=BotFlightTactics.rank(c,f,l,start)
		f.moves_taken=0
		LayeredFlight.add(s,f,grid,aerial,MoveRules.allowance(f),rank,BotFlightTactics.LIMIT)
		result["flight"]={"start":start,"checks":grid.flight_checks.duplicate(true)}
	if cancelled():
		result={}
		return
	result["empty_checks"]=grid.export_empty_checks()
	result["coarse"]=geometry.export_delta() if geometry!=null else l.export_coarse_cache()
	elapsed_ms=float(Time.get_ticks_usec()-started)/1000.0
	# Do not retain the clone or live catalogue beyond the worker.
	snapshot={}
	db=null
