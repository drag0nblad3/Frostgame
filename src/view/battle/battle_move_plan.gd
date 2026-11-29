class_name BattleMovePlan
extends RefCounted
## UI-only tentative movement. A destination may identify a distinct floor.
## No rule actions, dice or events are executed before explicit commitment.
const MODES := ["move","exit","run_for_it","run_talisman","gear_cape_move","jump","drop_down"]
var destination: Variant=null
var actor := -1
var draft_hint := ""


func choose(bi: BattleInput,at: Vector2) -> bool:
	return choose_node(bi,MovePlanner.node_at(at))


func choose_node(bi: BattleInput,n: Variant) -> bool:
	if bi.mode not in MODES or bi.movement==null or not bi.movement.cost.has(n):
		return false
	var f:=bi.c.state.active()
	if f==null:
		return false
	if destination==n and actor==f.id:
		return true
	var first:=destination==null or not bi.followup.options.is_empty()
	bi.followup.clear_draft()
	destination=n
	actor=f.id
	var point:=bi.movement.world(n)
	draw(bi)
	bi.move_preview_changed.emit(actor,point,true)
	var cost:=float(bi.movement.cost[n])
	var budget:=3.0 if bi.mode=="run_for_it" else (6.0 if bi.mode=="run_talisman" else MoveRules.allowance(f))
	var hint:="PREVIEW · %.1f″ / %.1f″ movement · %.1f″ remaining"%[cost,budget,maxf(0.0,budget-cost)]
	if n is Vector3i:
		var support:=bi.movement.layout.surface_id(n)
		hint+="\n%s · %.1f″ elevation (%+.1f″)"%["Hanging on wall" if support.begins_with("climb:") else support.replace("_"," ").capitalize(),point.y,point.y-f.elevation]
		if support.begins_with("climb:"):
			hint+="\nFinish the climb on a later movement action."
	hint+="\nDrag or tap another marked position. Confirm to resolve movement and any reactions; Undo returns to your starting position."
	if bi.mode in ["run_for_it","run_talisman"]:
		hint+="\nRunning ends this activation."
	elif bi.mode=="gear_cape_move":
		hint+="\nThe cape is spent on commitment."
	elif bi.mode=="exit":
		hint+="\nConfirm to extract this figure."
	if bi.movement.jumps.has(n):
		var risk:=aerial_risk(bi.c.state,f,bi.movement.jumps[n])
		if float(risk["descent"])>0.0:
			hint+="\nDescent %.1f″ · up to %d fall damage"%[risk["descent"],risk["damage"]]
		if int(risk["legs"])>1:
			hint+=" · %d aerial legs"%risk["legs"]
		if risk["end"]:
			hint+=" · Ends activation"
		if int(risk["damage"])>=f.health:
			hint+="\nWARNING: potentially fatal fall."
		elif int(risk["damage"])>0:
			hint+="\nDamage or reactions may interrupt the remaining route."
	draft_hint=hint
	if first:
		show_draft_buttons(bi)
	else:
		bi.hud.set_hint(hint)
	return true


func show_draft_buttons(bi: BattleInput) -> void:
	bi.available.assign(["move_confirm","move_undo","move_sight","check_threats"])
	if BattleFollowup.eligible(bi):
		bi.available.append("followup_menu")
		if SpellFollowup.caster_ready(bi.c,bi.c.state.active()):
			bi.available.append("followup_spells")
	bi.hud.set_actions(bi.available,bi.mode,draft_hint)


## A cheap suggestion using the existing legal movement envelope. It does
## not run another path search, promise a complete route, or commit a move.
func approach_treasure(bi: BattleInput) -> bool:
	var node: Variant=suggest_treasure_node(bi)
	return node!=null and choose_node(bi,node)


func suggest_treasure_node(bi: BattleInput) -> Variant:
	var f:=bi.c.state.active()
	if f==null or bi.mode!="move" or bi.movement==null or destination!=null:
		return null
	var start:=TableSpace.to_world(f.pos,f.elevation)
	var target: Variant=null
	var initial:=INF
	for token in bi.c.state.treasures:
		if not token.on_ground():
			continue
		if bi.is_layered() and not BattleFloorInput.visible(bi,bi.c._magic.treasure_magic.origin_surface(token)):
			continue
		var at:=bi.c._magic.treasure_magic.origin_world(token)
		var d:=start.distance_squared_to(at)
		if d<initial:
			initial=d
			target=at
	if target==null:
		return null
	var best: Variant=null
	var score:=initial
	var cheapest:=INF
	for n in bi.movement.cost:
		if float(bi.movement.cost[n])<=0.001 or bi.movement.jumps.has(n):
			continue
		if n is Vector3i and not FloorViewFilter.matches(bi.floor_id,bi.movement.layout.surface_id(n)):
			continue
		var d:=bi.movement.world(n).distance_squared_to(target)
		var cost:=float(bi.movement.cost[n])
		if d<initial and (d<score or (is_equal_approx(d,score) and cost<cheapest)):
			best=n
			score=d
			cheapest=cost
	return best


## Check only on demand: dragging remains cheap even on large layered maps.
func sight_hint(bi: BattleInput) -> String:
	if destination==null or bi.movement==null:
		return draft_hint
	var f:=bi.c.state.active()
	if f==null or actor!=f.id:
		return draft_hint
	var visible:=MovementSight.visible_enemies(bi.c.state,f,bi.movement.world(destination))
	var names:=PackedStringArray()
	for enemy in visible:
		if names.size()<5:
			names.append(enemy.label())
	var summary:="No currently detectable enemies in physical sight."
	if not names.is_empty():
		summary="Physical sight: "+", ".join(names)
		if visible.size()>names.size():
			summary+=" +%d more"%(visible.size()-names.size())
	return draft_hint+"\n"+summary+"\nNot a guarantee of legal attacks after moving."


func clear(bi: BattleInput) -> void:
	var previous:=actor
	var pending:=destination!=null
	destination=null
	actor=-1
	draft_hint=""
	if pending:
		bi.move_preview_changed.emit(previous,Vector3.ZERO,false)
	bi.markers.clear_move_plan()


func confirm(bi: BattleInput) -> bool:
	var f:=bi.c.state.active()
	if destination==null or f==null or f.id!=actor:
		clear(bi)
		bi.refresh()
		return false
	var n: Variant=destination
	clear(bi)
	var ok:=bi.c.commit_movement(bi.mode,n)
	if not ok:
		bi.refresh()
	return ok


func can_begin_drag(bi: BattleInput,screen: Vector2) -> bool:
	if bi.mode not in MODES or bi.movement==null:
		return false
	var f:=bi.c.state.active()
	if f==null:
		return false
	var pos:=bi.movement.world(destination) if destination!=null else TableSpace.to_world(f.pos,f.elevation)
	if bi.camera.unproject_position(pos+Vector3.UP*0.65).distance_to(screen)<36.0:
		return true
	if bi.is_layered():
		return bi.floor_target_at(screen)!=null
	var hit: Variant=bi._surface_at(screen)
	return hit!=null and bi.movement.cost.has(MovePlanner.node_at(hit))


## Presentation reads the same fall rule as actual resolution; chained legs
## are conditional, so display the sum as a possible maximum, not a promise.
static func aerial_risk(s: GameState,f: Figure,plan: Dictionary) -> Dictionary:
	var descent:=float(plan.get("fall",0.0))
	var risk: Dictionary={"descent":descent,"damage":LayeredFall.damage(s,f,descent),"legs":1,"end":bool(plan.get("end_activation",false))}
	if plan.has("next"):
		var following:=aerial_risk(s,f,plan["next"])
		risk["descent"]+=following["descent"]
		risk["damage"]+=following["damage"]
		risk["legs"]+=following["legs"]
		risk["end"]=risk["end"] or following["end"]
	return risk


func draw(bi: BattleInput) -> void:
	if destination==null or bi.movement==null:
		return
	var f:=bi.c.state.active()
	var danger:=0
	if f!=null and bi.movement.jumps.has(destination):
		danger=int(aerial_risk(bi.c.state,f,bi.movement.jumps[destination])["damage"])
	bi.markers.show_world_plan(bi.movement.path(destination),danger>0)
