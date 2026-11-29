class_name BattleOpportunities
extends RefCounted
## Optional advice from already authorized actions. No routing, dice, or
## changes to simulation state. Not an AI policy or mandatory turn warning.
var entries: Array[Dictionary]=[]
var index:=0

const REVIEWABLE: Array[String]=["exit","collect","cast","items","group","move_shortcuts","orders_follow","check_threats"]


static func inspect(c: GameController,available: Array[String],items: Array[String],spells: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary]=[]
	var s:=c.state
	if s.over or c.awaiting_reaction() or not s.pending_cast.is_empty() or s.pending_gutter>=0 or s.push_winner>=0:
		return out
	var f:=s.active()
	if f==null:
		if available.has("group"):
			out.append({"title":"Activate a group","detail":"The current leader can bring eligible nearby soldiers into a group activation. Review the members before committing.","action":"group"})
		return out
	if not f.in_play():
		return out
	if available.has("exit") and (f.treasure_id>=0 or f.second_treasure_id>=0):
		out.append({"title":"Secure carried treasure","detail":"A legal extraction destination is reachable. Review the exit route; leaving removes this figure from the battle.","action":"exit"})
	if available.has("collect"):
		out.append({"title":"Treasure within reach","detail":"At least one treasure token can be collected now. Choose a token before spending the action.","action":"collect"})
	if available.has("drink_well"):
		out.append({"title":"Visit the Well of Dreams","detail":"The current caster can drink from the well for scenario experience. Use Drink well if you want to spend the action.","action":""})
	if available.has("break_ice"):
		out.append({"title":"Free frozen treasure","detail":"Breaking ice is currently a legal action. Review whether freeing the token is worth the action.","action":""})
	if available.has("use_stored_action"):
		out.append({"title":"Stored action available","detail":"You can use a previously stored action. Choose Use stored action from the action bar if the extra action is useful now.","action":""})
	if available.has("items") and items.has("potion_healing") and f.def.health-f.health>=3 and c._potions.can_drink("healing",f):
		out.append({"title":"Healing potion available","detail":"This figure is missing %d Health and can use a healing potion. Review equipment before choosing whether to consume it."%(f.def.health-f.health),"action":"items"})
	if available.has("cast") and spells.has("heal"):
		var best: Figure=null
		for t in s.figures:
			if t.side!=f.side or not t.in_play() or t.def.health-t.health<3 or not c.can_cast("heal",t.id):
				continue
			if best==null or t.def.health-t.health>best.def.health-best.health:
				best=t
		if best!=null:
			out.append({"title":"Heal a wounded ally","detail":"%s is missing %d Health and is a legal Heal target. Review the spell; a casting roll and possible costs still apply."%[best.label(),best.def.health-best.health],"action":"cast"})
	if available.has("reload"):
		out.append({"title":"Reload before the next shot","detail":"The ranged weapon can be reloaded now. Reload costs an action; do it only if shooting again fits your plan.","action":""})
	if available.has("orders_follow"):
		out.append({"title":"Follow the standing order","detail":"This soldier's %s order can propose a normal tactical action without committing it."%CampaignOrders.normalize(f.standing_order).capitalize(),"action":"orders_follow"})
	if f.treasure_id>=0 and available.has("move_shortcuts") and not available.has("exit"):
		out.append({"title":"Plan a retreat","detail":"This figure carries treasure. Maneuvers includes a suggested approach toward a permitted table edge; review the route.","action":"move_shortcuts"})
	if available.has("end") and f.actions_left>0 and (available.has("move") or available.has("fight") or available.has("shoot") or available.has("cast")):
		out.append({"title":"Actions remain","detail":"%d action%s left. You may finish early, but review the legal options if you have not decided yet."%[f.actions_left,"" if f.actions_left==1 else "s"],"action":""})
	return out


func update(bi: BattleInput) -> void:
	index=0
	entries=inspect(bi.c,bi.available,bi.item_options,bi.cast_options)
	if not entries.is_empty():
		bi.available.append("opportunities_open")


func open(bi: BattleInput) -> void:
	if entries.is_empty():
		return
	index=0
	bi.mode="opportunities"
	bi.markers.clear()
	show(bi)


func show(bi: BattleInput) -> void:
	if entries.is_empty():
		bi.refresh()
		return
	var p:=entries[index]
	bi.available.assign(["opportunities_back"])
	if REVIEWABLE.has(str(p["action"])):
		bi.available.insert(0,"opportunities_review")
	if entries.size()>1:
		bi.available.insert(0,"opportunities_next")
		bi.available.insert(0,"opportunities_previous")
	bi.hud.set_actions(bi.available,bi.mode,"OPPORTUNITY %d/%d · %s\n%s\nAdvice only. No action is committed."%[index+1,entries.size(),p["title"],p["detail"]])


func review(bi: BattleInput) -> void:
	if entries.is_empty():
		bi.refresh()
		return
	var action:=str(entries[index]["action"])
	bi.refresh()
	# Rebuild normal controls, and enter only a known preview/menu. Direct
	# commands (reload, scenario interaction, stored action) are never invoked.
	if REVIEWABLE.has(action) and bi.available.has(action):
		bi.action(action)
