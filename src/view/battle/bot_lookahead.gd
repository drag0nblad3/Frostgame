class_name BotLookahead
extends RefCounted
## One bounded low-priority worker. Main-thread orchestration only.
## Never joins an unfinished task at an activation boundary.
var enabled:=OS.get_processor_count()>2
var _task:=-1
var _job: BotLookaheadJob
## One geometry store, exclusively accessed by the serial prediction jobs.
var _geometry:=BotPlanningGeometry.new()
## A small completed-plan buffer; current and following predictions can
## coexist. No more than one planner task is ever running.
const READY_LIMIT:=2
var _ready: Dictionary={}
var _last_request: Array=[]
## Main-thread copy of just the dependencies needed to cancel obsolete work.
var _request_basis: Dictionary={}
var _checked_change: Array=[]
var cancelled_jobs:=0
var completed:=0
var discarded:=0
var installed:=0
var last_ms:=0.0
## Updated only after joining the prediction, never read the working store.
var geometry_hits:=0
var geometry_rebuilds:=0


func prefetch(c: GameController,human_side: int,exclude: int=-1) -> void:
	if not enabled:
		return
	_poll()
	if _task>=0:
		_cancel_if_obsolete(c,exclude)
		return
	if c.state.over or c.state.creature_db==null or c.state.board.floor_layout.is_empty() or not BattleSnapshot.can_save(c) or c.awaiting_reaction():
		return
	var f:=predict(c,human_side,exclude)
	if f==null:
		return
	var stamp: Array=[c.get_instance_id(),c.state.turn,c.state.phase,c.history.size(),c.command_history.size(),f.id]
	if stamp==_last_request:
		return
	var snapshot:=BattleSnapshot.capture(c,{},false)
	if snapshot.is_empty():
		return
	# Install hook registrations before two workers can query them.
	RuleHooks._install()
	_last_request=stamp
	_request_basis={"turn":c.state.turn,"phase":c.state.phase,"id":f.id,"pos":f.pos,"surface":f.surface_id,"side":f.side,"board":snapshot["board"].duplicate(true),"treasures":snapshot["treasures"].duplicate(true)}
	_checked_change=[c.history.size(),c.command_history.size(),exclude]
	_job=BotLookaheadJob.new()
	_job.snapshot=snapshot
	_job.geometry=_geometry
	_job.db=c.state.creature_db
	_job.figure_id=f.id
	_task=WorkerThreadPool.add_task(_job.run,false,"Frostgame route lookahead")


## Same phase, first predicted AI candidate. During human play use the
## other side's waiting figures; a phase change safely invalidates the memo.
static func predict(c: GameController,human_side: int,exclude: int=-1) -> Figure:
	var s:=c.state
	var sides: Array[int]=[s.current_side()]
	if s.phase!=Phase.CREATURE:
		for side in s.order:
			if not sides.has(side):
				sides.append(side)
	for side in sides:
		if side==human_side:
			continue
		var candidates: Array[Figure]=[]
		for f in s.waiting(side):
			if f.id!=exclude and f.id!=s.active_id and f.in_play():
				candidates.append(f)
		var chosen:=Bot.pick_from(s,candidates)
		if chosen!=null:
			return chosen
	return null


## Cancellation is conservative: changes to other figures may still leave
## useful geometry work. Do not start a second task before the first joins.
func _cancel_if_obsolete(c: GameController,exclude: int=-1) -> void:
	if _job==null or _request_basis.is_empty():
		return
	var s:=c.state
	var f:=s.figure(int(_request_basis["id"]))
	var obsolete: bool=s.over or s.turn!=_request_basis["turn"] or s.phase!=_request_basis["phase"] or f==null
	if not obsolete:
		obsolete=not f.in_play() or f.id==exclude or f.pos!=_request_basis["pos"] or f.surface_id!=_request_basis["surface"] or f.side!=_request_basis["side"]
	var change: Array=[c.history.size(),c.command_history.size(),exclude]
	if not obsolete and change!=_checked_change:
		_checked_change=change
		obsolete=BattleSnapshotParts.board_data(s.board)!=_request_basis["board"]
		if not obsolete:
			var tokens: Array=[]
			for token in s.treasures:
				tokens.append(BattleSnapshot.pack(token,BattleSnapshot.TOKEN))
			obsolete=tokens!=_request_basis["treasures"]
	if obsolete:
		_job.cancel()


func _poll() -> void:
	if _task<0 or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	geometry_hits=_geometry.hits
	geometry_rebuilds=_geometry.rebuilds
	_task=-1
	if _job.cancelled():
		cancelled_jobs+=1
	elif not _job.result.is_empty():
		var id:=int(_job.result["figure"])
		if _ready.has(id):
			discarded+=1
			_ready.erase(id)
		elif _ready.size()>=READY_LIMIT:
			_ready.erase(_ready.keys()[0])
			discarded+=1
		_ready[id]=_job.result
		completed+=1
		last_ms=_job.elapsed_ms
	_job=null
	_request_basis={}


## At the controller handoff, static cache data may survive changed figures.
## Dynamic routes require an identical context at actual movement planning.
func install(c: GameController) -> void:
	_poll()
	c.ai_route_hints={}
	if _ready.is_empty():
		return
	var board_data:=BattleSnapshotParts.board_data(c.state.board)
	var f:=c.state.active()
	if f==null:
		f=Bot._pick(c)
	for id: int in _ready.keys():
		var memo: Dictionary=_ready[id]
		if board_data!=memo["context"]["board"]:
			discarded+=1
			_ready.erase(id)
			continue
		# Import once, even if the predicted figure is not selected now.
		# This retains static work from an otherwise stale tactical plan.
		if memo.has("coarse"):
			c.state.board.floor_geometry().import_coarse_cache(memo["coarse"])
			memo.erase("coarse")
		var predicted:=c.state.figure(id)
		if f!=null and f.id==id:
			c.ai_route_hints=memo
			installed+=1
			_ready.erase(id)
		elif predicted==null or not predicted.in_play() or int(memo["context"]["state"]["turn"])!=c.state.turn or memo["context"]["state"]["phase"]!=c.state.phase:
			discarded+=1
			_ready.erase(id)


func finish() -> void:
	if _task>=0:
		_job.cancel()
		WorkerThreadPool.wait_for_task_completion(_task)
	geometry_hits=_geometry.hits
	geometry_rebuilds=_geometry.rebuilds
	_task=-1
	_job=null
	_ready={}
	_last_request=[]
	_request_basis={}
	_checked_change=[]
	_geometry=BotPlanningGeometry.new()
