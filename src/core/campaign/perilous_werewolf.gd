class_name PerilousWerewolf
extends RefCounted
const BOOK:="gear_pd_werewolf_book"
const ID:="werewolf"
const COST:=200
const UPKEEP:=20


static func owns_book(d: Dictionary) -> bool:
	for item: Dictionary in d.get("loot",[]):
		if item.get("gear","")==BOOK and int(item.get("owner",-1))<0:
			return true
	return false


static func can_hire(d: Dictionary,db: FigureDb) -> bool:
	if not ContentProfile.from_campaign(d).enabled.has("perilous_dark") or not owns_book(d):
		return false
	for member: Dictionary in d["units"]:
		if member["type"]==ID and BaseResources.alive(member):
			return false
	return BaseResources.fits(d,db,ID)


static func upkeep(d: Dictionary,report: Array[String]) -> void:
	for unit: Dictionary in d.get("units",[]):
		if unit["type"]!=ID or not unit.get("pd_hired_werewolf",false) or not BaseResources.alive(unit):
			continue
		if int(d["gold"])>=UPKEEP:
			d["gold"]=int(d["gold"])-UPKEEP
			report.append("Werewolf upkeep: 20 gc paid.")
		else:
			unit["dismissed"]=true
			report.append("Werewolf departed: upkeep could not be paid.")
