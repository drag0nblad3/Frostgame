class_name LayeredGrid
extends RefCounted
## Explicit floor graph, with shared contact and movement restrictions.
var layout: FloorLayout
var mover: Figure
var _single_contact:=false
var others: Array[Figure] = []
var null_boundary := false
var null_board: Board
static var evaluations:=0
static var edge_evaluations:=0
## Do not race live simulation counters from an independent planner.
var count_evaluations:=true
var _open_cache := {}
## Enabled only for compound preview searches over an unchanged battle state.
var memoize_edges:=false
var _edge_cache: Dictionary={}
var _stop_cache: Dictionary={}
## Empty-neighborhood checks from a joined, isolated prediction. The
## live grid consults these lazily; no broad main-thread cache merge.
var speculative_empty: Dictionary={}
## Flight trajectories are keyed by exact destination and origin. A
## prediction may record failed clearances as well as successful ones.
var flight_origin: Vector3i
var flight_checks: Dictionary={}
var record_flight_checks:=false
## Exact fall destinations, including blocked first supports, for this
## unchanged compound movement query only.
var landing_cache: Dictionary={}
## Contact neighborhoods are fixed over a single movement query.
var _nearby: Dictionary={}
const NO_FIGURES: Array[Figure]=[]
var running := false:
	set(value):
		if running!=value:
			_open_cache.clear()
			_edge_cache.clear()
			_stop_cache.clear()
			landing_cache.clear()
			speculative_empty={}
			flight_checks={}
		running=value
var board: Board
var _shared_costs:=false
## A reverse distance field must follow incoming one-way connections.
var reverse_links: Dictionary={}
var reversed:=false
## AI avoids lethal scenario paths without preventing player declarations.
var avoid_lethal:=false
## Shared only by explicitly budgeted AI searches, never exact local reach.
var ai_work: Dictionary={}
## Only an isolated prediction installs this callback. Live planning retains
## its deterministic work budget and exact player searches ignore it.
var cancel_ai: Callable=Callable()

func spend_ai_work(units: int=1) -> bool:
	if cancel_ai.is_valid() and bool(cancel_ai.call()):
		return false
	if ai_work.is_empty():
		return true
	if int(ai_work["remaining"])<units:
		return false
	ai_work["remaining"]=int(ai_work["remaining"])-units
	return true


func reverse_connections() -> void:
	reversed=true
	_edge_cache.clear()
	reverse_links.clear()
	for from: Vector3i in layout.links:
		for edge: Dictionary in layout.links[from]:
			var to: Vector3i=edge["to"]
			if not reverse_links.has(to):
				reverse_links[to]=[]
			reverse_links[to].append({"to":from,"cost":edge["cost"],"kind":edge["kind"]})


func _init(floors: FloorLayout,f: Figure = null,figures: Array[Figure] = []) -> void:
	layout=floors
	mover=f
	_single_contact=PerilousTactics.active(f)
	if f!=null and f.battle_ref!=null:
		var s: GameState = f.battle_ref.get_ref()
		if s!=null:
			board=s.board
			_shared_costs=layout==board.floor_geometry()
		if s!=null and s.board.floor_layout.has("null_regions"):
			null_board=s.board
			null_boundary=not ScenarioNull.field_at(null_board,f.pos) and (not f.spell_effects.is_empty() or f.elemental_shield>0 or f.controller_id>=0 or f.familiar)
	for other in figures:
		if other!=f and other.in_play() and (f==null or f.ring_side==other.ring_side):
			others.append(other)
			var origin:=MovePlanner.node_at(other.pos)
			var radius:=ceili(Contact.CONTACT/MoveGrid.STEP)+1
			for x in range(-radius,radius+1):
				for y in range(-radius,radius+1):
					var n:=origin+Vector2i(x,y)
					if MoveGrid.to_pos(n).distance_to(other.pos)>Contact.CONTACT+0.001:
						continue
					if not _nearby.has(n):
						_nearby[n]=[]
					_nearby[n].append(other)


func open(n: Vector3i) -> bool:
	if not _open_cache.has(n):
		var saved: Dictionary=speculative_empty.get("open",{})
		if saved.has(n) and not _nearby.has(Vector2i(n.x,n.y)):
			_open_cache[n]=saved[n]
			_speculative_check()
		else:
			_open_cache[n]=_compute_open(n)
	return _open_cache[n]


func _compute_open(n: Vector3i) -> bool:
	if count_evaluations:
		evaluations+=1
	if not layout.standable(n):
		return false
	var at := layout.world(n)
	var point:=layout.point(n)
	if board!=null and (board.over_void(point,Figure.BASE_RADIUS) or BattleBoundary.blocks_position(board.boundaries,point,mover) or TerrainMagic.ward_blocks(board,mover,point,at.y)):
		return false
	if board!=null and board.has_water and Swimming.avoids_deep(board,mover,point,at.y):
		return false
	var contacts:=0
	for other: Figure in (others if board!=null and BoardTopology.linked(board) else _nearby.get(Vector2i(n.x,n.y),NO_FIGURES)):
		if MovementContact.blocks(mover,other,others,point,at.y,running,layout.surface_id(n)):
			return false
		if _single_contact and other.side!=mover.side and not other.spell_effects.has("plane_walk") and Contact.touches_position(other,point,at.y,layout.surface_id(n)) and not RuleHooks.any("movement_contact_exempt",[mover,other]):
			contacts+=1
			if contacts>1:
				return false
	return true


func stops(n: Vector3i) -> bool:
	if not memoize_edges:
		return _compute_stops(n)
	if not _stop_cache.has(n):
		var saved: Dictionary=speculative_empty.get("stops",{})
		if saved.has(n) and not _nearby.has(Vector2i(n.x,n.y)):
			_stop_cache[n]=saved[n]
			_speculative_check()
		else:
			_stop_cache[n]=_compute_stops(n)
	return bool(_stop_cache[n])


func _compute_stops(n: Vector3i) -> bool:
	if mover==null:
		return false
	if null_boundary and ScenarioNull.field_at(null_board,layout.point(n)):
		return true
	if mover.side>=0 and not IllusionRules.phantom(mover):
		var column:=ScenarioColumns.contact(board,layout.point(n),layout.height(n))
		if column!=null and column!=ScenarioColumns.contact(board,mover.pos,mover.elevation):
			return true
	for other: Figure in (others if board!=null and BoardTopology.linked(board) else _nearby.get(Vector2i(n.x,n.y),NO_FIGURES)):
		if other.side!=mover.side and Contact.touches_position(other,layout.point(n),layout.height(n),layout.surface_id(n)) and not RuleHooks.any("movement_contact_exempt",[mover,other]):
			return true
	return false


func neighbors(n: Vector3i) -> Array[Dictionary]:
	if not memoize_edges:
		return _compute_neighbors(n)
	if not _edge_cache.has(n):
		_edge_cache[n]=_compute_neighbors(n)
	return _edge_cache[n]


func _compute_neighbors(n: Vector3i) -> Array[Dictionary]:
	if count_evaluations:
		edge_evaluations+=1
	var out: Array[Dictionary] = []
	if not open(n):
		return out
	var start := layout.world(n)
	var mode:=_cost_mode()
	for next in layout.walk_neighbors(n):
		if not open(next):
			continue
		var cost:=_walk_cost(n,next,start,mode)
		if is_finite(cost):
			out.append({"to":next,"cost":cost})
	for edge: Dictionary in (reverse_links if reversed else layout.links).get(n,[]):
		var next: Vector3i = edge["to"]
		if not open(next) or not (segment_allowed(layout.world(next),start) if reversed else segment_allowed(start,layout.world(next))) or (running and not run_segment_clear(start,layout.world(next))):
			continue
		if not layout.magic_solids.is_empty():
			var finish:=layout.world(next)
			var clear:=true
			var steps:=maxi(1,ceili(start.distance_to(finish)*10.0))
			for i in range(1,steps):
				if not layout.clearance(start.lerp(finish,float(i)/steps),Figure.BASE_RADIUS,1.6):
					clear=false
					break
			if not clear:
				continue
		var cost: float = edge["cost"]
		if edge["kind"]=="climb" and mover!=null and (running or mover.def.traits.has("expert_climber") or (mover.levitates() or mover.def.traits.has("flying"))):
			cost=layout.point(n).distance_to(layout.point(next))+ceilf(absf(layout.height(n)-layout.height(next)))
		if board!=null and board.low_gravity:
			cost=maxf(MoveGrid.STEP,layout.point(n).distance_to(layout.point(next)))
		out.append({"to":next,"cost":cost})
	if board!=null and BoardTopology.linked(board):
		for next in BoardTopology.floor_destinations(board,layout,n,reversed):
			if open(next):
				out.append({"to":next,"cost":Figure.BASE_RADIUS})
	return out


## Validate one ordinary fine edge without enumerating every outgoing edge.
## Used by intermediate routes only between adjacent nodes on one support.
func walk_edge_cost(n: Vector3i,next: Vector3i) -> float:
	if not open(n) or not layout.walk_neighbors(n).has(next) or not open(next):
		return INF
	return _walk_cost(n,next,layout.world(n),_cost_mode())


func _walk_cost(n: Vector3i,next: Vector3i,start: Vector3,mode: int) -> float:
	var finish:=layout.world(next)
	if not segment_allowed(start,finish) or (running and not run_segment_clear(start,finish)):
		return INF
	if board!=null and not board.void_regions.is_empty() and RedKingBridge.crosses_void(board,layout.point(n),layout.point(next)):
		return INF
	return _terrain_cost(n,next,start,finish,mode)


## Cache only terrain costs. Dynamic occupation and scenario restrictions
## remain in open(), stops(), segment_allowed() and run_segment_clear().
func _cost_mode() -> int:
	return int(running or (mover!=null and (mover.levitates() or mover.def.traits.has("flying"))))+2*int(mover!=null and mover.def.traits.has("expert_climber"))+4*int(Swimming.immune(mover))+8*int(board!=null and board.low_gravity)


func _terrain_cost(n: Vector3i,next: Vector3i,start: Vector3,finish: Vector3,mode: int=-1) -> float:
	if mode<0:
		mode=_cost_mode()
	var key:=Vector4i(n.x,n.y,n.z,MoveGrid.NEIGHBORS.find(Vector2i(next.x-n.x,next.y-n.y)))
	var cache: Dictionary={}
	if _shared_costs:
		if not board.floor_step_costs.has(mode):
			board.floor_step_costs[mode]={}
		cache=board.floor_step_costs[mode]
		if cache.has(key):
			return float(cache[key])
	var middle_point:=start.lerp(finish,0.5)
	var support:=layout.surfaces[n.z]
	if not support.profiles.is_empty():
		middle_point.y=support.height_at(Vector2(middle_point.x,middle_point.z))
	var mult := layout.surfaces[n.z].rough
	if board!=null:
		var middle:=start.lerp(finish,0.5)
		mult=maxf(mult,TerrainMagic.floor_multiplier(board,Vector2(middle.x,middle.z),middle.y,mover))
	if board!=null and board.has_water and not Swimming.immune(mover) and Swimming.depth(board,Vector2(middle_point.x,middle_point.z),middle_point.y)>0:
		mult=maxf(mult,2.0)
	if running or (mover!=null and (mover.levitates() or mover.def.traits.has("flying"))):
		mult=1.0
	var cost:=start.distance_to(finish)*mult
	if not support.profiles.is_empty():
		cost=TerrainTravel.cost(board,layout.point(n),layout.point(next),mover,running,support)
	if board!=null and board.low_gravity:
		cost=layout.point(n).distance_to(layout.point(next))
	if _shared_costs:
		cache[key]=cost
	return cost


func segment_allowed(a: Vector3,b: Vector3) -> bool:
	if board==null:
		return true
	var from:=Vector2(a.x,a.z)
	var to:=Vector2(b.x,b.z)
	if avoid_lethal and mover!=null and mover.battle_ref!=null:
		var s: GameState=mover.battle_ref.get_ref()
		if s!=null and (RedKingVeil.lethal(s,from,to) or (RedKingHerded.active(s) and minf(from.y,to.y)<=float(s.scenario_data.get("herd_veil",0.0))+Figure.BASE_RADIUS)):
			return false
	if board.has_water:
		var mid:=a.lerp(b,0.5)
		if Swimming.avoids_deep(board,mover,Vector2(mid.x,mid.z),mid.y):
			return false
	return not BattleBoundary.blocks_segment(board.boundaries,from,to,"movement",mover)


func run_segment_clear(a: Vector3,b: Vector3) -> bool:
	return MovementContact.run_clear(mover,others,Vector2(a.x,a.z),Vector2(b.x,b.z),(a.y+b.y)*0.5)


## No dynamic figure was consulted for these nodes in the old grid.
## Do not export linked maps (which scan all occupants) or lantern-sensitive
## demons/undead, whose ward checks depend on remote figures.
func export_empty_checks() -> Dictionary:
	if board==null or BoardTopology.linked(board) or mover==null or mover.is_demon() or mover.is_undead() or running or avoid_lethal:
		return {}
	var out: Dictionary={"open":{},"stops":{}}
	for kind in ["open","stops"]:
		var source:=_open_cache if kind=="open" else _stop_cache
		for n: Vector3i in source:
			if not _nearby.has(Vector2i(n.x,n.y)):
				out[kind][n]=source[n]
				if out[kind].size()>=4096:
					break
	return out


func _speculative_check() -> void:
	if not ai_work.is_empty():
		ai_work["speculative_node_hits"]=int(ai_work.get("speculative_node_hits",0))+1
