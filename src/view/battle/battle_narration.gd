class_name BattleNarration
extends RefCounted
## Short event-grounded headlines. Never infer an intention, invent a roll,
## or inspect subsequent live health to describe an earlier event.


static func headline(e: GameEvent,critical_hits: bool) -> String:
	var d:=e.data
	match e.type:
		"fight":
			if critical_hits and (int(d.get("a_roll",0))==20 or int(d.get("b_roll",0))==20):
				return "CRITICAL CLASH"
			if int(d.get("winner",-1))<0:
				return "LOCKED IN COMBAT"
			if int(d.get("a_dmg",0))+int(d.get("b_dmg",0))>=5:
				return "DEVASTATING BLOW"
			if int(d.get("a_dmg",0))+int(d.get("b_dmg",0))==0:
				return "ARMOUR HOLDS"
		"shoot","spell_shot":
			if int(d.get("dmg",0))>=5:
				return "DEVASTATING HIT"
			if int(d.get("dmg",0))>0:
				return "DIRECT HIT"
		"cast_result":
			if bool(d.get("success",false)):
				if int(d.get("spent",0))>0:
					return "MAGIC AT A COST"
				return "SPELL CAST"
			if int(d.get("failure_damage",0))>0:
				return "MAGIC BACKLASH"
			return "CASTING FAILED"
		"resistance_result":
			return "MAGIC RESISTED" if d.get("success",false) else "RESISTANCE FAILED"
		"out_of_action": return "FIGURE DOWN"
		"treasure_secured": return "TREASURE SECURED"
		"treasure_pickup": return "TREASURE CLAIMED"
		"column_opened": return "GUARDIAN DEFEATED"
		"genie_released": return "THE GENIE AWAKENS"
		"worm_emerges": return "SOMETHING STIRS BELOW"
		"hut_discovered": return "HUT DISCOVERED"
		"terrain_fall": return "FALLING!"
	return ""


static func decorate(e: GameEvent,critical_hits: bool,line: String) -> String:
	var title:=headline(e,critical_hits)
	return line if title.is_empty() or line.is_empty() else title+" · "+line
