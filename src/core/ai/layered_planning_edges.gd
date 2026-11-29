class_name LayeredPlanningEdges
extends RefCounted
## Intermediate 3/4-inch planning edges. A macro edge is only a sequence
## of actual fine-grid edges, never a new movement permission.
const STRIDE:=3


static func neighbors(grid: LayeredGrid,n: Vector3i,evaluate: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary]=[]
	for first in grid.neighbors(n):
		var next: Vector3i=first["to"]
		var delta:=next-n
		var path: Array[Vector3i]=[next]
		var cost:=float(first["cost"])
		# Authored connections (including directed portals and climbs) are
		# individual edges, not something to skip over with a macro step.
		if delta.z==0 and maxi(absi(delta.x),absi(delta.y))==1 and not _junction(grid,n):
			for i in range(1,STRIDE):
				if grid.stops(next) or _junction(grid,next) or is_finite(float(evaluate.call(next))):
					break
				var target:=next+delta
				var step:=grid.walk_edge_cost(next,target)
				if not is_finite(step):
					break
				cost+=step
				next=target
				path.append(next)
		out.append({"to":next,"cost":cost,"steps":path})
	return out



## Stop at portal source nodes so a coarse route cannot skip an available
## wrapped/directed crossing. Actual transfer edges remain indivisible.
static func _junction(grid: LayeredGrid,n: Vector3i) -> bool:
	if grid.layout.links.has(n):
		return true
	if grid.board==null or not BoardTopology.linked(grid.board):
		return false
	return not BoardTopology.destinations(grid.board,Vector2i(n.x,n.y)).is_empty()


## Wrapped boards admit a shorter horizontal route. Arbitrary directed
## transfers have no Euclidean lower bound; use zero rather than reject
## legal shortcuts. This is guidance only, not movement validation.
static func distance(board: Board,a: Vector2,b: Vector2) -> float:
	var delta: Vector2=(a-b).abs()
	if board==null:
		return delta.length()
	if not board.edge_links.is_empty():
		return 0.0
	if board.wrap_long_edges:
		delta.x=minf(delta.x,maxf(0.0,board.size.x-delta.x))
	if board.wrap_short_edges:
		delta.y=minf(delta.y,maxf(0.0,board.size.y-delta.y))
	return delta.length()



## A bounded, sparse field for specialized AI policies that compare several
## objective types. It is always advisory: never used as local legal reach.
static func field(grid: LayeredGrid,start: Vector3i,allowance: float,leave_contact: bool,budget: int,evaluate: Callable) -> LayeredReach:
	var r:=LayeredReach.new()
	r.start=start
	r.truncated=true
	if not grid.open(start):
		return r
	grid.memoize_edges=true
	r.cost[start]=0.0
	var heap:=MinHeap.new()
	heap.push(0.0,start)
	var expanded:=0
	while not heap.is_empty() and expanded<budget:
		var item:=heap.pop()
		var n: Vector3i=item[1]
		var paid: float=item[0]
		if paid>float(r.cost[n]):
			continue
		if not grid.spend_ai_work():
			break
		expanded+=1
		if grid.stops(n) and not (leave_contact and n==start):
			continue
		for edge in neighbors(grid,n,evaluate):
			var next: Vector3i=edge["to"]
			var total:=paid+float(edge["cost"])
			if total>allowance+0.001 or total>=float(r.cost.get(next,INF)):
				continue
			r.cost[next]=total
			r.prev[next]=n
			r.planning_segments[next]=edge["steps"]
			heap.push(total,next)
	if grid.board!=null:
		for n: Vector3i in r.cost.keys():
			if n!=start and BattleBoundary.blocks_end(grid.board.boundaries,grid.layout.point(n)):
				r.cost.erase(n)
	return r


## Advisory directional portal guide. Account for up to three directed
## transfers before the exact search; never use this as an exact lower bound.
static func portal_guide(board: Board,target: Vector2) -> Callable:
	if board==null or board.edge_links.is_empty():
		return func(at: Vector2) -> float:return distance(board,at,target)
	var links:=board.edge_links
	var suffix: Array[float]=[]
	for link in links:
		suffix.append(Vector2(link["to"]).distance_to(target))
	for pass_index in 2:
		var prior:=suffix.duplicate()
		for i in links.size():
			var arrival:=Vector2(links[i]["to"])
			for j in links.size():
				if j==i:
					continue
				suffix[i]=minf(suffix[i],_source_distance(arrival,links[j])+Figure.BASE_RADIUS+prior[j])
	return func(at: Vector2) -> float:
		var best:=at.distance_to(target)
		for i in links.size():
			best=minf(best,_source_distance(at,links[i])+Figure.BASE_RADIUS+suffix[i])
		return best


static func _source_distance(at: Vector2,link: Dictionary) -> float:
	var x:=clampf(at.x,float(link["min_x"]),float(link["max_x"])-MoveGrid.STEP)
	return at.distance_to(Vector2(x,float(link["y"])))
