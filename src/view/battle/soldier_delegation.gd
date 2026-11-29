class_name SoldierDelegation
extends RefCounted
## One explicit permission per activation. Only uneventful ordinary movement
## may be chained; attacks, collection, extraction and uncertain routes are
## ordinary previews requiring a human decision.
var pending: Dictionary={}
var remaining:=0


static func eligible(bi: BattleInput) -> bool:
	var c:=bi.c
	var f:=c.state.active()
	return SoldierOrders.allowed(bi) and f.original_side==f.side and f.control_spell.is_empty() and not c.state.local_hotseat and c.state.content_profile.enabled.is_empty() and not c.state.group.in_progress() and bi.orders.order_for(f)!="manual"


## Fail closed on exceptional geometry, hostile contact, spells and sites.
## The normal movement controller still performs all actual authorization.
static func safe_route(c: GameController,o: BattleMovementOptions,node: Variant) -> bool:
	var s:=c.state
	var f:=s.active()
	if f==null or f.def.role!="soldier" or not c.can_move() or s.local_hotseat or not s.content_profile.enabled.is_empty() or o==null or not o.cost.has(node) or o.jumps.has(node) or float(o.cost[node])<=0.001:
		return false
	if s.scenario_special not in ["","sunken_streets","treasure_skirmish","mausoleum","living_museum","worm_hunts","genie_in_the_bottle","underground_library","dreams_well"]:
		return false
	if not f.spell_effects.is_empty() or Contact.in_combat(s.figures,f) or s.board.low_gravity or s.board.ringworld or not s.board.edge_links.is_empty():
		return false
	if node is Vector3i:
		if o.floors==null or o.floors.air_paths.has(node) or o.layout.surface_id(node)!=f.surface_id or f.surface_id.begins_with("climb:"):
			return false
		for step in o.floors.path_to(node):
			if o.layout.surface_id(step)!=f.surface_id:
				return false
	var path:=o.path(node)
	if path.size()<2:
		return false
	for i in range(1,path.size()):
		if not safe_segment(c,f,path[i-1],path[i]):
			return false
	return true


static func safe_segment(c: GameController,f: Figure,a: Vector3,b: Vector3) -> bool:
	if absf(a.y-b.y)>0.01:
		return false
	var s:=c.state
	var start:=Vector2(a.x,a.z)
	var finish:=Vector2(b.x,b.z)
	if BoardTopology.is_transfer(s.board,start,finish):
		return false
	var samples:=maxi(1,ceili(start.distance_to(finish)*4.0))
	for i in range(samples+1):
		var at:=start.lerp(finish,float(i)/samples)
		if Swimming.depth(s.board,at,a.y)>0 or ScenarioObjectives.inside_well(s,at,a.y):
			return false
		if ScenarioNull.field_at(s.board,at) or ScenarioColumns.contact(s.board,at,a.y)!=null:
			return false
		for p in s.board.pieces:
			if (p.kind.id.begins_with("spell_") or p.kind.id in ["haunted_floor","arcane_disc"]) and Geom.point_rect_distance(at,p.rect)<=2.0:
				return false
		for enemy in s.figures:
			if enemy.in_play() and enemy.side!=f.side and enemy.ring_side==f.ring_side and absf(enemy.elevation-a.y)<0.5 and enemy.pos.distance_to(at)<=2.25:
				return false
	return true


func start(bi: BattleInput) -> bool:
	if not eligible(bi):
		return false
	remaining=mini(2,bi.c.state.active().actions_left)
	pending.clear()
	return step(bi)


func step(bi: BattleInput) -> bool:
	if remaining<=0 or not eligible(bi):
		cancel()
		return false
	var c:=bi.c
	var f:=c.state.active()
	bi.orders.suggest(bi)
	var node: Variant=bi.move_plan.destination
	if bi.mode!="move" or not safe_route(c,bi.movement,node):
		cancel()
		bi.hud.notify("Delegation paused. Review the suggested action or act manually.")
		return false
	var at:=bi.movement.world(node)
	pending={"actor":f.id,"at":at,"surface":bi.movement.layout.surface_id(node) if node is Vector3i else f.surface_id,"turn":c.state.turn,"phase":c.state.phase,"actions":f.actions_left,"moves":f.moves_taken,"rng":c.dice._rng.state,"history":c.history.size(),"health":f.health,"items":f.items.duplicate(true),"used_gear":f.used_gear.duplicate(true)}
	remaining-=1
	if not bi.move_plan.confirm(bi):
		cancel()
		return false
	bi.hud.notify("Delegated move: "+f.label())
	return true


static func uninterrupted(c: GameController,p: Dictionary) -> bool:
	if p.is_empty() or c.state.over or c.awaiting_reaction() or not c.state.pending_cast.is_empty() or c.state.pending_gutter>=0 or c.state.push_winner>=0:
		return false
	var f:=c.state.active()
	if f==null or not f.in_play() or f.id!=p["actor"] or c.state.turn!=p["turn"] or c.state.phase!=p["phase"]:
		return false
	if f.health!=p["health"] or f.items!=p["items"] or f.used_gear!=p["used_gear"]:
		return false
	if not BattleSpace.center(f).is_equal_approx(p["at"]) or f.surface_id!=p["surface"] or f.actions_left!=int(p["actions"])-1 or f.moves_taken!=int(p["moves"])+1:
		return false
	if c.dice._rng.state!=p["rng"] or c.history.size()!=int(p["history"])+1:
		return false
	var e:=c.history.back() as GameEvent
	return e!=null and e.type in ["move","layered_move"] and int(e.data.get("id",-1))==f.id and not e.data.get("teleport",false)


## Called only after playback is idle. A changed position or event terminates
## permission, never silently substitutes a different move.
func resume(bi: BattleInput) -> bool:
	if pending.is_empty():
		return false
	var ok:=uninterrupted(bi.c,pending)
	pending.clear()
	if not ok:
		cancel()
		bi.hud.notify("Delegation stopped after a changed battlefield or reaction.")
		return false
	if remaining<=0 or not eligible(bi):
		cancel()
		bi.hud.notify("Delegated movement finished. Choose the next action.")
		return false
	return step(bi)


func cancel() -> void:
	pending.clear()
	remaining=0
