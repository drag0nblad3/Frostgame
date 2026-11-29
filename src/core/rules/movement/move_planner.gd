class_name MovePlanner
extends RefCounted
## Dijkstra over the MoveGrid: everywhere a figure can get to with `allowance`
## inches of movement, and distance fields for the bot.
# Bound total distance-field entries as finer lattice density increases.
const FIELD_CACHE_LIMIT:=16
static var field_builds:=0

static func reach(grid: MoveGrid, from: Vector2, allowance: float) -> MoveReach:
	var r := MoveReach.new()
	r.start = from
	var heap := MinHeap.new()
	var linked := BoardTopology.linked(grid.board)
	var base := Vector2i(floori(from.x / MoveGrid.STEP), floori(from.y / MoveGrid.STEP))
	for dx in range(-1, 3):
		for dy in range(-1, 3):
			var n := base + Vector2i(dx, dy)
			if not grid.open(n):
				continue
			var p := MoveGrid.to_pos(n)
			var c := grid.segment_cost(from, p)
			if c <= allowance and c < r.cost.get(n, INF):
				r.cost[n] = c
				r.prev[n] = null
				heap.push(c, n)
	RouteSearch.expand(grid,null,heap,r.cost,r.prev,allowance,true,null,true,1 if linked else 0)
	for node: Vector2i in r.nodes():
		if BattleBoundary.blocks_end(grid.board.boundaries,MoveGrid.to_pos(node)):
			r.cost.erase(node)
	return r


## Movement distance from `target` to every node, ignoring figures. Nodes
## inside blocking terrain next to the target still get seeded so a figure
## standing against a wall has a field.
static func distance_field(board: Board, target: Vector2) -> Dictionary:
	var base := node_at(target)
	# Fractional targets sharing a lattice cell can have distinct seed costs.
	var key:=target
	if board.field_cache.has(key):
		return _cached_field(board,key)
	var grid := MoveGrid.new(board)
	var field := {}
	var heap := MinHeap.new()
	var linked := BoardTopology.linked(board)
	# A free target seeds its own tile. Only inaccessible objectives
	# (guardian columns, for example) need nearby edge seeds.
	if grid.open(base):
		field[base] = target.distance_to(MoveGrid.to_pos(base))
		heap.push(field[base], base)
	else:
		var radius:=ceili(1.0/MoveGrid.STEP)
		for dx in range(-radius,radius+1):
			for dy in range(-radius,radius+1):
				var n := base + Vector2i(dx, dy)
				if grid.open(n):
					var c := target.distance_to(MoveGrid.to_pos(n))
					field[n] = c
					heap.push(c, n)
	RouteSearch.expand(grid,null,heap,field,{},INF,false,null,false,2 if linked else 0)
	_store_field(board,key,field)
	return field


## Dictionary insertion order gives an LRU without another ownership cache.
static func _cached_field(board: Board,key: Variant) -> Dictionary:
	var field: Dictionary=board.field_cache[key]
	board.field_cache.erase(key)
	board.field_cache[key]=field
	return field


static func _store_field(board: Board,key: Variant,field: Dictionary) -> void:
	board.field_cache.erase(key)
	while board.field_cache.size()>=FIELD_CACHE_LIMIT:
		board.field_cache.erase(board.field_cache.keys()[0])
	board.field_cache[key]=field
	field_builds+=1


## Nearest grid node to a point.
static func node_at(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x / MoveGrid.STEP), roundi(p.y / MoveGrid.STEP))



## Multi-source exit field avoids getting trapped against a wall near the table edge.
static func exit_field(s: GameState,side: int=-1) -> Dictionary:
	var grid := MoveGrid.new(s.board)
	var seeds: Array[Vector2i]=[]
	# Enumerate the base-radius perimeter strip, not the entire board.
	# Preserve x-major seed order so equal-cost routes remain deterministic.
	for x in grid.cols:
		var edge_x:=minf(x*MoveGrid.STEP,s.board.size.x-x*MoveGrid.STEP)<=Figure.BASE_RADIUS+0.01
		var ys: Array[int]=[]
		if edge_x:
			for y in grid.rows:
				ys.append(y)
		else:
			var width:=ceili((Figure.BASE_RADIUS+0.01)/MoveGrid.STEP)
			for offset in range(width+1):
				for y in [offset,grid.rows-1-offset]:
					if y>=0 and y<grid.rows and not ys.has(y):
						ys.append(y)
			ys.sort()
		for y in ys:
			var node:=Vector2i(x,y)
			var at:=MoveGrid.to_pos(node)
			if TreasureRules.edge_distance(s.board,at)<=Figure.BASE_RADIUS+0.01 and ScenarioObjectives.exit_allowed(s,at,side) and grid.open(node):
				seeds.append(node)
	# Exit permissions can change without any terrain mutation (e.g. tethers).
	# Key by actual legal seeds, not just the scenario name.
	var key:="exit:"+str(seeds)
	if s.board.field_cache.has(key):
		return _cached_field(s.board,key)
	var heap:=MinHeap.new()
	var field: Dictionary={}
	for node in seeds:
		field[node]=0.0
		heap.push(0.0,node)
	RouteSearch.expand(grid,null,heap,field,{},INF,false,null,false,0,true)
	_store_field(s.board,key,field)
	return field


## Low gravity allows a single straight route rather than cornering.
static func straight_reach(grid: MoveGrid,from: Vector2,allowance: float) -> MoveReach:
	var r := MoveReach.new()
	r.start=from
	var base := node_at(from)
	var radius := ceili(allowance/MoveGrid.STEP)
	for dx in range(-radius,radius+1):
		for dy in range(-radius,radius+1):
			var n := base+Vector2i(dx,dy)
			var at := MoveGrid.to_pos(n)
			var cost := from.distance_to(at)
			if cost>allowance+0.001 or not grid.open(n):
				continue
			var clear := true
			var steps := maxi(1,ceili(cost/0.25))
			var last := from
			for i in range(1,steps+1):
				var p := from.lerp(at,float(i)/steps)
				if not is_finite(grid.segment_cost(last,p)):
					clear=false
					break
				for other in grid.others:
					if absf(other.elevation-grid.board.height_at(p))>=0.5:
						continue
					var d := other.pos.distance_to(p)
					if d<Contact.OVERLAP or (i<steps and grid.mover!=null and other.side!=grid.mover.side and d<Contact.CONTACT and other.pos.distance_to(at)>Contact.CONTACT):
						clear=false
						break
				if not clear:
					break
				last=p
			if clear:
				r.cost[n]=cost
				r.prev[n]=null
	return r
