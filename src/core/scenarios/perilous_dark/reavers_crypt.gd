class_name ReaversCrypt
extends RefCounted
const ID:="pd_reavers_crypt"
const WIGHT:="pd_reaver_wight"
const RAT:="giant_rat"
const TRAPS:=["shot","bones_of_the_earth","zombie","reveal_death","weapon_decay","slow","petrify","curse","ghoul","strike_dead"]


static func active(s: GameState) -> bool:
	return PerilousDarkHooks.active(s) and s.scenario_special==ID


static func setup(s: GameState) -> void:
	if not active(s):
		return
	s.random_encounters=false
	s.scenario_data["expedition_gate"]={"at":[15.0,1.0],"opened":true,"exit_radius":2.5}
	ExpeditionHazards.reserve_rewards(s,"pd_crypt_rewards",2)


static func trap_id(roll: int) -> String:
	return TRAPS[(clampi(roll,1,20)-1)/2]


static func end_turn(c: GameController) -> void:
	var s:=c.state
	if not active(s) or s.over or int(s.scenario_data.get("pd_crypt_trap_turn",-1))==s.turn:
		return
	var members:=s.side_figures(0)
	if members.is_empty() or ExpeditionHazards.count(s,RAT)==0:
		return
	s.scenario_data["pd_crypt_trap_turn"]=s.turn
	for i in maxi(0,4-ExpeditionHazards.count(s,WIGHT)):
		ExpeditionHazards.spawn_corner(c,WIGHT)
	var t:=members[c.dice.pick(members.size())]
	apply_trap(c,t,trap_id(c.dice.d20()))


static func apply_trap(c: GameController,t: Figure,id: String) -> void:
	c.emit("expedition_trap",{"id":t.id,"trap":id})
	match id:
		"shot":
			ExpeditionHazards.attack(c,t,5,"crypt_trap")
		"bones_of_the_earth":
			if not t.def.traits.has("large"):
				t.spell_effects[id]=true
		"zombie","ghoul":
			ExpeditionSpawn.near(c,id,t.pos,Contact.CONTACT)
		"weapon_decay":
			var options: Array[String]=[]
			for w in t.def.weapons:
				if not t.destroyed_weapons.has(w.id) and not WeaponActions.magical(t,w):
					options.append(w.id)
			if not options.is_empty():
				WeaponActions.new(c).destroy(t,options[c.dice.pick(options.size())])
		"slow","curse":
			t.spell_effects[id]=18 if id=="slow" else 14
			c.emit("spell_effect",{"id":t.id,"spell":id})
		"petrify","strike_dead":
			# Reuse the existing resistance dialog; turn flow must pause if offered.
			var tn:=12 if id=="petrify" else 18
			var bonus:=8 if id=="petrify" and t.def.traits.has("large") else 0
			c._magic.resistance.attempt(t,tn,trap_resisted.bind(c,t,id),bonus,id=="strike_dead",id)
		"reveal_death":
			# The obsolete first-edition spell has no 2e catalog entry.
			# Keep this encounter development-only until it is reconciled.
			c.emit("expedition_rule_pending",{"id":t.id,"rule":"reveal_death"})


static func trap_resisted(success: bool,c: GameController,t: Figure,id: String) -> void:
	if not success and t.in_play():
		if id=="strike_dead":
			c._hurt(t,maxi(1,t.health),t,false)
		else:
			c._magic._resisted_status(false,t,id,12)


static func victory(c: GameController,standing: Array[int]) -> Variant:
	if not active(c.state):
		return null
	if standing.is_empty():
		return {"winner":-1}
	if ExpeditionHazards.count(c.state,RAT)>0:
		return {}
	for f in c.state.figures:
		if f.def.id==WIGHT and f.in_play():
			c._magic.summons.vanish(f)
	ExpeditionHazards.secure_rewards(c,"pd_crypt_rewards")
	return {"winner":0}


static func xp(c: GameController,side: int) -> int:
	var result:=20*ExpeditionHazards.count(c.state,RAT,false)
	if ExpeditionHazards.count(c.state,RAT)==0:
		result+=50
	for f in c.state.figures:
		if f.original_side==side and f.campaign_id>=0 and f.in_play():
			result+=15
	return mini(300,result+PerilousDarkHooks.casting_xp(c,side))
