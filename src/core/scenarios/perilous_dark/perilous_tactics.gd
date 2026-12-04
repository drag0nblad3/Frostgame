class_name PerilousTactics
extends RefCounted
## Local contact priority from Perilous Dark p. 14.
## Search only already-reachable contact nodes around plausible enemies.
static func active(f: Figure) -> bool:
	if f==null or f.side>=0 or f.battle_ref==null:
		return false
	var s:=f.battle_ref.get_ref() as GameState
	return s!=null and PerilousDarkHooks.active(s)


static func opponents(s: GameState,f: Figure) -> Array[Figure]:
	var targets: Array[Figure]=[]
	for t in s.figures:
		if t.side<0 or not t.in_play() or t.ring_side!=f.ring_side or t.spell_effects.has("plane_walk") or WormRider.ignored(f,t):
			continue
		if Shooting.distance(f,t)>MoveRules.allowance(f)+Contact.CONTACT:
			continue
		if not IllusionRules.visible_to(s.figures,f,t) and not CreatureSenses.may_contact(f,t):
			continue
		targets.append(t)
	targets.sort_custom(func(a: Figure,b: Figure)->bool:
		var pa:=2 if a.def.role=="wizard" else (1 if a.def.role=="apprentice" else 0)
		var pb:=2 if b.def.role=="wizard" else (1 if b.def.role=="apprentice" else 0)
		if pa!=pb:
			return pa>pb
		var da:=Shooting.distance(f,a)
		var db:=Shooting.distance(f,b)
		return da<db or (is_equal_approx(da,db) and a.id<b.id))
	return targets


static func flat_contact(s: GameState,f: Figure,r: MoveReach) -> Variant:
	for t in opponents(s,f):
		var center:=MovePlanner.node_at(t.pos)
		var radius:=ceili(Contact.CONTACT/MoveGrid.STEP)
		var best: Variant=null
		var cost:=INF
		for x in range(-radius,radius+1):
			for y in range(-radius,radius+1):
				var node:=center+Vector2i(x,y)
				if not r.can_reach(node) or float(r.cost[node])>=cost:
					continue
				var at:=MoveGrid.to_pos(node)
				if not Contact.touches_position(t,at,s.board.height_at(at)):
					continue
				var contacts:=MovementContact.enemies_at(s.figures,f,at,s.board.height_at(at))
				if contacts.size()!=1 or contacts[0]!=t:
					continue
				best=node
				cost=float(r.cost[node])
		if best!=null:
			return best
	return null


static func floor_contact(s: GameState,f: Figure,layout: FloorLayout,r: LayeredReach) -> Variant:
	for t in opponents(s,f):
		var best: Variant=null
		var cost:=INF
		for node in BattlePlacement.nodes(s.board,t.pos,Contact.CONTACT):
			if not r.can_reach(node) or float(r.cost[node])>=cost:
				continue
			var at:=layout.point(node)
			var height:=layout.height(node)
			var surface:=layout.surface_id(node)
			if not Contact.touches_position(t,at,height,surface):
				continue
			var contacts:=MovementContact.enemies_at(s.figures,f,at,height,surface)
			if contacts.size()!=1 or contacts[0]!=t:
				continue
			best=node
			cost=float(r.cost[node])
		if best!=null:
			return best
	return null
