class_name Spellcatcher
extends RefCounted
## Automatic no-empowerment interception policy for development playtests.
const ITEM := "gear_pd_spellcatcher"


static func intercept(c: GameController,t: Figure,spell: String) -> bool:
	if t==null or not t.in_play() or spell not in ["elemental_bolt","bone_dart","poison_dart","scatter_shot","elemental_ball"]:
		return false
	if t.spell_effects.has("plane_walk") or ScenarioNull.muted(t):
		return false
	if _attempt(c,t,20,spell):
		return true
	# Prefer the target; then eligible allies in stable figure order.
	for f in c.state.figures:
		if f==t or f.side!=t.side or not f.in_play() or f.ring_side!=t.ring_side or f.spell_effects.has("plane_walk"):
			continue
		if ActiveGear.ready(f,ITEM) and Shooting.distance(f,t)<=2.0 and _attempt(c,f,22,spell):
			return true
	return false


static func _attempt(c: GameController,f: Figure,tn: int,spell: String) -> bool:
	if not ActiveGear.ready(f,ITEM):
		return false
	var raw:=c.dice.d20()
	var mod:=f.effective_will()+f.roll_penalty()+MagicEquipment.bonus(f,"resistance")
	var success:=StatRoll.succeeds(raw,mod,tn)
	if success:
		ActiveGear.spend(f,ITEM)
	c.emit("creature_test",{"id":f.id,"trait":"spellcatcher","roll":raw,"success":success,"tn":tn,"spell":spell})
	return success
