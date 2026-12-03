class_name PerilousGear
extends RefCounted
const BLADE:="gear_pd_barbarian_blade"
const SWORD:="gear_pd_wounding_healing"
const TEETH:="gear_pd_manaworm_teeth"
const GLOVES:="gear_pd_glitter_gloves"


static func item(f: Figure,id: String) -> Dictionary:
	for gear: Dictionary in f.items:
		if gear.get("gear","")==id:
			return gear
	return {}


static func equipped(f: Figure,id: String) -> bool:
	if f==null or MagicEquipment.suppressed(f) or f.used_gear.get("pd_lurker_mundane_weapons",false):
		return false
	var g:=item(f,id)
	return not g.is_empty() and g.get("gear_info",{}).get("type","")==f.melee.id and not f.destroyed_weapons.has(f.melee.id)


static func isolated(f: Figure) -> bool:
	if f.battle_ref==null:
		return false
	var s:=f.battle_ref.get_ref() as GameState
	if s==null:
		return false
	for ally in s.figures:
		if ally!=f and ally.in_play() and ally.side==f.side and ally.ring_side==f.ring_side and Shooting.distance(f,ally)<=8.0:
			return false
	return true


static func barbarian_bonus(f: Figure,stat: String,weapon: String) -> int:
	if stat not in ["armour","will","damage"] or not ActiveGear.has(f,BLADE) or not equipped(f,BLADE) or (stat=="damage" and weapon!="two_handed") or not isolated(f):
		return 0
	return 2 if stat=="will" else 1


static func bane_damage(f: Figure,t: Figure,damage: int) -> int:
	for id in ["gear_pd_bane_hand","gear_pd_bane_two_handed"]:
		if equipped(f,id) and item(f,id).get("bane_target","")==t.def.id:
			return damage*2
	return damage


static func reaver_move(f: Figure,speed: int) -> int:
	# Mail-equipped 2e profiles: the sword cannot increase Move above 7.
	if f.def.id in ["knight","templar","marksman"] and ActiveGear.has(f,"gear_pd_reaver_sword") and equipped(f,"gear_pd_reaver_sword"):
		return speed+1 if speed<7 else speed
	return speed


static func move_test_bonus(f: Figure) -> int:
	return 4 if ActiveGear.has(f,"gear_pd_nimblewalk") and not MagicEquipment.suppressed(f) else 0


static func prevent_poison(c: GameController,f: Figure) -> bool:
	if not ActiveGear.has(f,"gear_pd_serpent_circlet") or MagicEquipment.suppressed(f):
		return false
	var raw:=StatRoll.will_raw(c,f,14,f.effective_will()+f.roll_penalty())
	var success:=StatRoll.succeeds(raw,f.effective_will()+f.roll_penalty(),14)
	c.emit("creature_test",{"id":f.id,"trait":"serpent_circlet","roll":raw,"success":success})
	return success


static func choices(c: GameController) -> Array[String]:
	var out: Array[String]=[]
	var f:=c.state.active()
	if f==null or not c.can_act() or Contact.in_combat(c.state.figures,f) or MagicEquipment.suppressed(f):
		return out
	if equipped(f,SWORD) and item(f,SWORD).get("healing_loaded",true) and f.health<f.def.health:
		out.append("pd_sword_heal")
	if ActiveGear.has(f,TEETH):
		out.append("pd_manaworm_teeth")
	if ActiveGear.has(f,GLOVES):
		for t in c.state.figures:
			if t.in_play() and t.ring_side==f.ring_side and not t.spell_effects.has("plane_walk") and Shooting.distance(f,t)<=4.0 and IllusionRules.visible_to(c.state.figures,f,t):
				out.append("pd_glow_"+str(t.id))
	return out


static func command(c: GameController,key: String,_args: Dictionary) -> Variant:
	if key not in ["pd_sword_heal","pd_manaworm_teeth"] and not key.begins_with("pd_glow_"):
		return null
	if not choices(c).has(key):
		return false
	var f:=c.state.active()
	if key=="pd_sword_heal":
		# May replace compulsory movement; consumes the loaded dose.
		if f.moves_taken==0:
			c.spend_move(f)
		else:
			c._spend(f)
		item(f,SWORD)["healing_loaded"]=false
		c._magic._heal(f,2)
	elif key=="pd_manaworm_teeth":
		c._spend(f)
		f.items.erase(item(f,TEETH))
		PerilousCreatureTraits.dispel(c,f)
	else:
		c._spend(f)
		var t:=c.state.figure(int(key.trim_prefix("pd_glow_")))
		t.spell_effects["glow"]=true
		c.emit("spell_effect",{"id":t.id,"spell":"glow"})
	c.emit("gear_used",{"id":f.id,"gear":key})
	return true
