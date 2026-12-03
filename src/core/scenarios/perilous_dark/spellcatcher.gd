class_name Spellcatcher
extends RefCounted
## Optional pre-shot intercept; the pending attack contains only plain data.
const ITEM := "gear_pd_spellcatcher"
const PENDING := "pd_spellcatcher_offer"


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
	var mod:=f.effective_will()+f.roll_penalty()+MagicEquipment.bonus(f,"resistance")
	var raw:=StatRoll.will_raw(c,f,tn,mod)
	var success:=StatRoll.succeeds(raw,mod,tn)
	var needed:=maxi(0,tn-raw-mini(mod,10))
	var spent:=0
	if not success and raw!=1 and f.def.role in ["wizard","apprentice"] and needed<=2 and needed<f.health+PowerPool.available(f,spell):
		var power:=PowerPool.spend(f,needed,spell)
		spent=needed-power
		c._hurt(f,spent,f,false)
		success=StatRoll.succeeds(raw,mod,tn,needed)
	if success:
		ActiveGear.spend(f,ITEM)
	c.emit("creature_test",{"id":f.id,"trait":"spellcatcher","roll":raw,"success":success,"tn":tn,"spell":spell,"spent":spent})
	return success


static func pending(c: GameController) -> Dictionary:
	var p: Dictionary=c.state.scenario_data.get(PENDING,{})
	return p if p.get("offered",false) else {}


static func offer(c: GameController,t: Figure,spell: String,attack: Dictionary) -> bool:
	if t==null or not t.in_play() or t.spell_effects.has("plane_walk") or ScenarioNull.muted(t):
		return false
	if spell not in ["elemental_bolt","bone_dart","poison_dart","scatter_shot","elemental_ball"]:
		return false
	var ids: Array[int]=[]
	if ActiveGear.ready(t,ITEM):
		ids.append(t.id)
	for f in c.state.figures:
		if f!=t and f.in_play() and f.ring_side==t.ring_side and not f.spell_effects.has("plane_walk") and ActiveGear.ready(f,ITEM) and Shooting.distance(f,t)<=2.0 and (f.side==t.side or c.state.human_controls(f.side)):
			ids.append(f.id)
	while not ids.is_empty():
		var f:=c.state.figure(ids.pop_front())
		var tn:=20 if f==t else 22
		if c.state.human_controls(f.side):
			c.state.scenario_data[PENDING]={"target":t.id,"spell":spell,"attack":attack,"queue":ids,"owner":f.id,"tn":tn,"offered":true}
			c.emit("spellcatcher_offer",{"id":f.id,"target":t.id,"tn":tn,"spell":spell})
			return true
		if _attempt(c,f,tn,spell):
			return true
	return false


static func command(c: GameController,key: String,_args: Dictionary) -> Variant:
	if key not in ["pd_catch_yes","pd_catch_no"]:
		return null
	var p:=pending(c)
	if p.is_empty():
		return false
	var f:=c.state.figure(int(p["owner"]))
	if f==null or not c.state.human_controls(f.side):
		return false
	p["offered"]=false
	if key=="pd_catch_yes" and ActiveGear.ready(f,ITEM):
		c._magic.resistance.attempt(f,int(p["tn"]),_answer_roll.bind(c,f),0,false,str(p["spell"]))
	else:
		_advance(c)
	return true


static func _answer_roll(success: bool,c: GameController,f: Figure) -> void:
	if success and ActiveGear.spend(f,ITEM):
		_complete(c,true)
	else:
		_advance(c)


static func _advance(c: GameController) -> void:
	var p: Dictionary=c.state.scenario_data[PENDING]
	while not p["queue"].is_empty():
		var f:=c.state.figure(int(p["queue"].pop_front()))
		if f==null or not f.in_play() or not ActiveGear.ready(f,ITEM):
			continue
		var tn:=20 if f.id==int(p["target"]) else 22
		if c.state.human_controls(f.side):
			p["owner"]=f.id
			p["tn"]=tn
			p["offered"]=true
			c.emit("spellcatcher_offer",{"id":f.id,"target":p["target"],"tn":tn,"spell":p["spell"]})
			return
		if _attempt(c,f,tn,str(p["spell"])):
			_complete(c,true)
			return
	_complete(c,false)


static func _complete(c: GameController,caught: bool) -> void:
	var p: Dictionary=c.state.scenario_data[PENDING]
	c.state.scenario_data.erase(PENDING)
	if not caught:
		SpellResolution.resume_missile(c._magic,p["attack"])
	if not c.awaiting_reaction():
		SpellResolution.continue_scatter(c._magic)
	c._magic.advance_shatter()
