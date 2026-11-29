class_name CampaignComparison
extends RefCounted
## Read-only comparisons of recruitment profiles and prospective loadouts.
const STATS:=["move","fight","shoot","armour","will","health"]
const SHORT:=["M","F","S","A","W","H"]


static func recruit_text(p: CampaignProgress,db: FigureDb,id: String,baseline: String="") -> String:
	if p.data.is_empty() or not db.available(id):
		return ""
	var f:=db.get_def(id)
	var cost:=p.recruitment_cost(id,db)
	var stats:=PackedStringArray()
	for i in STATS.size():
		stats.append("%s %d"%[SHORT[i],int(f.get(STATS[i]))])
	var text:="%s · %s · %d gc\n%s"%[f.name,"Specialist" if f.specialist else f.role.capitalize(),cost,"  ".join(stats)]
	var gear:=PackedStringArray()
	for w in f.weapons:
		gear.append(w.name+(" %.0f″%s"%[w.range_in," / reload" if w.needs_reload else ""] if w.is_ranged() else ""))
	if f.shield:
		gear.append("Shield")
	if not gear.is_empty():
		text+="\nEquipment: "+", ".join(gear)
	if not f.traits.is_empty():
		text+="\nTraits: "+", ".join(f.traits).replace("_"," ")
	if not baseline.is_empty() and db.available(baseline):
		var other:=db.get_def(baseline)
		var diff:=PackedStringArray()
		for i in STATS.size():
			var delta:=int(f.get(STATS[i]))-int(other.get(STATS[i]))
			if delta!=0:
				diff.append("%s %+d"%[SHORT[i],delta])
		text+="\nVersus %s: %s · %+d gc"%[other.name,", ".join(diff) if not diff.is_empty() else "same base stats",cost-p.recruitment_cost(baseline,db)]
		text+="\nBase profiles only; no existing injuries or magic gear."
	if p.can_hire(id,db):
		text+="\nAfter hiring: %d gc remaining"%(int(p.data["gold"])-cost)
	else:
		text+="\nRecruitment unavailable."
		if int(p.data["gold"])<cost:
			text+=" Need %d more gc."%(cost-int(p.data["gold"]))
		elif RedKingCampaign.economy_locked(p.data):
			text+=" Campaign economy locked."
		elif not CampaignSuccession.living_wizard(p.data):
			text+=" Resolve wizard succession."
		else:
			text+=" Check roster limits, specialist slots and special prerequisites."
	return text


static func loadout_text(d: Dictionary,owner: int,db: FigureDb) -> String:
	if owner<0:
		return "Vault"
	if owner>=d.get("units",[]).size():
		return "Unavailable recipient"
	var unit: Dictionary=d["units"][owner]
	var items:=PackedStringArray()
	var catalog:=CampaignInventory.catalog()
	for item in CampaignInventory.loadout(d,owner):
		var info: Dictionary=catalog.get(CampaignInventory.item_id(item),{})
		items.append(str(info.get("name",CampaignInventory.item_id(item))))
	var used:=items.size()
	if CasterLoadout.is_caster(unit["type"]):
		used=int(CasterLoadout.carried(d,unit)["slots"])
	return "%s · %d/%d slots · %s"%[CampaignIdentity.name_of(unit),used,CampaignInventory.slots(unit,db),", ".join(items) if not items.is_empty() else "No magic items"]


static func assignment(d: Dictionary,index: int,owner: int,db: FigureDb) -> String:
	if index<0 or index>=d.get("loot",[]).size():
		return ""
	var previous:=int(d["loot"][index].get("owner",-1))
	if owner==previous:
		return "Currently assigned: "+loadout_text(d,owner,db)
	var proposed:=d.duplicate(true)
	if not CampaignInventory.assign_item(proposed,index,owner,db):
		return "Assignment not permitted."
	var text:="Before: "+loadout_text(d,owner,db)+"\nAfter: "+loadout_text(proposed,owner,db)
	if previous>=0:
		text+="\nPrevious owner after transfer: "+loadout_text(proposed,previous,db)
	return text
