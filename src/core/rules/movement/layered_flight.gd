class_name LayeredFlight
extends RefCounted
## Core p.195: flyers ignore terrain penalties; still require clear air
## and a legal landing. Dimensional voids and boundaries remain impassable.
static func add(s: GameState,f: Figure,grid: LayeredGrid,r: LayeredReach,allowance: float,rank: Callable=Callable(),budget: int=0) -> void:
	if not f.def.traits.has("flying") or not grid.layout.standable(r.start):
		return
	var l:=grid.layout
	var a:=l.world(r.start)
	# One fixed origin, geometry and occupancy for this exact reach query.
	var ascents: Dictionary={}
	var vertical_samples: Dictionary={}
	var nodes:=BattlePlacement.nodes(s.board,f.pos,allowance,-1,3 if rank.is_valid() and budget>0 else 1)
	if rank.is_valid() and budget>0:
		# Score only intermediate-lattice destinations, preserving a few
		# fine endpoints adjacent to the selected target as a refinement.
		var shortlisted: Array[Vector3i]=[]
		var scores: Dictionary={}
		var sectors: Dictionary={}
		for n in nodes:
			if n==r.start or (posmod(n.x-r.start.x,3)!=0 or posmod(n.y-r.start.y,3)!=0):
				continue
			var b:=l.world(n)
			var cost:=a.distance_to(b)
			if cost>allowance+0.001 or cost>=float(r.cost.get(n,INF))-0.001 or not l.contains(n):
				continue
			scores[n]=float(rank.call(b))+0.02*cost
			shortlisted.append(n)
			# Keep a candidate in each octant/support. An obstacle can
			# block every top-ranked endpoint in the preferred direction.
			var angle:=Vector2(b.x-a.x,b.z-a.z).angle()
			var sector:=Vector2i(posmod(roundi(angle/(PI/4.0)),8),n.z)
			if not sectors.has(sector) or scores[n]<scores[sectors[sector]]:
				sectors[sector]=n
		shortlisted.sort_custom(func(x: Vector3i,y: Vector3i) -> bool:return scores[x]<scores[y])
		nodes=shortlisted.slice(0,maxi(1,budget/2))
		var alternatives: Array=sectors.values()
		alternatives.sort_custom(func(x: Vector3i,y: Vector3i) -> bool:return scores[x]<scores[y])
		for n: Vector3i in alternatives:
			if nodes.size()>=budget:
				break
			if not nodes.has(n):
				nodes.append(n)
		for n: Vector3i in shortlisted:
			if nodes.size()>=budget:
				break
			if not nodes.has(n):
				nodes.append(n)
		if not grid.ai_work.is_empty():
			grid.ai_work["flight_candidates"]=int(grid.ai_work.get("flight_candidates",0))+nodes.size()
	for n in nodes:
		if grid.cancel_ai.is_valid() and bool(grid.cancel_ai.call()):
			break
		if n==r.start:
			continue
		var b:=l.world(n)
		var cost:=a.distance_to(b)
		# Reject destinations already reachable for the same or lower cost
		# before dynamic occupancy, ward and boundary queries.
		if cost>allowance+0.001 or cost>=float(r.cost.get(n,INF))-0.001 or not grid.open(n) or BattleBoundary.blocks_end(s.board.boundaries,l.point(n)):
			continue
		if RedKingBridge.crosses_void(s.board,f.pos,l.point(n)) or not grid.segment_allowed(a,b) or RedKingVeil.lethal(s,f.pos,l.point(n)):
			continue
		var route: PackedVector3Array
		if grid.flight_origin==r.start and grid.flight_checks.has(n):
			route=grid.flight_checks[n]
			if not grid.ai_work.is_empty():
				grid.ai_work["speculative_flight_hits"]=int(grid.ai_work.get("speculative_flight_hits",0))+1
		else:
			route=air_route(s,f,l,a,b,ascents,vertical_samples)
			if grid.record_flight_checks:
				grid.flight_checks[n]=route
		if route.is_empty():
			continue
		if not r.prev.has(n):
			r.prev[n]=r.start
		r.cost[n]=cost
		r.air_paths[n]=route

static func air_route(s: GameState,f: Figure,l: FloorLayout,a: Vector3,b: Vector3,ascents: Dictionary={},vertical_samples: Dictionary={}) -> PackedVector3Array:
	# Ascend and descend in clear space, never through a ceiling. Charge
	# endpoint distance; the clearance altitude has no climb surcharge.
	var low:=maxf(a.y,b.y)+2.0
	for i in range(21):
		var h:=low+float(i)*0.5
		var up:=Vector3(a.x,h,a.z)
		var down:=Vector3(b.x,h,b.z)
		var key:=Vector4(a.x,a.y,a.z,h)
		if not ascents.has(key):
			ascents[key]=_clear(s,f,l,a,up,vertical_samples)
		if not bool(ascents[key]) or not _clear(s,f,l,down,b,vertical_samples):
			break
		if _clear(s,f,l,up,down):
			return PackedVector3Array([a,up,down,b])
	return PackedVector3Array()

static func _clear(s: GameState,f: Figure,l: FloorLayout,a: Vector3,b: Vector3,vertical_samples: Dictionary={}) -> bool:
	# Conservative broad phase for continuous trajectory samples. A figure
	# outside the expanded segment bounds cannot overlap any sample.
	var nearby: Array[Figure]=[]
	var margin:=Contact.OVERLAP+0.001
	var lo:=Vector3(minf(a.x,b.x)-margin,minf(a.y,b.y)-0.501,minf(a.z,b.z)-margin)
	var hi:=Vector3(maxf(a.x,b.x)+margin,maxf(a.y,b.y)+0.501,maxf(a.z,b.z)+margin)
	for other in s.figures:
		if other==f or not other.in_play() or other.ring_side!=f.ring_side:
			continue
		if other.pos.x>=lo.x and other.pos.x<=hi.x and other.elevation>=lo.y and other.elevation<=hi.y and other.pos.y>=lo.z and other.pos.y<=hi.z:
			nearby.append(other)
	var steps:=maxi(1,ceili(a.distance_to(b)*4.0))
	var vertical:=a.x==b.x and a.z==b.z
	for i in range(steps+1):
		var at:=a.lerp(b,float(i)/steps)
		var clear: bool
		# Ascents and descents retry overlapping vertical intervals at
		# several heights. Only memoize exact sample coordinates within
		# the unchanged reach query; never quantize the actual trajectory.
		if vertical and vertical_samples.has(at):
			clear=bool(vertical_samples[at])
		else:
			clear=_sample_clear(s,f,l,at,nearby)
			if vertical and vertical_samples.size()<32768:
				vertical_samples[at]=clear
		if not clear:
			return false
	return true


static func _sample_clear(s: GameState,f: Figure,l: FloorLayout,at: Vector3,nearby: Array[Figure]) -> bool:
	var p:=Vector2(at.x,at.z)
	if not l.clearance(at,Figure.BASE_RADIUS,1.6) or ScenarioNull.field_at(s.board,p) or TerrainMagic.ward_blocks(s.board,f,p,at.y):
		return false
	for other in nearby:
		if absf(other.elevation-at.y)<0.5 and other.pos.distance_to(p)<Contact.OVERLAP:
			return false
	return true
