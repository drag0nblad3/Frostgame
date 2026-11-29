class_name SoldierOrders
extends RefCounted
## Per-figure tactical preferences retained in campaign and battle saves.
## Suggestions are ordinary action previews and never spend resources.
const ORDERS: Array[String]=CampaignOrders.ORDERS


func order_for(f: Figure) -> String:
	return CampaignOrders.normalize(f.standing_order) if f!=null else "manual"


func set_order(f: Figure,order: String) -> bool:
	if f==null or f.def.role!="soldier" or f.side<0 or not ORDERS.has(order):
		return false
	f.standing_order=order
	return true


static func allowed(bi: BattleInput) -> bool:
	var f:=bi.c.state.active()
	return f!=null and f.in_play() and f.def.role=="soldier" and f.side>=0 and f.actions_left>0 and not bi.c.awaiting_reaction() and bi.c.state.pending_cast.is_empty() and bi.c.state.pending_gutter<0 and bi.c.state.push_winner<0


func open(bi: BattleInput) -> void:
	bi.mode="orders_menu"
	bi.available.assign(["order_manual","order_retrieve","order_extract","order_engage","order_escort","order_guard","order_cover","orders_back"])
	bi.markers.clear()
	bi.hud.set_actions(bi.available,bi.mode,"STANDING ORDER · "+order_for(bi.c.state.active()).capitalize()+"\nChoose a preference for this figure. Follow Order proposes an action. Delegate routine moves permits safe ordinary movement for this activation only.")


func suggest(bi: BattleInput) -> void:
	if not allowed(bi):
		return
	var c:=bi.c
	var f:=c.state.active()
	var order:=order_for(f)
	if order=="manual":
		return
	if order=="retrieve" and f.treasure_id>=0:
		order="extract"
	if order=="extract" and f.treasure_id<0:
		bi.hud.set_hint("No carried treasure to extract. Choose another order or act manually.")
		return
	if order=="retrieve" and bi.available.has("collect"):
		for token in c.state.treasures:
			if not token.investigation and not token.frozen and BattleAction.legal(c,"collect",token.id):
				bi.context_treasure=token.id
				bi.mode="context_collect"
				bi.available.assign(["collect_confirm","attack_cancel"])
				bi.preview()
				return
	if order in ["guard","engage","escort"] and bi.available.has("fight"):
		for enemy in Contact.enemies_of(c.state.figures,f):
			if BattleAction.legal(c,"fight",enemy.id):
				bi.mode="fight"
				bi.preview()
				bi.plan_attack(enemy.id)
				return
	if order=="guard" and bi.available.has("shoot"):
		for enemy in c.state.figures:
			if enemy.side!=f.side and not Contact.in_combat(c.state.figures,enemy) and BattleAction.legal(c,"shoot",enemy.id):
				bi.mode="shoot"
				bi.preview()
				bi.plan_attack(enemy.id)
				return
	if order=="extract" and bi.available.has("exit"):
		bi.mode="exit"
		bi.preview()
		var best: Variant=null
		var cost:=INF
		for n in bi.movement.cost:
			if n is Vector3i and not FloorViewFilter.matches(bi.floor_id,bi.movement.layout.surface_id(n)):
				continue
			if float(bi.movement.cost[n])<cost:
				best=n
				cost=float(bi.movement.cost[n])
		if best!=null and bi.move_plan.choose_node(bi,best):
			return
	if bi.available.has("move"):
		if bi.mode!="move" or bi.movement==null:
			bi.mode="move"
			bi.preview()
		var n: Variant=null
		match order:
			"retrieve": n=bi.move_plan.suggest_treasure_node(bi)
			"extract":
				var target: Variant=BattleMoveShortcuts.extraction_target(bi)
				if target!=null:
					n=BattleMoveShortcuts.toward(bi,target)
			"engage": n=BattleMoveShortcuts.engagement(bi)
			"escort": n=escort_node(bi)
			"guard","cover": n=BattleMoveShortcuts.cover(bi)
		if n!=null and bi.move_plan.choose_node(bi,n):
			return
	bi.hud.set_hint("No suggested action for "+order+". Hold position or choose a manual action.")


## Stay close to a treasure carrier or caster, without choosing an engagement.
static func escort_node(bi: BattleInput) -> Variant:
	var f:=bi.c.state.active()
	var ally: Figure=null
	var score:=INF
	for t in bi.c.state.figures:
		if t==f or not t.in_play() or t.side!=f.side or t.ring_side!=f.ring_side or (t.treasure_id<0 and not CasterLoadout.is_caster(t.def.role)):
			continue
		var d:=BattleSpace.center(f).distance_to(BattleSpace.center(t))+(0.0 if t.treasure_id>=0 else 100.0)
		if d<score:
			score=d
			ally=t
	if ally==null:
		return null
	var target:=BattleSpace.center(ally)
	var current:=BattleSpace.center(f).distance_to(target)
	if current<=3.0:
		return null
	var best: Variant=null
	var value:=current-2.0
	for n in bi.movement.cost:
		if not BattleMoveShortcuts.visible_node(bi,n):
			continue
		var p:=bi.movement.world(n)
		var d:=absf(p.distance_to(target)-2.0)+float(bi.movement.cost[n])*0.01
		if d>=value:
			continue
		var surface:=bi.movement.layout.surface_id(n) if n is Vector3i else ""
		if not MovementContact.enemies_at(bi.c.state.figures,f,Vector2(p.x,p.z),p.y,surface).is_empty():
			continue
		value=d
		best=n
	return best
