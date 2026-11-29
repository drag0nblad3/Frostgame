class_name BattleFollowup
extends RefCounted
## A conditional second action attached to an ordinary movement draft.
## The controller independently authorizes both commands. No speculative writes.
var options: Array[Dictionary]=[]
var index:=0
var pending: Dictionary={}


func clear_draft() -> void:
	options.clear()
	index=0


static func eligible(bi: BattleInput) -> bool:
	var f:=bi.c.state.active()
	return bi.mode=="move" and f!=null and f.actions_left>=2 and bi.c.can_act(true) and not bi.c.state.group.in_progress() and bi.move_plan.destination!=null and bi.movement!=null


func build(bi: BattleInput,spells_only: bool=false) -> void:
	clear_draft()
	if not eligible(bi):
		return
	var s:=bi.c.state
	var f:=s.active()
	var node: Variant=bi.move_plan.destination
	var at:=bi.movement.world(node)
	var pos:=Vector2(at.x,at.z)
	var surface:=bi.movement.layout.surface_id(node) if node is Vector3i else ""
	if surface.begins_with("climb:"):
		return
	if spells_only:
		options.append_array(SpellFollowup.options(bi.c,at,surface))
		return
	var contacts:=MovementContact.enemies_at(s.figures,f,pos,at.y,surface)
	for t in contacts:
		if IllusionRules.visible_to(s.figures,f,t) and not WormRider.ignored(f,t) and not f.spell_effects.has("blinding_light"):
			options.append({"key":"fight","target":t.id,"label":"Fight "+t.label()})
	if not contacts.is_empty():
		return
	if f.ranged!=null and (not f.ranged.needs_reload or f.loaded) and not f.spell_effects.has("blinding_light"):
		for t in s.figures:
			if t.side!=f.side and Shooting.candidate_sight(s.board,s.figures,f,at,t)!=null:
				options.append({"key":"shoot","target":t.id,"label":"Shoot "+t.label()})
	for token in s.treasures:
		if not token.on_ground() or token.ring_side!=f.ring_side or token.frozen or token.investigation:
			continue
		if f.treasure_id>=0 or f.def.traits.has("animal") or IllusionRules.phantom(f):
			continue
		var h:=TreasureRules.token_height(s,token)
		if not is_nan(h) and absf(h-at.y)<0.5 and pos.distance_to(token.pos)<=Figure.BASE_RADIUS+TreasureRules.TOKEN_RADIUS+0.01:
			if not surface.is_empty() and token.surface_id!=surface:
				continue
			options.append({"key":"collect","target":token.id,"label":"Collect treasure %d"%(token.id+1)})


func review(bi: BattleInput) -> void:
	if options.is_empty():
		bi.hud.set_hint(bi.move_plan.draft_hint+"\nNo supported follow-up found; move normally.")
		return
	bi.available.assign(["followup_confirm","followup_back","move_undo"])
	if options.size()>1:
		bi.available.insert(1,"followup_next")
		bi.available.insert(1,"followup_previous")
		if options[0]["key"]=="cast" and options[-1]["spell"]!=options[0]["spell"]:
			bi.available.insert(3,"followup_spell_next")
	var selected:=options[index]
	var suffix: String="\nCasting roll only; empowerment and resolution remain manual." if selected["key"]=="cast" else ""
	bi.hud.set_actions(bi.available,bi.mode,bi.move_plan.draft_hint+"\nTHEN %s (%d/%d)\nExecutes only after an uninterrupted move; legality is checked again."%[selected["label"],index+1,options.size()]+suffix)


func commit(bi: BattleInput) -> bool:
	if not eligible(bi) or options.is_empty():
		return false
	var selected:=options[index]
	var c:=bi.c
	var f:=c.state.active()
	var node: Variant=bi.move_plan.destination
	pending=selected.duplicate()
	pending.merge({"actor":f.id,"at":bi.movement.world(node),"surface":bi.movement.layout.surface_id(node) if node is Vector3i else f.surface_id,"turn":c.state.turn,"phase":c.state.phase,"actions":f.actions_left,"moves":f.moves_taken,"rng":c.dice._rng.state,"history":c.history.size()})
	clear_draft()
	var ok:=bi.move_plan.confirm(bi)
	if not ok:
		pending.clear()
	return ok


## Exact arrival and a single ordinary movement event are required. A reaction,
## random test, teleport, interrupted route, new discovery or other event stops
## the sequence even if the queued target would still be legal.
static func ready(c: GameController,p: Dictionary) -> bool:
	if p.is_empty() or c.state.over or c.awaiting_reaction() or not c.state.pending_cast.is_empty() or c.state.pending_gutter>=0 or c.state.push_winner>=0:
		return false
	var f:=c.state.active()
	if f==null or not f.in_play() or f.id!=p["actor"] or c.state.turn!=p["turn"] or c.state.phase!=p["phase"]:
		return false
	if not BattleSpace.center(f).is_equal_approx(p["at"]) or f.surface_id!=p["surface"] or f.actions_left!=int(p["actions"])-1 or f.moves_taken!=int(p["moves"])+1:
		return false
	if c.dice._rng.state!=p["rng"] or c.history.size()!=int(p["history"])+1:
		return false
	var event:=c.history.back() as GameEvent
	if event==null or event.type not in ["move","layered_move"] or int(event.data.get("id",-1))!=f.id or event.data.get("teleport",false):
		return false
	if p["key"]=="cast":
		return SpellFollowup.ready(c,p)
	return BattleAction.legal(c,str(p["key"]),int(p["target"]))


func finish(bi: BattleInput) -> bool:
	if pending.is_empty():
		return false
	var p:=pending.duplicate()
	pending.clear()
	if ready(bi.c,p) and BattleAction.execute(bi.c,str(p["key"]),int(p["target"]),str(p.get("spell",""))):
		return true
	bi.hud.notify("Follow-up paused: review the updated battlefield.")
	return false


func next_spell() -> void:
	if options.is_empty() or options[index]["key"]!="cast":
		return
	var id: String=options[index]["spell"]
	for i in range(1,options.size()):
		var next:=posmod(index+i,options.size())
		if options[next].get("spell","")!=id:
			index=next
			return
