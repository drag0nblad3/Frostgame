extends TestCase
## Bot activations on a worker thread match inline play and buffer their events.


func _controller(seed_value: int) -> GameController:
	var s := ScenarioLoader.load_id("skirmish", db(), terrain())
	var c := GameController.new(s, Dice.new(seed_value))
	c.start_game()
	return c


func _play(c: GameController, threaded: bool, activations: int) -> Array[GameEvent]:
	var runner := BotRunner.new()
	runner.threaded = threaded
	var seen: Array[GameEvent] = []
	c.event_emitted.connect(func(e: GameEvent) -> void:
		if not runner.capture(e):
			seen.append(e))
	for i in activations:
		if c.state.over:
			break
		runner.start(c)
		while runner.busy() and not runner.done():
			OS.delay_usec(200)
		seen.append_array(runner.take_events())
	return seen


func test_threaded_matches_inline() -> void:
	var inline := _play(_controller(5), false, 12)
	var threaded := _play(_controller(5), true, 12)
	check(inline.size() > 0, "bot produced events")
	check_eq(threaded.size(), inline.size())
	for i in mini(inline.size(), threaded.size()):
		check_eq(threaded[i].type, inline[i].type)


func test_finish_drops_pending_events() -> void:
	var c := _controller(9)
	var runner := BotRunner.new()
	runner.threaded = true
	c.event_emitted.connect(func(e: GameEvent) -> void: runner.capture(e))
	runner.start(c)
	runner.finish()
	check(not runner.busy())
	check(runner.take_events().is_empty())


func test_finished_runner_releases_battle() -> void:
	for threaded in [false,true]:
		var c:=_controller(9)
		var runner:=BotRunner.new()
		runner.threaded=threaded
		var reference: WeakRef=weakref(c)
		c.event_emitted.connect(func(e: GameEvent) -> void: runner.capture(e))
		runner.start(c)
		while runner.busy() and not runner.done():
			OS.delay_usec(200)
		check(runner._controller==null)
		check(runner.last_ms>=0.0)
		c=null
		check(reference.get_ref()==null,"finished runner must not retain its battle")
		runner.finish()


func _planning_fixture() -> GameController:
	var b:=make_board([],Vector2(16,16))
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,16,16],"level":0}]}
	var f:=fig("knight",0,Vector2(3,5))
	var enemy:=fig("thug",1,Vector2(12,5))
	f.surface_id="street"
	enemy.surface_id="street"
	var c:=make_game(b,[f,enemy],Dice.new(22))
	c.state.creature_db=db()
	c.state.content_profile=db().content_profile
	c.state.order.assign([0,1])
	c.state.phase=Phase.of_figure(f)
	return c


func test_speculative_worker_isolated_and_exact_memo_parity() -> void:
	var c:=_planning_fixture()
	var f:=c.state.figure(1)
	var original:=BattleSnapshot.capture(c)
	var job:=BotLookaheadJob.new()
	job.snapshot=BattleSnapshot.capture(c,{},false)
	job.db=c.state.creature_db
	job.figure_id=f.id
	RuleHooks._install()
	var task:=WorkerThreadPool.add_task(job.run,false)
	WorkerThreadPool.wait_for_task_completion(task)
	check_eq(BattleSnapshot.capture(c),original,"planning never changes live state or RNG")
	check(not job.result.is_empty(),"prediction produced")
	if job.result.is_empty():
		return
	check(BattleSnapshot.plain(job.result),"no shared figure or terrain objects")
	check_eq(job.result["context"],BotRouteMemo.context(c))
	var l:=c.state.board.floor_geometry()
	var start:=l.node(f.surface_id,f.pos)
	var goals:=BotTacticalRoute.strategic_goals(c,f,l,start)
	check(not goals.is_empty())
	if goals.is_empty():
		return
	var goal: Dictionary=goals[0]
	var budget:=BotTacticalRoute.route_budget(f)
	var grid:=LayeredGrid.new(l,f,c.state.figures)
	grid.ai_work={"remaining":budget}
	var callbacks:=BotTacticalRoute.route_callbacks(c,f,grid,goal)
	var direct:=BotRouteMemo.route(c,f,grid,start,goal,callbacks["heuristic"],callbacks["evaluate"],budget)
	var remaining:=int(grid.ai_work["remaining"])
	c.ai_route_hints=job.result
	grid=LayeredGrid.new(l,f,c.state.figures)
	grid.ai_work={"remaining":budget}
	callbacks=BotTacticalRoute.route_callbacks(c,f,grid,goal)
	var cached:=BotRouteMemo.route(c,f,grid,start,goal,callbacks["heuristic"],callbacks["evaluate"],budget)
	check_eq(cached,direct)
	check_eq(grid.ai_work["remaining"],remaining)
	check_eq(grid.ai_work.get("speculative_hits",0),1)
	# Moving an occupant invalidates the dynamic plan, including its
	# target ranking, but the immutable terrain description stays valid.
	c.state.figure(2).pos=Vector2(11,6)
	grid=LayeredGrid.new(l,f,c.state.figures)
	grid.ai_work={"remaining":budget}
	goal=BotTacticalRoute.strategic_goals(c,f,l,start)[0]
	callbacks=BotTacticalRoute.route_callbacks(c,f,grid,goal)
	BotRouteMemo.route(c,f,grid,start,goal,callbacks["heuristic"],callbacks["evaluate"],budget)
	check_eq(grid.ai_work.get("speculative_hits",0),0)
	check_eq(grid.ai_work.get("speculative_misses",0),1)
	check_eq(job.result["context"]["board"],BattleSnapshotParts.board_data(c.state.board))
	c.ai_route_hints={}


func test_lookahead_handoff_and_terrain_invalidation() -> void:
	var c:=_planning_fixture()
	var planner:=BotLookahead.new()
	planner.enabled=true
	check_eq(BotLookahead.predict(c,0).id,2)
	planner.prefetch(c,-2)
	check(planner._task>=0)
	if planner._task<0:
		return
	while not WorkerThreadPool.is_task_completed(planner._task):
		OS.delay_usec(200)
	planner.install(c)
	check_eq(planner.installed,1)
	check(not c.ai_route_hints.is_empty())
	c.ai_route_hints={}
	c.emit("test_change",{})
	planner.prefetch(c,-2)
	if planner._task>=0:
		while not WorkerThreadPool.is_task_completed(planner._task):
			OS.delay_usec(200)
	c.state.board.set_boundaries([{"a":Vector2(8,0),"b":Vector2(8,16),"movement":true}])
	planner.install(c)
	check(c.ai_route_hints.is_empty())
	check(planner.discarded>0)
	planner.finish()
	check_eq(planner._task,-1)
	check(planner._job==null)


func test_static_fine_cache_handoff_matches_fresh_geometry() -> void:
	var c:=_planning_fixture()
	var fresh:=c.state.board.floor_geometry()
	var copy:=BattleSnapshotParts.make_board(BattleSnapshotParts.board_data(c.state.board)).floor_geometry()
	var start:=copy.node("street",Vector2(3,5))
	var neighbors:=copy.walk_neighbors(start)
	var cache:=copy.export_coarse_cache()
	check(not cache["walking"].is_empty())
	check(BattleSnapshot.plain(cache))
	fresh.import_coarse_cache(cache)
	check_eq(fresh.walk_neighbors(start),neighbors)
	for next in neighbors:
		check_eq(fresh.standable(next),copy.standable(next))
		check_eq(fresh.neighbor_clear(start,next),copy.neighbor_clear(start,next))
	# Static geometry must remain useful after a figure moves.
	c.state.figure(2).pos=Vector2(8,5)
	check_eq(fresh.walk_neighbors(start),neighbors)


func test_cancelled_prediction_never_publishes_or_advances_live_dice() -> void:
	var c:=_planning_fixture()
	var original:=BattleSnapshot.capture(c)
	var job:=BotLookaheadJob.new()
	job.snapshot=BattleSnapshot.capture(c,{},false)
	job.db=c.state.creature_db
	job.figure_id=1
	job.cancel()
	var task:=WorkerThreadPool.add_task(job.run,false)
	WorkerThreadPool.wait_for_task_completion(task)
	check(job.cancelled())
	check(job.result.is_empty())
	check_eq(BattleSnapshot.capture(c),original)
	var grid:=LayeredGrid.new(c.state.board.floor_geometry(),c.state.figure(1),c.state.figures)
	grid.ai_work={"remaining":10}
	grid.cancel_ai=job.cancelled
	check(not grid.spend_ai_work())
	check_eq(grid.ai_work["remaining"],10)


func test_scheduler_cancels_obsolete_prediction_without_waiting() -> void:
	var c:=_planning_fixture()
	var planner:=BotLookahead.new()
	planner.enabled=true
	planner.prefetch(c,-2)
	check(planner._job!=null)
	if planner._job==null:
		return
	var job:=planner._job
	c.state.figure(job.figure_id).out_of_action=true
	planner._cancel_if_obsolete(c)
	check(job.cancelled())
	check(planner._task>=0,"cancellation does not synchronously join")
	planner.finish()
	check(planner._task<0)
	check(planner._ready.is_empty())


func test_empty_node_prediction_survives_remote_movement_but_not_new_blocker() -> void:
	var c:=_planning_fixture()
	var f:=c.state.figure(1)
	var l:=c.state.board.floor_geometry()
	var grid:=LayeredGrid.new(l,f,c.state.figures)
	grid.memoize_edges=true
	var safe:=l.node("street",Vector2(4,5))
	var blocked:=l.node("street",Vector2(7,5))
	check(grid.open(safe))
	check(not grid.stops(safe))
	check(grid.open(blocked))
	check(not grid.stops(blocked))
	var old_context:=BotRouteMemo.context(c)
	c.ai_route_hints={"figure":f.id,"context":old_context,"empty_checks":grid.export_empty_checks()}
	# An unrelated move does not invalidate the geometry/empty-space checks.
	c.state.figure(2).pos=Vector2(7,5)
	var live:=LayeredGrid.new(l,f,c.state.figures)
	live.memoize_edges=true
	live.ai_work={"remaining":100}
	BotRouteMemo.seed_empty_checks(c,f,live)
	check(live.open(safe))
	check(not live.stops(safe))
	check_eq(live.ai_work.get("speculative_node_hits",0),2)
	check(not live.open(blocked))
	check(live.stops(blocked))
	check_eq(live.ai_work.get("speculative_node_hits",0),2)
	var fresh:=LayeredGrid.new(l,f,c.state.figures)
	for n in [safe,blocked]:
		check_eq(live.open(n),fresh.open(n))
		check_eq(live.stops(n),fresh.stops(n))
	# Movement-affecting actor changes invalidate the entire empty cache.
	f.spell_effects["levitate"]=1
	var changed:=LayeredGrid.new(l,f,c.state.figures)
	BotRouteMemo.seed_empty_checks(c,f,changed)
	check(changed.speculative_empty.is_empty())
	c.ai_route_hints={}


func test_empty_checks_do_not_reuse_old_occupied_nodes() -> void:
	var c:=_planning_fixture()
	var f:=c.state.figure(1)
	var l:=c.state.board.floor_geometry()
	var grid:=LayeredGrid.new(l,f,c.state.figures)
	grid.memoize_edges=true
	var n:=l.node("street",Vector2(12,5))
	check(not grid.open(n))
	check(grid.stops(n))
	var cache:=grid.export_empty_checks()
	check(not cache["open"].has(n))
	check(not cache["stops"].has(n))
	c.ai_route_hints={"figure":f.id,"context":BotRouteMemo.context(c),"empty_checks":cache}
	c.state.figure(2).pos=Vector2(14,10)
	var live:=LayeredGrid.new(l,f,c.state.figures)
	live.memoize_edges=true
	live.ai_work={"remaining":100}
	BotRouteMemo.seed_empty_checks(c,f,live)
	check(live.open(n))
	check(not live.stops(n))
	check_eq(live.ai_work.get("speculative_node_hits",0),0)
	c.ai_route_hints={}


func test_planner_geometry_reused_only_for_identical_board() -> void:
	var c:=_planning_fixture()
	var store:=BotPlanningGeometry.new()
	var a:=BattleSnapshotParts.board_data(c.state.board)
	var first:=store.board_for(a)
	check(first!=c.state.board)
	var layout:=first.floor_geometry()
	var node:=layout.node("street",Vector2(3,5))
	layout.walk_neighbors(node)
	var second:=store.board_for(BattleSnapshotParts.board_data(c.state.board))
	check_eq(second,first)
	check_eq(second.floor_geometry(),layout)
	check_eq(store.hits,1)
	check_eq(store.rebuilds,1)
	c.state.figure(2).pos=Vector2(10,5)
	check_eq(store.board_for(BattleSnapshotParts.board_data(c.state.board)),first)
	c.state.board.set_boundaries([{"a":Vector2(8,0),"b":Vector2(8,16),"movement":true}])
	var revised:=store.board_for(BattleSnapshotParts.board_data(c.state.board))
	check(revised!=first)
	check_eq(store.rebuilds,2)
	check_eq(revised.boundaries,c.state.board.boundaries)
	check(first.boundaries.is_empty())


func test_reused_worker_geometry_does_not_retain_old_figures() -> void:
	var c:=_planning_fixture()
	var store:=BotPlanningGeometry.new()
	var original:=BattleSnapshot.capture(c)
	var one:=BotLookaheadJob.new()
	one.geometry=store
	one.snapshot=BattleSnapshot.capture(c,{},false)
	one.db=c.state.creature_db
	one.figure_id=1
	one.run()
	check_eq(BattleSnapshot.capture(c),original)
	c.state.figure(2).pos=Vector2(10,6)
	var two:=BotLookaheadJob.new()
	two.geometry=store
	two.snapshot=BattleSnapshot.capture(c,{},false)
	two.db=c.state.creature_db
	two.figure_id=1
	two.run()
	check_eq(store.hits,1)
	check(not two.result.is_empty())
	if not two.result.is_empty():
		check_eq(two.result["context"],BotRouteMemo.context(c))
		check(two.result["context"]!=one.result.get("context",{}))


func test_persistent_geometry_delta_exports_only_new_work() -> void:
	var c:=_planning_fixture()
	var store:=BotPlanningGeometry.new()
	var l:=store.board_for(BattleSnapshotParts.board_data(c.state.board)).floor_geometry()
	var first:=l.node("street",Vector2(3,5))
	var second:=l.node("street",Vector2(11,5))
	var neighbors:=l.walk_neighbors(first)
	var packet:=store.export_delta()
	check(not packet["walking"].is_empty())
	check(BattleSnapshot.plain(packet))
	var again:=store.export_delta()
	for kind in ["edges","standing","midpoints","walking","fields"]:
		check(again[kind].is_empty(),"unchanged cache should not be retransmitted")
	l.walk_neighbors(second)
	var delta:=store.export_delta()
	check(delta["walking"].has(second))
	check(not delta["walking"].has(first))
	var live:=c.state.board.floor_geometry()
	# Simulate dropping the initial prediction. Missing geometry is rebuilt.
	live.import_coarse_cache(delta)
	check_eq(live.walk_neighbors(first),neighbors)
	check_eq(live.walk_neighbors(second),l.walk_neighbors(second))
	c.state.board.set_boundaries([{"a":Vector2(8,0),"b":Vector2(8,16),"movement":true}])
	var revised:=store.board_for(BattleSnapshotParts.board_data(c.state.board)).floor_geometry()
	revised.walk_neighbors(first)
	check(store.export_delta()["walking"].has(first),"changed board restarts export cursor")


func test_speculative_flight_clearance_rejects_changed_occupants() -> void:
	var c:=_planning_fixture()
	var f:=c.state.figure(1)
	var l:=c.state.board.floor_geometry()
	var start:=l.node(f.surface_id,f.pos)
	# Seed a value-only trajectory result; the same context is required
	# even for cached unsuccessful trajectories.
	var n:=l.node("street",Vector2(4.5,5))
	var trajectory:=PackedVector3Array([l.world(start),l.world(n)])
	var grid:=LayeredGrid.new(l,f,c.state.figures)
	grid.flight_origin=start
	grid.flight_checks[n]=trajectory
	check_eq(grid.flight_checks[n],trajectory)
	var context:=BotRouteMemo.context(c)
	c.ai_route_hints={"figure":f.id,"context":context,"flight":{"start":start,"checks":grid.flight_checks}}
	c.state.figure(2).pos=Vector2(4.5,5)
	var changed:=LayeredGrid.new(l,f,c.state.figures)
	BotRouteMemo.seed_flight(c,f,changed)
	check(changed.flight_checks.is_empty())
	check(not changed.open(n))
	c.ai_route_hints={}
