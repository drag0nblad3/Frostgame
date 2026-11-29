class_name CampaignIdentity
extends RefCounted
## Cosmetic identity derived from stable campaign IDs; existing saves need no
## migration writes. Explicit names override the deterministic fallback.
const NAMES:=["Aldren","Veyra","Merrit","Sable","Tovin","Ilyra","Corvin","Nessa","Brann","Elska","Riven","Mara","Orin","Vaska","Hale","Seren","Dain","Tessa","Voss","Edda"]


static func name_of(unit: Dictionary) -> String:
	var custom:=str(unit.get("personal_name","")).strip_edges()
	if not custom.is_empty():
		return custom
	var id:=maxi(0,int(unit.get("id",0)))
	var first: String=NAMES[id%NAMES.size()]
	return first if id<NAMES.size() else "%s %d"%[first,1+floori(float(id)/NAMES.size())]


static func label(unit: Dictionary) -> String:
	return "%s · %s #%d"%[name_of(unit)+(" "+str(unit["nickname"]) if not str(unit.get("nickname","")).is_empty() else ""),str(unit.get("type","soldier")).replace("_"," ").capitalize(),int(unit.get("id",0))+1]


static func rename(data: Dictionary,id: int,value: String) -> bool:
	var name:=value.strip_edges()
	if name.length()>24 or name.contains("\n") or name.contains("\r") or name.contains("\t"):
		return false
	for unit: Dictionary in data.get("units",[]):
		if int(unit["id"])!=id or unit.get("dead",false) or unit.get("dismissed",false):
			continue
		if name.is_empty():
			unit.erase("personal_name")
		else:
			unit["personal_name"]=name
		return true
	return false


static func career(unit: Dictionary) -> String:
	var stats: Dictionary=unit.get("career",{})
	return "%d expeditions · %d takedowns · %d loot pickups · %d times down"%[int(stats.get("battles",0)),int(stats.get("takedowns",0)),int(stats.get("pickups",0)),int(stats.get("knocked_out",0))]
