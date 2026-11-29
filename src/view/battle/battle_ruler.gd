class_name BattleRuler
extends RefCounted
## Free tabletop measurement; no movement, action, target or RNG state changes.
var start: Variant=null
var finish: Variant=null


func reset() -> void:
	start=null
	finish=null


static func describe(a: Vector3,b: Vector3) -> String:
	var horizontal:=Vector2(a.x,a.z).distance_to(Vector2(b.x,b.z))
	return "Straight %.2f″ · Horizontal %.2f″ · Rise %+.2f″\nGeometric distance, not movement cost or legal weapon range."%[a.distance_to(b),horizontal,b.y-a.y]


func show(bi: BattleInput) -> void:
	bi.markers.clear()
	bi.available.assign(["ruler_reset","ruler_done"])
	var hint:="RULER · Tap the first point on the battlefield."
	if start!=null:
		bi.markers.show_world_points(PackedVector3Array([start]),Color("8bd7f5"),0.55)
		hint="RULER · Tap a second point. Change floors to measure elevation."
	if finish!=null:
		bi.markers.show_world_points(PackedVector3Array([finish]),Color("f6d487"),0.55,true)
		bi.markers.show_measurement(start,finish)
		hint="RULER · "+describe(start,finish)+"\nTap another point to change the endpoint."
	bi.hud.set_actions(bi.available,bi.mode,hint)


func tap(bi: BattleInput,screen: Vector2) -> void:
	var p: Variant=pick(bi,screen)
	if p==null:
		return
	if start==null:
		start=p
	else:
		finish=p
	show(bi)


## Intersect the nearest exposed walkable support in the chosen floor view.
## Derived climbing nodes are not surfaces for a free ruler.
static func pick(bi: BattleInput,screen: Vector2) -> Variant:
	var origin:=bi.camera.project_ray_origin(screen)
	var direction:=bi.camera.project_ray_normal(screen)
	var board:=bi.c.state.board
	if not bi.is_layered():
		var at: Variant=SurfacePicker.pick(board,origin,direction)
		return TableSpace.to_world(at,board.height_at(at)) if at!=null else null
	var layout:=board.floor_geometry()
	var best: Variant=null
	var distance:=INF
	for surface in layout.surfaces:
		if surface.id.begins_with("climb:") or not FloorViewFilter.matches(bi.floor_id,surface.id):
			continue
		var hit: Variant=null
		if not surface.profiles.is_empty():
			var at: Variant=SurfacePicker.pick(board,origin,direction,true)
			if at!=null and surface.contains(at):
				hit=TableSpace.to_world(at,surface.height_at(at))
		else:
			var run:=surface.rect.size.y if surface.axis_y else surface.rect.size.x
			var slope:=(surface.end_level-surface.level)/maxf(run,0.001)
			var normal:=Vector3(0,1,-slope) if surface.axis_y else Vector3(-slope,1,0)
			var plane:=Plane(normal.normalized(),TableSpace.to_world(surface.rect.position,surface.level))
			hit=plane.intersects_ray(origin,direction)
			if hit!=null and not surface.contains(TableSpace.to_table(hit)):
				hit=null
		if hit!=null and origin.distance_to(hit)<distance:
			distance=origin.distance_to(hit)
			best=hit
	return best
