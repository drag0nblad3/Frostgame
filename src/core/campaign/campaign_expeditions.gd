class_name CampaignExpeditions
extends RefCounted
## Reuse save-local location history rather than create a second campaign
## save or restrict ordinary 2e skirmishes. Unfinished missions are not offered.
const PERILOUS:=[
	["pd_writhing_fumes","Writhing Fumes"],
	["pd_ishers_weapon_shop","Isher's Weapon Shop"],
	["pd_dog_days","The Dog Days"],
	["pd_reavers_crypt","The Reavers' Crypt"],
	["pd_warrens","The Warrens"],
	["pd_hunting_ground","Hunting Ground"],
	["pd_doorway","The Doorway"],
	["pd_fire_and_ash","Fire and Ash"],
	["pd_vaults","The Vaults"],
	["pd_dungeons_deep","Dungeons Deep"],
]


static func stages(profile: ContentProfile) -> Array:
	if not profile.enabled.has("perilous_dark") or not profile.errors().is_empty():
		return []
	return PERILOUS


static func available(profile: ContentProfile,id: String) -> bool:
	if not profile.enabled.has("perilous_dark") or not profile.errors().is_empty():
		return false
	var declared: Array=profile.packs.get("perilous_dark",{}).get("content",{}).get("scenarios",[])
	return declared.has(id) and profile.allows("scenarios",id)


static func next(data: Dictionary,profile: ContentProfile) -> String:
	var history:=CampaignLocations.visits(data)
	for chapter: Array in stages(profile):
		var id:=str(chapter[0])
		if int(history.get(id,{}).get("wins",0))>0:
			continue
		# Do not jump past an unfinished scenario or advertise an absent map.
		return id if available(profile,id) else ""
	return ""


static func summary(data: Dictionary,profile: ContentProfile) -> Array[String]:
	var result: Array[String]=[]
	var all:=stages(profile)
	if all.is_empty():
		return result
	var history:=CampaignLocations.visits(data)
	var suggested:=next(data,profile)
	result.append("PERILOUS DARK · Expedition trail")
	for chapter: Array in all:
		var id:=str(chapter[0])
		var record: Dictionary=history.get(id,{})
		var status:="Complete" if int(record.get("wins",0))>0 else ("Next expedition" if id==suggested else ("Unvisited" if available(profile,id) else "Not yet available"))
		result.append("%s — %s"%[chapter[1],status])
	return result
