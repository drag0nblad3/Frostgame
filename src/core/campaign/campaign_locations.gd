class_name CampaignLocations
extends RefCounted
## Save-local exploration record. Older saves recover the retained chronicle;
## subsequent visits remain counted even when the chronicle rolls over.
const KEY:="location_visits"
const SITES:=[
	"silent_tower","haunted_houses","dreams_well","worm_hunts",
	"sunken_streets","treasure_skirmish","living_museum","mausoleum",
	"underground_library","the_keep","genie_in_the_bottle","complex_temple"
]
const ALIASES:={"frozen_ruins":"treasure_skirmish"}


static func canonical(id: String) -> String:
	return str(ALIASES.get(id,id))


static func visits(data: Dictionary) -> Dictionary:
	if data.has(KEY):
		return data[KEY].duplicate(true)
	var result: Dictionary={}
	for entry: Dictionary in data.get("chronicle",[]):
		var id:=canonical(str(entry.get("scenario","")))
		if not id.is_empty():
			_accumulate(result,id,entry)
	return result


static func _accumulate(result: Dictionary,id: String,entry: Dictionary) -> void:
	var site: Dictionary=result.get(id,{})
	site["visits"]=int(site.get("visits",0))+1
	site["secured"]=int(site.get("secured",0))+int(entry.get("secured",0))
	site["wins"]=int(site.get("wins",0))+int(entry.get("result","")=="victory")
	site["last_result"]=str(entry.get("result",""))
	site["last_game"]=int(entry.get("number",0))
	result[id]=site


## Called inside the existing atomic settlement transaction, with the
## pre-settlement save to avoid double-counting the new chronicle entry.
static func record(data: Dictionary,before: Dictionary,id: String) -> void:
	if id.is_empty():
		return
	var history: Array=data.get("chronicle",[])
	if history.is_empty():
		return
	var result:=visits(before)
	var entry: Dictionary=history.back()
	_accumulate(result,canonical(id),entry)
	data[KEY]=result


static func count(data: Dictionary,allowed: Array) -> int:
	var known:=visits(data)
	var total:=0
	for id in allowed:
		if int(known.get(id,{}).get("visits",0))>0:
			total+=1
	return total


static func description(site: Dictionary) -> String:
	if int(site.get("visits",0))==0:
		return "Not yet explored."
	return "%d expeditions · %d victories · %d treasures secured\nLast result: %s"%[int(site["visits"]),int(site["wins"]),int(site["secured"]),str(site.get("last_result","")).capitalize()]
