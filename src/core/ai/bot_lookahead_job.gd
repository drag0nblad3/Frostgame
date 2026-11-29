class_name BotLookaheadJob
extends RefCounted
## Worker-owned clone; only plain value results are handed back after join.
var snapshot: Dictionary
var db: FigureDb
var figure_id: int
var result: Dictionary={}
var elapsed_ms:=0.0


func run() -> void:
	var started:=Time.get_ticks_usec()
	var c:=BattleSnapshot.rebuild(snapshot,db)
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
	if start.z<0 or not grid.open(start) or grid.stops(start):
		return
	var context:=BotRouteMemo.context(c)
	var budget:=BotTacticalRoute.route_budget(f)
	var routes: Array[Dictionary]=[]
	for goal: Dictionary in BotTacticalRoute.strategic_goals(c,f,l,start):
		grid.ai_work={"remaining":budget}
		var callbacks:=BotTacticalRoute.route_callbacks(c,f,grid,goal)
		var route:=LayeredCombatRoute.search_goal(grid,start,callbacks["heuristic"],callbacks["evaluate"],false,100.0,budget,true)
		if not route.is_empty():
			routes.append({"key":BotRouteMemo.goal_key(goal),"start":start,"units":budget-int(grid.ai_work["remaining"]),"route":route})
	result={"figure":figure_id,"budget":budget,"context":context,"routes":routes,"coarse":l.export_coarse_cache()}
	elapsed_ms=float(Time.get_ticks_usec()-started)/1000.0
	# Do not retain the clone or live catalogue beyond the worker.
	snapshot={}
	db=null
