class_name PerilousAttackGear
extends RefCounted
## A declared alternative attack is resolved by the ordinary fate-combat
## pipeline, including its reaction offers. Never modify a shared WeaponDef.
const HELMET:="gear_pd_horned_helmet"
const CROSSBOW:="gear_pd_vampiric_crossbow"
const CHARGED:="pd_helmet_entered"
const HEADBUTT:="pd_helmet_attack"
const BLOOD:="pd_vampiric_attack"


static func moved(c: GameController,f: Figure,engaged: bool) -> void:
	if not engaged and f.in_play() and ActiveGear.has(f,HELMET) and Contact.in_combat(c.state.figures,f):
		f.used_gear[CHARGED]=true


static func reset(f: Figure) -> void:
	f.used_gear.erase(CHARGED)
	f.used_gear.erase(HEADBUTT)
	f.used_gear.erase(BLOOD)


static func helmet(f: Figure) -> bool:
	return f.used_gear.get(HEADBUTT,false) and not MagicEquipment.suppressed(f)


static func blood(f: Figure) -> bool:
	return f.used_gear.get(BLOOD,false) and not MagicEquipment.suppressed(f)


static func can_helmet(c: GameController,id: int) -> bool:
	var f:=c.state.active()
	return f!=null and f.used_gear.get(CHARGED,false) and f.moves_taken>0 and ActiveGear.has(f,HELMET) and not MagicEquipment.suppressed(f) and c.can_fight(id)


static func can_blood(c: GameController,id: int) -> bool:
	var f:=c.state.active()
	return f!=null and f.health>2 and f.ranged!=null and f.ranged.id=="crossbow" and ActiveGear.has(f,CROSSBOW) and not MagicEquipment.suppressed(f) and not f.used_gear.get("pd_lurker_mundane_weapons",false) and c.can_shoot(id)


static func choices(c: GameController) -> Array[String]:
	var out: Array[String]=[]
	var f:=c.state.active()
	if f==null or not (ActiveGear.has(f,HELMET) or ActiveGear.has(f,CROSSBOW)):
		return out
	for t in c.state.figures:
		if not t.in_play() or t.side==f.side:
			continue
		if can_helmet(c,t.id):
			out.append("pd_helmet_fight_"+str(t.id))
		if can_blood(c,t.id):
			out.append("pd_vampire_shot_"+str(t.id))
	return out


static func command(c: GameController,key: String,_args: Dictionary) -> Variant:
	if key.begins_with("pd_helmet_fight_"):
		var target:=int(key.trim_prefix("pd_helmet_fight_"))
		if not can_helmet(c,target):
			return false
		var f:=c.state.active()
		f.used_gear[HEADBUTT]=true
		if not ControllerCombat.fight(c,target):
			f.used_gear.erase(HEADBUTT)
			return false
		return true
	if key.begins_with("pd_vampire_shot_"):
		var target:=int(key.trim_prefix("pd_vampire_shot_"))
		if not can_blood(c,target):
			return false
		var f:=c.state.active()
		var t:=c.state.figure(target)
		# Pay only after Beauty authorization, not when selecting a target.
		c._magic.beauty.authorize(f,ShotTarget.participants(c.state.figures,t),authorized.bind(c,f,t))
		return true
	return null


static func authorized(c: GameController,f: Figure,t: Figure) -> void:
	if not f.in_play() or not t.in_play() or f.health<=2:
		return
	c._hurt(f,2,f,false)
	if not f.in_play():
		return
	# Wounding from the cost cannot revoke the shot already declared.
	f.actions_left=maxi(1,f.actions_left)
	f.used_gear[BLOOD]=true
	c.emit("gear_used",{"id":f.id,"gear":CROSSBOW,"target":t.id})
	ControllerCombat._shoot_authorized(c,f,t)
