class_name CampaignChronicle
extends RefCounted
## Settled-expedition history and career counters. Recorded only after a
## successful settlement, including the optional Mindscape; no dice access.
const LIMIT:=80


static func record(data: Dictionary,c: GameController,side: int,before: Dictionary) -> void:
	var units: Dictionary={}
	for unit: Dictionary in data.get("units",[]):
		units[int(unit["id"])]=unit
	var participants: Dictionary={}
	for f in c.state.figures:
		if f.original_side!=side or not units.has(f.campaign_id):
			continue
		var unit: Dictionary=units[f.campaign_id]
		var career: Dictionary=unit.get("career",{})
		unit["career"]=career
		increment(career,"battles")
		if f.out_of_action:
			increment(career,"knocked_out")
		participants[f.id]=unit
	for event in c.history:
		var d:=event.data
		if event.type=="treasure_pickup" and participants.has(int(d.get("id",-1))):
			increment(participants[int(d["id"])]["career"],"pickups")
		elif event.type=="out_of_action" and participants.has(int(d.get("by",-1))):
			var victim:=c.state.figure(int(d.get("id",-1)))
			if victim!=null and victim.original_side!=side:
				increment(participants[int(d["by"])]["career"],"takedowns")
	var titles:=PackedStringArray()
	for unit: Dictionary in participants.values():
		var title:=CampaignAppearance.award_title(unit)
		if not title.is_empty():
			titles.append(CampaignIdentity.name_of(unit)+" "+title)
	var losses:=PackedStringArray()
	var down:=PackedStringArray()
	for f in c.state.figures:
		if not participants.has(f.id):
			continue
		var unit: Dictionary=participants[f.id]
		if unit.get("dead",false):
			losses.append(CampaignIdentity.name_of(unit))
		elif f.out_of_action:
			down.append(CampaignIdentity.name_of(unit))
	var history: Array=data.get("chronicle",[])
	var scenario:=c.state.scenario_special if not c.state.scenario_special.is_empty() else c.state.board.id
	history.append({"number":int(data.get("games",0)),"scenario":scenario,"turns":c.state.turn,"result":"draw" if c.state.winner<0 else ("victory" if c.state.winner==side else "defeat"),"secured":c.state.secured_count(side),"xp":int(data.get("xp",0))-int(before.get("xp",0)),"gold":int(data.get("gold",0))-int(before.get("gold",0)),"titles":Array(titles),"losses":Array(losses),"down":Array(down),"pending_rewards":data.get("pending_treasure",[]).size(),"report":data.get("last_report",[]).duplicate()})
	if history.size()>LIMIT:
		history.pop_front()
	data["chronicle"]=history


static func increment(stats: Dictionary,key: String) -> void:
	stats[key]=int(stats.get(key,0))+1


static func summary(data: Dictionary) -> Array[String]:
	var lines: Array[String]=[]
	var history: Array=data.get("chronicle",[])
	for i in range(history.size()-1,-1,-1):
		var e: Dictionary=history[i]
		var title:=str(e.get("scenario","expedition")).replace("_"," ").capitalize()
		if str(e.get("scenario",""))=="red_king_mind":
			title="Mindscape"
		lines.append("%s · %s · %d turns · %d secured · %+d XP · %+d gc"%[title,str(e["result"]).capitalize(),int(e["turns"]),int(e["secured"]),int(e["xp"]),int(e["gold"])])
		if int(e.get("pending_rewards",0))>0:
			lines.append("  Reward choices pending at settlement: %d"%int(e["pending_rewards"]))
		if not e.get("titles",[]).is_empty():
			lines.append("  Earned titles: "+", ".join(e["titles"]))
		if not e.get("losses",[]).is_empty():
			lines.append("  Lost: "+", ".join(e["losses"]))
		if not e.get("down",[]).is_empty():
			lines.append("  Survived after falling: "+", ".join(e["down"]))
	return lines
