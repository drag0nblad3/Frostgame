class_name LinkedExpeditions
extends RefCounted
## Closely connected scenarios (Perilous Dark p. 65). This is a temporary
## inter-level lock, not a separate campaign or a restriction on other outings.
const NEXT:={"pd_fire_and_ash":"pd_vaults","pd_vaults":"pd_dungeons_deep"}


static func next_id(d: Dictionary) -> String:
	return str(d.get("pd_linked_next",""))


static func active(d: Dictionary) -> bool:
	return not next_id(d).is_empty()


static func permits(d: Dictionary,id: String) -> bool:
	return not active(d) or next_id(d)==id


static func start_settlement(d: Dictionary,s: GameState,side: int) -> void:
	if not PerilousDarkHooks.active(s):
		return
	var next:=str(NEXT.get(s.scenario_special,"")) if s.winner==side else ""
	d.erase("pd_linked_recovery")
	d.erase("pd_linked_next")
	if not next.is_empty():
		d["pd_linked_next"]=next


static func recovered_health(health: int,maximum: int,miss: bool) -> int:
	return maxi(1,floori(maximum*0.5)) if miss else mini(maximum,maxi(health+6,ceili(maximum*0.5)))


static func record(d: Dictionary,c: GameController,side: int,report: Array[String]) -> void:
	if not active(d):
		return
	var recovery: Dictionary={}
	for f in c.state.figures:
		if f.original_side!=side or f.campaign_id<0 or f.campaign_id>=d["units"].size():
			continue
		var unit: Dictionary=d["units"][f.campaign_id]
		if unit["dead"] or unit.get("dismissed",false) or InjuryRules.blind(unit):
			continue
		var miss:=int(unit.get("miss",0))>0
		var hp:=recovered_health(f.health,f.def.health,miss)
		unit["miss"]=0
		recovery[str(f.campaign_id)]={"loss":f.def.health-hp,"half":miss}
		report.append("%s: %d/%d Health after limited recovery."%[f.label(),hp,f.def.health])
	d["pd_linked_recovery"]=recovery
	report.append("Continue directly to "+next_id(d).trim_prefix("pd_").replace("_"," ").capitalize()+". No return to base.")


static func present(d: Dictionary,id: int) -> bool:
	return not active(d) or d.get("pd_linked_recovery",{}).has(str(id))


static func loss(d: Dictionary,id: int,ordinary: int) -> int:
	if not active(d):
		return ordinary
	return maxi(ordinary,int(d.get("pd_linked_recovery",{}).get(str(id),{}).get("loss",0)))


static func attempted(d: Dictionary,caster: int) -> bool:
	if not active(d):
		return false
	for key in d.get("ritual_attempts",{}):
		if str(key).begins_with(str(caster)+":"):
			return true
	return false


static func heal_choices(d: Dictionary) -> Array[String]:
	var out: Array[String]=[]
	if active(d):
		for unit: Dictionary in d.get("units",[]):
			var id:=str(unit["id"])
			if not unit["dead"] and int(d.get("pd_linked_recovery",{}).get(id,{}).get("loss",0))>0:
				out.append(id)
	return out


static func heal(d: Dictionary,id: String) -> void:
	var entry: Dictionary=d["pd_linked_recovery"][id]
	entry["loss"]=maxi(0,int(entry["loss"])-5)
