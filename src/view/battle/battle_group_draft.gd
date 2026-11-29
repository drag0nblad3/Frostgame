class_name BattleGroupDraft
extends RefCounted
## Tentative group destinations, never an activation or a movement declaration.
## Each member's actual movement envelope is queried only when activated.
var destinations: Dictionary={}
var member:=-1
var stamp: Array=[]


static func available(bi: BattleInput) -> bool:
	var c:=bi.c
	return c.state.group.movement_pass() and c.state.active()==null and not c.awaiting_reaction() and not c.activatable().is_empty()


func sync(s: GameState) -> void:
	var next: Array=[s.turn,s.phase,s.group.side,s.group.members.duplicate()] if s.group.movement_pass() else []
	if stamp!=next:
		destinations.clear()
		member=-1
		stamp=next
	for id in destinations.keys():
		if not s.group.pending.has(id) or s.figure(id)==null or not s.figure(id).in_play():
			destinations.erase(id)


func open(bi: BattleInput) -> void:
	if not available(bi):
		return
	sync(bi.c.state)
	member=bi.c.activatable()[0].id
	bi.mode="group_draft"
	show(bi)


func cycle(bi: BattleInput) -> void:
	var candidates:=bi.c.activatable()
	for i in candidates.size():
		if candidates[i].id==member:
			member=candidates[(i+1)%candidates.size()].id
			show(bi)
			return


func show(bi: BattleInput) -> void:
	var f:=bi.c.state.figure(member)
	if f==null:
		return
	bi.available.assign(["group_draft_next","group_draft_clear","group_draft_done"])
	var points:=PackedVector3Array()
	for id in destinations:
		var p: Dictionary=destinations[id]
		if FloorViewFilter.matches(bi.floor_id,str(p["surface"])):
			points.append(p["world"])
	bi.markers.show_world_points(points,Color("f6d487"),0.65)
	if FloorViewFilter.matches(bi.floor_id,f.surface_id):
		bi.markers.show_world_points(PackedVector3Array([BattleSpace.center(f)]),Color("8bd7f5"),0.85,true)
	bi.hud.set_active_summary(f)
	bi.hud.set_actions(bi.available,bi.mode,"GROUP PLAN · %s · %d/%d destinations\nTap a destination for this member; choose Next member to continue. Gold rings are intentions, not validated routes."%[f.label(),destinations.size(),bi.c.activatable().size()])


func assign_point(bi: BattleInput,id: int,at: Vector2,surface: String="") -> bool:
	if not available(bi):
		return false
	var f:=bi.c.state.figure(id)
	if f==null or not bi.c.activatable().has(f):
		return false
	var s:=bi.c.state
	var node: Variant=MovePlanner.node_at(at)
	var world:=Vector3(at.x,s.board.height_at(at),at.y)
	if bi.is_layered():
		var layout:=s.board.floor_geometry()
		node=layout.node(surface,at)
		if node.z<0 or not layout.standable(node):
			return false
		world=layout.world(node)
	else:
		at=MoveGrid.to_pos(node)
		if not s.board.can_stand(at,Figure.BASE_RADIUS):
			return false
		world=Vector3(at.x,s.board.height_at(at),at.y)
	destinations[id]={"world":world,"surface":surface if bi.is_layered() else ""}
	return true


func tap(bi: BattleInput,screen: Vector2) -> void:
	var f:=bi.c.state.figure(member)
	if f==null:
		return
	var at: Variant=null
	var surface_id:=""
	if bi.is_layered():
		surface_id=bi.floor_id if not bi.floor_id.is_empty() else f.surface_id
		var layout:=bi.c.state.board.floor_geometry()
		var i:=layout.index_of(surface_id)
		if i<0 or surface_id.begins_with("climb:"):
			return
		var surface:=layout.surfaces[i]
		if not surface.profiles.is_empty():
			at=SurfacePicker.pick(bi.c.state.board,bi.camera.project_ray_origin(screen),bi.camera.project_ray_normal(screen),true)
		else:
			var run:=surface.rect.size.y if surface.axis_y else surface.rect.size.x
			var slope:=(surface.end_level-surface.level)/maxf(run,0.001)
			var normal:=Vector3(0,1,-slope) if surface.axis_y else Vector3(-slope,1,0)
			var plane:=Plane(normal.normalized(),TableSpace.to_world(surface.rect.position,surface.level))
			var hit: Variant=plane.intersects_ray(bi.camera.project_ray_origin(screen),bi.camera.project_ray_normal(screen))
			if hit!=null:
				at=TableSpace.to_table(hit)
	else:
		at=bi._surface_at(screen)
	if at!=null and assign_point(bi,member,at,surface_id):
		show(bi)


func next_member(bi: BattleInput) -> int:
	for f in bi.c.activatable():
		if destinations.has(f.id):
			return f.id
	return -1


## Consume only the intent, not an action. A changed or unreachable position
## is deliberately not replaced with an unapproved destination.
func apply(bi: BattleInput) -> void:
	var f:=bi.c.state.active()
	if f==null or not destinations.has(f.id) or not bi.available.has("move"):
		return
	var p: Dictionary=destinations[f.id]
	destinations.erase(f.id)
	if bi.mode!="move" or bi.movement==null:
		bi.mode="move"
		bi.preview()
	var node: Variant=resolve_node(bi,p)
	if node==null:
		bi.hud.notify("Group destination changed, hidden or unreachable. Choose movement manually.")
		return
	bi.move_plan.choose_node(bi,node)


static func resolve_node(bi: BattleInput,p: Dictionary) -> Variant:
	if bi.movement==null or p.is_empty():
		return null
	var at: Vector3=p["world"]
	var node: Variant=MovePlanner.node_at(Vector2(at.x,at.z))
	if bi.is_layered():
		node=bi.movement.layout.node(str(p["surface"]),Vector2(at.x,at.z))
	if not bi.movement.cost.has(node) or not bi.movement.world(node).is_equal_approx(at) or not FloorViewFilter.matches(bi.floor_id,str(p["surface"])):
		return null
	return node
