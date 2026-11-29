class_name CampaignDiscoveries
extends RefCounted
## Journal entries describe recorded campaign experience, never grant rules.
const KEY:="discoveries"


static func snapshot(data: Dictionary) -> Dictionary:
	var result: Dictionary=data.get(KEY,{}).duplicate(true)
	for key in ["creatures","items","spells"]:
		if not result.has(key):
			result[key]={}
	var items: Dictionary=result["items"]
	var spells: Dictionary=result["spells"]
	for item: Dictionary in data.get("loot",[]):
		var id:=CampaignInventory.item_id(item)
		if id.is_empty():
			continue
		if not items.has(id):
			items[id]={"first_game":int(data.get("games",0))}
		if item.has("scroll") or item.get("kind","")=="grimoire":
			var spell:=str(item.get("scroll",item.get("spell","")))
			if not spell.is_empty() and not spells.has(spell):
				spells[spell]={}
	for id: String in data.get("spells",{}):
		if not spells.has(id):
			spells[id]={}
	return result


static func capture(data: Dictionary) -> void:
	data[KEY]=snapshot(data)


static func record_battle(data: Dictionary,c: GameController,side: int) -> void:
	var journal:=snapshot(data)
	var creatures: Dictionary=journal["creatures"]
	var spells: Dictionary=journal["spells"]
	var seen: Dictionary={}
	for f in c.state.figures:
		if f.def.role!="creature" and f.original_side>=0:
			continue
		if f.def.id.is_empty():
			continue
		var id:=f.def.id
		var entry: Dictionary=creatures.get(id,{"first_game":int(data.get("games",0))})
		entry["figures"]=int(entry.get("figures",0))+1
		if not seen.has(id):
			entry["expeditions"]=int(entry.get("expeditions",0))+1
			seen[id]=true
		creatures[id]=entry
	for event in c.history:
		var e:=event.data
		if event.type=="cast_result":
			var caster:=c.state.figure(int(e.get("id",-1)))
			if caster==null or caster.original_side!=side:
				continue
			var id:=str(e.get("spell",""))
			if id.is_empty():
				continue
			var entry: Dictionary=spells.get(id,{})
			entry["attempts"]=int(entry.get("attempts",0))+1
			entry["successes"]=int(entry.get("successes",0))+int(bool(e.get("success",false)))
			spells[id]=entry
		elif event.type=="out_of_action":
			var target:=c.state.figure(int(e.get("id",-1)))
			var attacker:=c.state.figure(int(e.get("by",-1)))
			if target==null or attacker==null or attacker.original_side!=side or target.original_side==side or not creatures.has(target.def.id):
				continue
			if target.def.role!="creature" and target.original_side>=0:
				continue
			var entry: Dictionary=creatures[target.def.id]
			entry["defeated"]=int(entry.get("defeated",0))+1
	data[KEY]=journal


static func item_counts(data: Dictionary) -> Dictionary:
	var counts: Dictionary={}
	for item: Dictionary in data.get("loot",[]):
		var id:=CampaignInventory.item_id(item)
		if not id.is_empty():
			counts[id]=int(counts.get(id,0))+1
	return counts
