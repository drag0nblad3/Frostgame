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
				var found:=false
				for edge in grid.neighbors(next):
					if edge["to"]!=target:
						continue
					cost+=float(edge["cost"])
					next=target
					path.append(next)
					found=true
					break
				if not found:
					break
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
