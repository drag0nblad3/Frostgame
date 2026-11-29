class_name CombatPrediction
extends RefCounted
## Distribution of the initial opposed rolls, not a simulation of subsequent
## reaction choices, weapon changes, damage absorption or triggered effects.
## No dice consumption, figure writes, or repeated sight queries.

const OUTCOMES:=400


static func estimate(s: GameState,a: Figure,b: Figure,key: String,defence: Variant=null) -> Dictionary:
	if a==null or b==null or key not in ["fight","shoot","ammo_shot","wraith_shot"]:
		return {}
	var melee:=key=="fight"
	if (melee and (a.melee==null or b.melee==null)) or (not melee and a.ranged==null):
		return {}
	var wins:=0
	var ties:=0
	var dealt:=0
	var received:=0
	var hurt_target:=0
	var hurt_actor:=0
	var lethal_target:=0
	var lethal_actor:=0
	var mods:=Vector2i.ZERO
	if melee:
		mods=Melee.opposed_modifiers(s.figures,a,b)
	elif defence==null:
		defence=Shooting.defence_modifier(s.board,a,b,key=="wraith_shot")
	for ar in range(1,21):
		for br in range(1,21):
			var attack:=0
			var counter:=0
			if melee:
				var result:=Melee.resolve_rolls(s.figures,a,b,ar,br,s.critical_hits,mods)
				attack=int(result["b_dmg"])
				counter=int(result["a_dmg"])
				wins+=1 if int(result["winner"])==a.id else 0
				ties+=1 if int(result["winner"])<0 else 0
			else:
				var result:=Shooting.resolve_rolls(s.board,a,b,ar,br,s.critical_hits,s.storm_penalty,key=="wraith_shot",key=="ammo_shot",defence)
				attack=int(result["dmg"])
			dealt+=attack
			received+=counter
			hurt_target+=1 if attack>0 else 0
			hurt_actor+=1 if counter>0 else 0
			lethal_target+=1 if attack>=b.health else 0
			lethal_actor+=1 if counter>=a.health else 0
	return {"outcomes":OUTCOMES,"wins":wins,"ties":ties,"hurt_target":hurt_target,"hurt_actor":hurt_actor,"lethal_target":lethal_target,"lethal_actor":lethal_actor,"mean_dealt":float(dealt)/OUTCOMES,"mean_received":float(received)/OUTCOMES}


static func percent(count: int) -> int:
	return roundi(100.0*float(count)/OUTCOMES)


static func describe(p: Dictionary,melee: bool,random_target: bool) -> String:
	if p.is_empty():
		return ""
	var line:="Initial rolls"
	if random_target:
		line+=" (if the shot selects this figure)"
	elif melee:
		line+=" (current weapons)"
	line+=": "
	if melee:
		line+="Win %d%% · Tie %d%%\n"%[percent(p["wins"]),percent(p["ties"])]
	line+="Damage %d%% · Avg %.1f · Lethal damage %d%%"%[percent(p["hurt_target"]),p["mean_dealt"],percent(p["lethal_target"])]
	if melee:
		line+="\nCounter-damage %d%% · Avg %.1f · Lethal damage %d%%"%[percent(p["hurt_actor"]),p["mean_received"],percent(p["lethal_actor"])]
	return line+"\nBefore reactions, weapon changes, shields and special effects."
