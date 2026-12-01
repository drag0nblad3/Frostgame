class_name ExpeditionPotions
extends RefCounted
## A revealed potion remains an investigation token (not loot or a valid
## Telekinesis target) until it is picked up or drunk. The plain-data site
## record prevents repeat rolls and survives battle snapshots.
static func sites(s: GameState) -> Dictionary:
	return s.scenario_data.get("pd_potion_sites",{})


static func known(s: GameState,t: TreasureToken) -> bool:
	return t!=null and sites(s).has(t.id)


static func roll(dice: Dice) -> String:
	var raw:=dice.d20()
	return CampaignInventory.LESSER[raw-1] if raw<=18 else CampaignInventory.GREATER[floori((dice.d20()-1)/2.0)]


static func reveal(c: GameController,f: Figure,t: TreasureToken,id: String,free_drink: bool=false) -> void:
	var d:=sites(c.state)
	d[t.id]={"potion":id,"free_drink":free_drink}
	c.state.scenario_data["pd_potion_sites"]=d
	c.emit("expedition_potion_found",{"id":f.id,"treasure":t.id,"potion":id})


static func has_slot(f: Figure) -> bool:
	if f.def.role=="creature" or f.def.traits.has("animal"):
		return false
	if f.def.role not in ["wizard","apprentice"]:
		return f.items.is_empty()
	var weapons: Array[String]=[]
	for w in f.def.weapons:
		if w.id not in ["natural","unarmed","dagger"] and not f.destroyed_weapons.has(w.id):
			weapons.append(w.id)
	var used:=CasterLoadout.weapon_slots(weapons)
	for item in f.items:
		# Equipped magical weapons already occupy their weapon slot.
		if str(item.get("gear_info",{}).get("type","")) not in weapons:
			used+=1
	return used<(5 if f.def.role=="wizard" else 4)


static func reachable(c: GameController,t: TreasureToken) -> bool:
	var f:=c.state.active()
	return PerilousDarkHooks.active(c.state) and f!=null and f.in_play() and f.side==0 and t!=null and known(c.state,t) and t.on_ground() and not IllusionRules.phantom(f) and not f.spell_effects.has("plane_walk") and not Contact.in_combat(c.state.figures,f) and not c.awaiting_reaction() and c.state.pending_cast.is_empty() and TreasureRules.in_reach(c.state,f,t,Figure.BASE_RADIUS+TreasureRules.TOKEN_RADIUS+0.01)


static func choices(c: GameController) -> Array[String]:
	var out: Array[String]=[]
	if not PerilousDarkHooks.active(c.state) or sites(c.state).is_empty():
		return out
	var f:=c.state.active()
	for id in sites(c.state):
		var token:=c.state.treasure(int(id))
		if not reachable(c,token):
			continue
		var item: Dictionary=sites(c.state)[id]
		if has_slot(f):
			out.append("pd_take_potion_"+str(id))
		if item["free_drink"] and item["potion"]=="healing" and f.health<f.def.health:
			out.append("pd_drink_potion_"+str(id))
	return out


static func command(c: GameController,key: String,_args: Dictionary) -> Variant:
	var drink:=key.begins_with("pd_drink_potion_")
	if not drink and not key.begins_with("pd_take_potion_"):
		return null
	if not choices(c).has(key):
		return false
	var id:=int(key.trim_prefix("pd_drink_potion_" if drink else "pd_take_potion_"))
	var token:=c.state.treasure(id)
	var f:=c.state.active()
	var item: Dictionary=sites(c.state)[id]
	if drink:
		c._magic._heal(f,5)
		c.emit("potion_used",{"id":f.id,"target":f.id,"potion":"healing"})
	else:
		f.items.append({"potion":item["potion"],"pd_discovered":true})
	c.emit("expedition_potion_collected",{"id":f.id,"treasure":id,"potion":item["potion"],"drunk":drink})
	sites(c.state).erase(id)
	c._loot.lose(token)
	return true


static func settle(data: Dictionary,c: GameController,side: int,report: Array) -> void:
	if not PerilousDarkHooks.active(c.state):
		return
	for f in c.state.figures:
		if f.original_side!=side or f.campaign_id<0 or not f.exited:
			continue
		for item in f.items:
			if item.get("pd_discovered",false):
				data["loot"].append({"kind":"potion","potion":item["potion"],"owner":-1})
				report.append("Recovered potion: "+str(item["potion"]).replace("_"," ").capitalize())
