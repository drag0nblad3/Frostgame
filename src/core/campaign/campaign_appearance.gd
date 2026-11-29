class_name CampaignAppearance
extends RefCounted
## Presentation only: existing sculpt variants and earned career distinctions.
const COUNT:=8


static func variant(unit: Dictionary) -> int:
	return clampi(int(unit.get("appearance",-1)),-1,COUNT-1)


static func set_variant(data: Dictionary,id: int,value: int) -> bool:
	if value < -1 or value>=COUNT:
		return false
	for unit: Dictionary in data.get("units",[]):
		if int(unit["id"])!=id or unit.get("dead",false) or unit.get("dismissed",false):
			continue
		if value<0:
			unit.erase("appearance")
		else:
			unit["appearance"]=value
		return true
	return false


static func earned_title(unit: Dictionary) -> String:
	var career: Dictionary=unit.get("career",{})
	if int(career.get("knocked_out",0))>=2:
		return "the Unbroken"
	if int(career.get("pickups",0))>=4:
		return "the Relic-Seeker"
	if int(career.get("takedowns",0))>=4:
		return "the Red Blade"
	if int(career.get("battles",0))>=5:
		return "the Veteran"
	return ""


static func award_title(unit: Dictionary) -> String:
	if unit.get("dead",false) or unit.get("dismissed",false) or not str(unit.get("nickname","")).is_empty():
		return ""
	var title:=earned_title(unit)
	if not title.is_empty():
		unit["nickname"]=title
	return title
