class_name ExpeditionSpawn
extends RefCounted
## Deterministic nearest legal placement around a fixed encounter marker.
## A crowded marker retries further out, never stacks figures or invents support.
static func near(c: GameController,type: String,origin: Vector2,radius: float=3.0) -> Figure:
	var s:=c.state
	if s.creature_db==null or not s.creature_db.available(type):
		return null
	if not s.board.floor_layout.is_empty():
		var layout:=s.board.floor_geometry()
		var points:=BattlePlacement.nearby_floor(s,origin,s.board.height_at(origin),radius,"")
		points.sort_custom(func(a: Vector3i,b: Vector3i)->bool:
			var da:=layout.point(a).distance_squared_to(origin)
			var db:=layout.point(b).distance_squared_to(origin)
			return da<db or (is_equal_approx(da,db) and (a.z<b.z or (a.z==b.z and (a.x<b.x or (a.x==b.x and a.y<b.y))))))
		if not points.is_empty():
			return c._encounters._spawn_on_floor(type,points[0])
		return null
	var grid:=MoveGrid.new(s.board,null,s.figures)
	var center:=MovePlanner.node_at(origin)
	var steps:=ceili(radius/MoveGrid.STEP)
	var best: Variant=null
	var distance:=INF
	for x in range(-steps,steps+1):
		for y in range(-steps,steps+1):
			var n:=center+Vector2i(x,y)
			var at:=MoveGrid.to_pos(n)
			var d:=at.distance_squared_to(origin)
			if d>radius*radius or d>=distance or not grid.open(n) or not s.board.can_stand(at,Figure.BASE_RADIUS):
				continue
			best=n
			distance=d
	if best==null:
		return null
	return c._encounters._spawn_at(type,MoveGrid.to_pos(best))
