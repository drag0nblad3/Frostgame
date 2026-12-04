class_name PerilousRewards
extends RefCounted
const PATH:="res://data/expansions/perilous_dark/treasure.json"
const TABLE:=["orb_plinth","bane","rat_flute","wounding_healing","serpent_circlet","glitter_gloves","horned_helmet","dancing_blade","vampiric_crossbow","persistence","mindstone","manaworm_teeth","spellcatcher","whitestar","command_ring","nimblewalk","barbarian_blade","tyco_block","staff_ring","werewolf_book"]
const ISHER:=["gear_pd_vampiric_crossbow","gear_pd_wounding_healing"]
const PLINTH:="gear_pd_orb_plinth"
const MINDSTONE:="gear_pd_mindstone"
static var _catalog: Dictionary={}


static func catalog() -> Dictionary:
	if _catalog.is_empty():
		_catalog=JsonFile.read(PATH)
	return _catalog


static func bane_target(raw: int) -> String:
	if raw<=3:
		return "wraith"
	if raw<=6:
		return "vampire"
	if raw<=10:
		return "frost_giant"
	if raw<=13:
		return "giant_worm"
	if raw<=17:
		return "snow_troll"
	return "werewolf"


static func award(d: Dictionary,id: String,dice: Dice) -> bool:
	if not ContentProfile.from_campaign(d).rule("pd_solo"):
		return false
	var item: Dictionary={"kind":"gear","gear":id,"owner":-1}
	if id=="gear_pd_bane":
		id="gear_pd_bane_hand" if dice.d20()<=14 else "gear_pd_bane_two_handed"
		item["gear"]=id
		item["bane_target"]=bane_target(dice.d20())
	if not catalog().has(id) and not MagicEquipment.ARM_TABLE.has(id):
		return false
	if id==MINDSTONE:
		item["power_left"]=4
	if id=="gear_pd_wounding_healing":
		item["healing_loaded"]=true
	d["loot"].append(item)
	var name:=str(CampaignInventory.catalog()[id]["name"])
	if item.has("bane_target"):
		name+=" — "+str(item["bane_target"]).replace("_"," ").capitalize()
	d["last_report"].append("Expedition reward: "+name)
	return true


static func choices(d: Dictionary,entry: Dictionary) -> Array[String]:
	var out: Array[String]=[]
	if not entry.get("pd_exchange",false) or not ContentProfile.from_campaign(d).rule("pd_solo"):
		return out
	var used: Array=d.get("pd_reward_used",[])
	if not used.has("random"):
		out.append("random")
	if entry.get("pd_scenario","")==IshersWeaponShop.ID:
		for id in ISHER:
			if not used.has(id):
				out.append(id)
	if entry.get("pd_scenario","")==DogDays.ID and not used.has("arms"):
		out.append_array(MagicEquipment.ARM_TABLE)
	return out


static func exchange(d: Dictionary,id: String,dice: Dice) -> bool:
	var queue: Array=d.get("pending_treasure",[])
	if queue.is_empty() or not choices(d,queue[0]).has(id):
		return false
	var reward: String="gear_pd_"+TABLE[dice.d20()-1] if id=="random" else id
	if not award(d,reward,dice):
		return false
	var used: Array=d.get("pd_reward_used",[])
	used.append("arms" if MagicEquipment.ARM_TABLE.has(id) else id)
	d["pd_reward_used"]=used
	queue.pop_front()
	return true


static func owns_plinth(d: Dictionary) -> bool:
	for item: Dictionary in d.get("loot",[]):
		if item.get("gear","")==PLINTH:
			return true
	return false


static func recharge(d: Dictionary,dice: Dice,report: Array[String]) -> void:
	if not owns_plinth(d) or LinkedExpeditions.active(d):
		return
	# One plinth, one unattended orb. Stable inventory order if several qualify.
	for i in d["loot"].size():
		var item: Dictionary=d["loot"][i]
		if item.get("gear","") not in [PowerPool.ORB,MINDSTONE] or int(item.get("owner",-1))>=0 or PowerPool.remaining(item)>=8:
			continue
		var raw:=dice.d20()
		if raw==1:
			d["loot"].remove_at(i)
			report.append("Orb plinth: the orb cracked and was destroyed.")
		elif raw>=11:
			item["power_left"]=PowerPool.remaining(item)+1
			report.append("Orb plinth: restored one charge.")
		else:
			report.append("Orb plinth: no charge restored.")
		break


static func refill_choices(d: Dictionary,index: int) -> Array[int]:
	var out: Array[int]=[]
	var loot: Array=d.get("loot",[])
	if index<0 or index>=loot.size() or RaggedWarbands.active(d):
		return out
	var sword: Dictionary=loot[index]
	if sword.get("gear","")!="gear_pd_wounding_healing" or sword.get("healing_loaded",true) or sword.get("ragged_sealed",false):
		return out
	for i in loot.size():
		var vial: Dictionary=loot[i]
		if vial.get("potion","")=="healing" and not vial.get("ragged_sealed",false):
			out.append(i)
	return out


static func refill_sword(d: Dictionary,index: int,potion: int) -> bool:
	if not refill_choices(d,index).has(potion):
		return false
	if index<0 or potion<0 or index>=d["loot"].size() or potion>=d["loot"].size() or index==potion:
		return false
	var sword: Dictionary=d["loot"][index]
	var vial: Dictionary=d["loot"][potion]
	if sword.get("gear","")!="gear_pd_wounding_healing" or sword.get("healing_loaded",true) or vial.get("potion","")!="healing":
		return false
	sword["healing_loaded"]=true
	d["loot"].remove_at(potion)
	return true
