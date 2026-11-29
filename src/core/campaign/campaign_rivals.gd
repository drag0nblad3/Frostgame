class_name CampaignRivals
extends RefCounted
## Optional recurring opponent for the standard treasure expedition. Nested
## campaign data is saved atomically with the player and never shares their loot.
const SCENARIO:="treasure_skirmish"
const OPTION:="persistent_rivals"
const KEY:="rival_campaign"
const NAMES:=["The Ashen Covenant","The Hollow Lanterns","The Pale Court","The Black Bell"]


static func enabled(data: Dictionary,scenario: String) -> bool:
	return bool(data.get(OPTION,false)) and scenario==SCENARIO and not RedKingCampaign.active(data)


static func prepare(data: Dictionary,source: Dictionary,db: FigureDb) -> bool:
	if not enabled(data,str(source.get("id",""))) or source.get("warbands",[]).size()!=2:
		return false
	var authored: Dictionary=source["warbands"][1]
	var rival:=CampaignProgress.new()
	rival.data=data.get(KEY,{})
	if rival.data.is_empty() or not CampaignSuccession.living_wizard(rival.data) or rival.deployment()["figures"].is_empty():
		var number:=int(data.get("rival_generation",0))
		var roster:=authored.duplicate(true)
		roster["school"]=str(authored.get("school",authored["name"])).to_lower()
		roster["name"]=NAMES[number%NAMES.size()]+(" %d"%(1+floori(float(number)/NAMES.size())) if number>=NAMES.size() else "")
		roster["gold"]=0
		rival.start(roster,db.content_profile)
		for unit: Dictionary in rival.data["units"]:
			unit["personal_name"]="Rival "+CampaignIdentity.name_of(unit)
		data["rival_generation"]=number+1
		data[KEY]=rival.data
	var deployment:=rival.deployment()
	var entries: Array=deployment["figures"]
	if entries.size()>authored["figures"].size() or entries.is_empty():
		return false
	# Preserve authored enemy deployment slots (not the player's south edge).
	for i in entries.size():
		entries[i]["at"]=authored["figures"][i]["at"].duplicate()
	source["warbands"][1]=deployment
	return true


static func settle(data: Dictionary,c: GameController,scenario: String,db: FigureDb) -> bool:
	if not enabled(data,scenario) or not c.state.over:
		return false
	var stored: Dictionary=data.get(KEY,{})
	if stored.is_empty() or c.state.side_names.size()!=2 or c.state.side_names[1]!=stored["name"]:
		return false
	# Never settle an authored opponent or a battle already counted.
	if int(stored.get("player_game",-1))==int(data.get("games",0)):
		return false
	var deployed:=false
	for f in c.state.figures:
		if f.original_side==1 and f.campaign_id>=0:
			if f.campaign_id>=stored["units"].size():
				return false
			deployed=true
	if not deployed:
		return false
	var rival:=CampaignProgress.new()
	rival.data=stored.duplicate(true)
	# Isolate the opponent's post-battle rolls from the player's reward stream.
	var dice:=Dice.new(hash([c.dice._rng.state,stored["name"],stored["games"]]))
	if not rival.settle(c,dice,1):
		return false
	while not rival.data.get("pending_treasure",[]).is_empty():
		if not rival.resolve_treasure(false,dice):
			return false
	_prepare_next(rival,db)
	rival.data["player_game"]=int(data.get("games",0))
	data[KEY]=rival.data
	return true


static func _prepare_next(rival: CampaignProgress,db: FigureDb) -> void:
	if not CampaignSuccession.living_wizard(rival.data):
		return
	# Modest, predictable progression; all costs/caps use existing rules.
	var spells: Array=rival.data["spells"].keys()
	spells.sort()
	if not spells.is_empty():
		rival.improve_spell(str(spells[int(rival.data["games"])%spells.size()]))
	rival.improve_stat("health",db)
	var living:=0
	for unit: Dictionary in rival.data["units"]:
		if not unit.get("dead",false) and not unit.get("dismissed",false):
			living+=1
	if living<7:
		if rival.hire("apprentice",db):
			living+=1
		while living<7 and rival.hire("thug",db):
			living+=1
	for i in rival.data["loot"].size():
		var item: Dictionary=rival.data["loot"][i]
		if not CampaignInventory.is_item(item) or int(item.get("owner",-1))>=0:
			continue
		for unit: Dictionary in rival.data["units"]:
			if unit.get("dead",false) or unit.get("dismissed",false):
				continue
			if CampaignInventory.assign_item(rival.data,i,int(unit["id"]),db):
				break


static func summary(data: Dictionary) -> String:
	var rival: Dictionary=data.get(KEY,{})
	if rival.is_empty():
		return "A recurring rival will be introduced in the next standard treasure skirmish."
	var alive:=0
	var resting:=0
	for unit: Dictionary in rival.get("units",[]):
		if unit.get("dead",false) or unit.get("dismissed",false):
			continue
		alive+=1
		resting+=int(int(unit.get("miss",0))>0)
	return "%s · Level %d · %d encounters · %d members (%d resting)"%[rival["name"],int(rival["level"]),int(rival["games"]),alive,resting]+("\nTheir wizard has fallen; a new rival will emerge." if not CampaignSuccession.living_wizard(rival) else "")
