class_name SpellChoiceAssist
extends RefCounted
## Minimum useful expenditure for the displayed roll. -1 means success
## cannot be reached by empowerment alone. Selection never spends resources.


static func cast_minimum(p: Dictionary,stolen: int,maximum: int) -> int:
	if p.is_empty():
		return -1
	if p.get("scroll",false):
		return 0
	if p["id"]=="summon_demon" and int(p["raw"])==1:
		return -1
	var need:=maxi(0,int(p["tn"])-int(p["total"])-stolen)
	return need if need<=maximum else -1


static func resist_minimum(p: Dictionary,stolen: int,maximum: int) -> int:
	if p.is_empty():
		return -1
	for spend in range(maximum+1):
		if StatRoll.succeeds(int(p["raw"]),int(p["mod"]),int(p["tn"]),spend+stolen):
			return spend
	return -1
