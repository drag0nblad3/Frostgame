class_name ExpeditionStage
extends RefCounted
## Derived campaign phase; existing save data remains the source of truth.


static func current(data: Dictionary,in_battle: bool,ready: bool) -> String:
	if data.is_empty():
		return "Create warband"
	if in_battle:
		return "Expedition in progress"
	if not data.get("pending_treasure",[]).is_empty():
		return "After-action reward choices"
	if not ready:
		return "Recovery & preparation"
	return "Ready for expedition"


static func route(data: Dictionary,in_battle: bool,ready: bool) -> String:
	return "Headquarters  ›  Planning  ›  Battle  ›  Recovery\n"+current(data,in_battle,ready)


## Advisory checklist. The campaign's real deployment blockers still govern
## departure; optional preparation is never converted into a requirement.
static func checklist(data: Dictionary,db: FigureDb,blockers: Array[String]) -> Array[Dictionary]:
	var tasks: Array[Dictionary]=[]
	if data.is_empty():
		return tasks
	var pending: Array=data.get("pending_treasure",[])
	if not pending.is_empty():
		tasks.append({"section":0,"text":"Resolve %d reward choices"%pending.size(),"required":true})
		return tasks
	if not CampaignSuccession.living_wizard(data):
		tasks.append({"section":1,"text":"Resolve wizard succession","required":true})
	var resting:=0
	var living:=0
	for unit: Dictionary in data.get("units",[]):
		if unit.get("dead",false) or unit.get("dismissed",false):
			continue
		living+=1
		resting+=int(int(unit.get("miss",0))>0)
	if resting>0:
		tasks.append({"section":1,"text":"Review %d resting members"%resting,"required":false})
	if not RaggedWarbands.active(data) and not BaseResources.fits(RedKingCampaign.capacity_context(data),db):
		tasks.append({"section":1,"text":"Adjust roster capacity","required":true})
	elif not RedKingCampaign.economy_locked(data) and living<10:
		tasks.append({"section":1,"text":"Review recruitment options","required":false})
	var unassigned:=0
	for item: Dictionary in data.get("loot",[]):
		if CampaignInventory.is_item(item) and int(item.get("owner",-1))<0 and not item.get("ragged_sealed",false):
			unassigned+=1
	if RaggedWarbands.active(data) and RaggedWarbands.has_unassigned(data):
		tasks.append({"section":2,"text":"Assign or discard unsealed equipment","required":true})
	elif unassigned>0:
		tasks.append({"section":2,"text":"Review %d unassigned items"%unassigned,"required":false})
	if ScrollShield.campaign_index(data,"roll")>=0:
		tasks.append({"section":3,"text":"Roll Scroll Shield","required":true})
	elif RaggedWarbands.active(data) and RaggedWarbands.ready_count(data)<10:
		tasks.append({"section":3,"text":"Prepare rituals before rolling replacement recruits","required":true})
	if int(data.get("xp",0))>=100 and CampaignSuccession.living_wizard(data) and not (data.get("stat_improved",false) and data.get("spell_improved",false)):
		tasks.append({"section":1,"text":"Review available advancement","required":false})
	if int(data.get("games",0))>0 and str(data.get("base","")).is_empty() and not RedKingCampaign.economy_locked(data):
		tasks.append({"section":4,"text":"Choose a headquarters base","required":false})
	if not blockers.is_empty():
		tasks.append({"section":0,"text":"Review remaining departure requirements","required":true})
	return tasks
