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
		if delta.z==0 and maxi(absi(delta.x),absi(delta.y))==1 and not grid.layout.links.has(n):
			for i in range(1,STRIDE):
				if grid.stops(next) or grid.layout.links.has(next) or is_finite(float(evaluate.call(next))):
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
