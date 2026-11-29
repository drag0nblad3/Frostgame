class_name BattleMoveShortcuts
extends RefCounted
## Local movement recommendations over the existing legal envelope, not
## additional routing searches. Never commit movement or promise a safe route.


static func visible_node(bi: BattleInput,n: Variant) -> bool:
	return float(bi.movement.cost[n])>0.001 and not bi.movement.jumps.has(n) and (not n is Vector3i or FloorViewFilter.matches(bi.floor_id,bi.movement.layout.surface_id(n)))


static func toward(bi: BattleInput,target: Vector3) -> Variant:
	var f:=bi.c.state.active()
	var score:=BattleSpace.center(f).distance_squared_to(target)
	var best: Variant=null
	var cheapest:=INF
	for n in bi.movement.cost:
		if not visible_node(bi,n):
			continue
		var d:=bi.movement.world(n).distance_squared_to(target)
		var cost:=float(bi.movement.cost[n])
		if d<score or (best!=null and is_equal_approx(d,score) and cost<cheapest):
			best=n
			score=d
			cheapest=cost
	return best


static func engagement(bi: BattleInput) -> Variant:
	var s:=bi.c.state
	var f:=s.active()
	var target: Figure=null
	var distance:=INF
	for t in s.figures:
		if t.side==f.side or t.ring_side!=f.ring_side or not t.in_play() or not IllusionRules.visible_to(s.figures,f,t) or WormRider.ignored(f,t):
			continue
		if bi.is_layered() and not BattleFloorInput.visible(bi,t.surface_id):
			continue
		var d:=BattleSpace.center(f).distance_squared_to(BattleSpace.center(t))
		if d<distance:
			distance=d
			target=t
	if target==null:
		return null
	# Prefer the least movement to actual contact with the chosen enemy.
	var best: Variant=null
	var cheapest:=INF
	for n in bi.movement.cost:
		if not visible_node(bi,n) or float(bi.movement.cost[n])>=cheapest:
			continue
		var p:=bi.movement.world(n)
		var surface:=bi.movement.layout.surface_id(n) if n is Vector3i else ""
		if Contact.touches_position(target,Vector2(p.x,p.z),p.y,surface):
			best=n
			cheapest=float(bi.movement.cost[n])
	return best if best!=null else toward(bi,BattleSpace.center(target))


static func extraction_target(bi: BattleInput) -> Variant:
	var s:=bi.c.state
	var f:=s.active()
	if f.side<0 or f.control_spell=="mind_control" or f.spell_effects.has("plane_walk") or FuryRules.target(s,f)!=null or RedKingMind.active(s) or (RedKingVeil.active(s) and f.side==1):
		return null
	var radius:=Figure.BASE_RADIUS
	var size:=s.board.size
	var start:=BattleSpace.center(f)
	var best: Variant=null
	var distance:=INF
	# Sample the authoritative boundary lattice; this is a small, bounded
	# perimeter scan, independent of the number of reachable interior nodes.
	var boundary: Array[Vector2]=[]
	for x in range(roundi(radius/MoveGrid.STEP),roundi((size.x-radius)/MoveGrid.STEP)+1):
		var px:=float(x)*MoveGrid.STEP
		boundary.append(Vector2(px,radius))
		boundary.append(Vector2(px,size.y-radius))
	for y in range(roundi(radius/MoveGrid.STEP),roundi((size.y-radius)/MoveGrid.STEP)+1):
		var py:=float(y)*MoveGrid.STEP
		boundary.append(Vector2(radius,py))
		boundary.append(Vector2(size.x-radius,py))
	for at in boundary:
		if not ScenarioObjectives.exit_allowed(s,at,f.side):
			continue
		if bi.is_layered():
			var layout:=bi.movement.layout
			for id in s.board.floor_layout.get("exit_surfaces",["street"]):
				var n:=layout.node(str(id),at)
				if n.z<0 or not LayeredLoot.is_exit(s,layout,n,f.side):
					continue
				var p:=layout.world(n)
				var d:=start.distance_squared_to(p)
				if d<distance:
					distance=d
					best=p
		elif s.board.can_stand(at,radius):
			var p:=Vector3(at.x,s.board.height_at(at),at.y)
			var d:=start.distance_squared_to(p)
			if d<distance:
				distance=d
				best=p
	return best


## A nearby terrain suggestion, explicitly not a directional cover modifier.
static func cover(bi: BattleInput) -> Variant:
	var s:=bi.c.state
	var f:=s.active()
	var pieces: Array[TerrainPiece]=[]
	for p in s.board.pieces:
		if p.kind.cover!=TerrainKind.Cover.NONE and Geom.point_rect_distance(f.pos,p.rect)<=MoveRules.allowance(f)+LineOfSight.COVER_REACH:
			pieces.append(p)
	if pieces.is_empty():
		return null
	var best: Variant=null
	var value:=0.0
	for n in bi.movement.cost:
		if not visible_node(bi,n):
			continue
		var point:=bi.movement.world(n)
		var at:=Vector2(point.x,point.z)
		var surface:=bi.movement.layout.surface_id(n) if n is Vector3i else ""
		var quality:=0.0
		for p in pieces:
			if not p.surface_id.is_empty() and p.surface_id!=surface:
				continue
			if point.y<p.base_height-0.5 or point.y>=p.base_height+p.kind.height+0.01:
				continue
			var d:=Geom.point_rect_distance(at,p.rect)
			if d<=LineOfSight.COVER_REACH:
				quality=maxf(quality,float(p.kind.cover)*3.0-d)
		if quality<=0.0:
			continue
		var score:=quality-float(bi.movement.cost[n])*0.05
		if score>value and MovementContact.enemies_at(s.figures,f,at,point.y,surface).is_empty():
			value=score
			best=n
	return best
