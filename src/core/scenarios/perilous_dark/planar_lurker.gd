class_name PlanarLurker
extends RefCounted
const ID:="pd_planar_lurker"
const ABILITIES:=["explosive_demise","magic_absorption","spell_reflection","spell_scatter"]


static func ability(f: Figure,id: String) -> bool:
	return f!=null and f.def.id==ID and f.used_gear.get("pd_lurker_ability","")==id


static func ability_for(raw: int) -> String:
	return ABILITIES[floori((clampi(raw,1,20)-1)/5.0)]


static func cast(c: GameController,success: bool) -> void:
	if PerilousDarkHooks.active(c.state) and success:
		c.state.scenario_data["pd_lurker_casts"]=int(c.state.scenario_data.get("pd_lurker_casts",0))+1


static func casters(s: GameState) -> Array[Figure]:
	var result: Array[Figure]=[]
	for f in s.figures:
		if f.in_play() and f.def.role in ["wizard","apprentice"]:
			result.append(f)
	result.sort_custom(func(a: Figure,b: Figure)->bool:
		var la:=int(s.scenario_data.get("pd_level_%d"%a.original_side,0))-(10 if a.def.role=="apprentice" else 0)
		var lb:=int(s.scenario_data.get("pd_level_%d"%b.original_side,0))-(10 if b.def.role=="apprentice" else 0)
		return la>lb or (la==lb and a.id<b.id))
	return result


static func end_turn(c: GameController) -> void:
	var s:=c.state
	if not PerilousDarkHooks.active(s) or int(s.scenario_data.get("pd_lurker_checked",-1))==s.turn:
		return
	s.scenario_data["pd_lurker_checked"]=s.turn
	var successful:=int(s.scenario_data.get("pd_lurker_casts",0))
	s.scenario_data["pd_lurker_casts"]=0
	var pending:=int(s.scenario_data.get("pd_pending_lurkers",0))
	if pending<=0 or s.over:
		return
	var figures:=casters(s)
	if figures.is_empty():
		return
	var threshold:=figures.size()+successful
	for i in pending:
		var raw:=c.dice.d20()
		if raw>threshold:
			continue
		var first:=figures[0]
		var at:=first.pos+Vector2.RIGHT.rotated(TAU*float(c.dice.pick(8))/8.0)*6.0 if figures.size()==1 else first.pos.lerp(figures[1].pos,0.5)
		var f:=ExpeditionSpawn.near(c,ID,at,3.0)
		if f==null:
			continue
		var power:=ability_for(c.dice.d20())
		f.used_gear["pd_lurker_ability"]=power
		s.scenario_data["pd_pending_lurkers"]=int(s.scenario_data["pd_pending_lurkers"])-1
		c.emit("creature_test",{"id":f.id,"trait":power,"roll":raw,"success":true})


static func magic_damage(f: Figure,magical: bool,amount: int) -> int:
	return floori(amount*0.5) if f.def.id==ID and magical else amount


static func after_damage(c: GameController,t: Figure,magical: bool,was_alive: bool) -> void:
	if not magical or not was_alive or t.in_play() or not t.out_of_action or not ability(t,"explosive_demise") or t.used_gear.get("pd_lurker_exploded",false):
		return
	t.used_gear["pd_lurker_exploded"]=true
	c.emit("creature_test",{"id":t.id,"trait":"explosive_demise","success":true})
	for other: Figure in c.state.figures.duplicate():
		if other!=t and other.in_play() and other.ring_side==t.ring_side and Shooting.distance(t,other)<=4.0:
			# Opposed environmental magic attack: no source attack action or
			# targeting restriction. Attribute damage to the defeated lurker.
			var ar:=c.dice.d20()
			var dr:=c.dice.d20()
			var attack:=ar+4
			var defence:=dr+mini(10,other.effective_fight()+other.roll_penalty()+other.shooting_defence_penalty())
			var won:=attack>defence
			if c.state.critical_hits:
				won=dr!=20 and (ar==20 or won)
			var damage:=Damage.amount(attack,0,other.effective_armour(),ar,c.state.critical_hits and not other.def.traits.has("immune_critical")) if won else 0
			damage=magic_damage(other,true,damage)
			c.emit("expedition_hazard",{"id":other.id,"reason":"lurker_explosion","attack":attack,"defence":defence,"damage":damage})
			c._hurt(other,damage,t)
			after_damage(c,other,true,true)


static func after_fight(c: GameController,f: Figure,raw: int) -> void:
	if raw!=20 or not ability(f,"magic_absorption"):
		return
	var targets:=Contact.enemies_of(c.state.figures,f)
	targets.append(f)
	for t in targets:
		PerilousCreatureTraits.dispel(c,t)
		t.used_gear["pd_lurker_mundane_weapons"]=true
	c.emit("creature_test",{"id":f.id,"trait":"magic_absorption","success":true})


## Use the same resistance/empowerment path for original and redirected
## targeted effects. A scatter does not reroll the casting number.
static func resist(sa: SpellActions,f: Figure,t: Figure,id: String,tn: int,scatter: bool=true) -> void:
	var bonus:=8 if id=="petrify" and t.def.traits.has("large") else 0
	sa.resistance.attempt(t,tn,finish_resistance.bind(sa,f,t,id,tn,scatter),bonus,id=="strike_dead",id)


static func finish_resistance(success: bool,sa: SpellActions,f: Figure,t: Figure,id: String,tn: int,scatter: bool) -> void:
	if success and scatter and ability(t,"spell_scatter"):
		var candidates: Array[Figure]=[]
		for other in sa.c.state.figures:
			if other!=t and other.in_play() and other.ring_side==t.ring_side and Shooting.distance(t,other)<=4.0 and not other.spell_effects.has("plane_walk"):
				candidates.append(other)
		if not candidates.is_empty():
			var target:=candidates[sa.c.dice.pick(candidates.size())]
			sa.c.emit("creature_test",{"id":t.id,"target":target.id,"trait":"spell_scatter","spell":id,"success":true})
			if not ScenarioNull.muted(target) and not PerilousCreatureTraits.immune_spell(target,id) and not CircletDefence.blocks(sa.c,target,id):
				resist(sa,f,target,id,tn,false)
		return
	if id=="strike_dead":
		sa._resisted_death(success,f,t)
	elif id=="steal_health":
		sa._resisted_steal(success,f,t)
	else:
		sa._resisted_status(success,t,id,tn)
