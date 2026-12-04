class_name PerilousCreatureTraits
extends RefCounted
## Traits are isolated by their optional creature definitions.
const MISSILES:=["bow","crossbow","javelin","bone_dart","explosive_rune","grenade"]
const FIRE:=["elemental_ball","elemental_bolt","scatter_shot","explosive_cocktail"]


static func missile_damage(target: Figure,source: String,damage: int) -> int:
	return mini(1,damage) if target.def.traits.has("pd_vapour") and source in MISSILES else damage


static func shot_bonus(f: Figure) -> int:
	return 2 if f.def.traits.has("pd_heavy_arrows") else 0


static func after_shot(c: GameController,f: Figure,t: Figure,raw: int,old_health: int) -> void:
	if not f.def.traits.has("pd_heavy_arrows"):
		return
	if raw==1:
		f.used_gear["pd_empty_quiver"]=true
		c.emit("creature_test",{"id":f.id,"trait":"limited_ammunition","roll":raw,"success":false})
	if t.in_play() and t.health<old_health and not t.def.traits.has("large"):
		var direction:=(t.pos-f.pos).normalized()
		if not direction.is_zero_approx():
			ForcedRelocation.relocate(c,t,t.pos+direction*2.0)


static func after_spell_shot(c: GameController,t: Figure,spell: String,old_health: int) -> void:
	if t.in_play() and t.health<old_health and t.def.traits.has("pd_vapour") and spell in FIRE:
		t.spell_effects["pd_flaming"]=true
		c.emit("creature_test",{"id":t.id,"trait":"flaming_vapour","success":true})


static func activation(c: GameController,f: Figure) -> void:
	for enemy in Contact.enemies_of(c.state.figures,f):
		if enemy.spell_effects.has("pd_flaming") and f.in_play():
			c._hurt(f,2,enemy)


static func after_move(c: GameController,f: Figure,was_engaged: bool) -> void:
	if was_engaged or not f.in_play() or not f.spell_effects.has("pd_flaming"):
		return
	for enemy in Contact.enemies_of(c.state.figures,f):
		if enemy.in_play():
			c._hurt(enemy,2,f)


static func mundane_damage(target: Figure,magical: bool,damage: int) -> int:
	return floori(float(damage)*0.5) if target.def.id==ReaversCrypt.WIGHT and not magical else PlanarLurker.magic_damage(target,magical,damage)


static func immune_spell(f: Figure,id: String) -> bool:
	return f.def.id==ReaversCrypt.WIGHT and id in ["mind_control","control_undead","bones_of_the_earth","petrify","reveal_death","steal_health"]


static func support_reduction(f: Figure) -> int:
	return 1 if f.def.id==HuntingGround.MATRIARCH else 0


static func after_fight(c: GameController,a: Figure,b: Figure,res: Dictionary) -> void:
	for pair: Array in [[a,b,int(res["b_dmg"])],[b,a,int(res["a_dmg"])]]:
		var attacker: Figure=pair[0]
		var victim: Figure=pair[1]
		var dealt:=int(pair[2])
		if attacker.def.id==TheWarrens.WORM and int(res["winner"])==attacker.id and victim.in_play():
			dispel(c,victim)
		if victim.def.id==HuntingGround.MATRIARCH and dealt>0:
			for other in Contact.enemies_of(c.state.figures,victim):
				if other.immune_to_poison() or other.poisoned:
					continue
				var raw:=StatRoll.will_raw(c,other,14,other.effective_will()+other.roll_penalty())
				var ok:=StatRoll.succeeds(raw,other.effective_will()+other.roll_penalty(),14)
				c.emit("creature_test",{"id":other.id,"source":victim.id,"trait":"poisonous_ichor","roll":raw,"success":ok})
				if not ok:
					c.poison(other)
		if attacker.def.id==HuntingGround.MATRIARCH and victim.out_of_action and dealt>0:
			victim.used_gear["pd_matriarch_survival"]=true


static func dispel(c: GameController,f: Figure) -> void:
	for id: String in f.spell_effects.keys():
		if not c.state.spell_catalog.has(id):
			continue
		if id in ["enchant_weapon","elemental_hammer"]:
			for weapon in WeaponEnchantment.ids(f,id):
				c._magic.counter.apply({"kind":"weapon_enchantment","target":f.id,"spell":id,"weapon":weapon})
		else:
			c._magic.counter.apply({"kind":"effect","target":f.id,"spell":id})
	if f.elemental_shield>0:
		c._magic.counter.apply({"kind":"shield","target":f.id,"spell":"elemental_shield"})
	if f.controller_id>=0:
		c._magic.counter.apply({"kind":"control","target":f.id,"spell":f.control_spell})
	c.emit("creature_test",{"id":f.id,"trait":"dispelling_attack","success":true})


## A cast reaction uses exact local reach, not an extra activation. The
## figure retains its action and movement counters.
static func spell_reaction(c: GameController,caster: Figure) -> void:
	if not TheWarrens.active(c.state) or not caster.in_play():
		return
	var s:=c.state
	for f: Figure in s.figures.duplicate():
		if f.def.id!=TheWarrens.WORM or not f.in_play() or f.ring_side!=caster.ring_side or Contact.in_combat(s.figures,f):
			continue
		if s.board.floor_layout.is_empty():
			var reach:=MovePlanner.reach(MoveGrid.new(s.board,f,s.figures),f.pos,3.0)
			var node: Variant=null
			var best: float=f.pos.distance_squared_to(caster.pos)
			for n: Vector2i in reach.cost:
				var at:=MoveGrid.to_pos(n)
				var score:=at.distance_squared_to(caster.pos)
				if score<best-0.001:
					best=score
					node=n
			if node!=null:
				c._magic.terrain.travel(f,reach.path_to(node),float(reach.cost[node]))
		else:
			var layout:=s.board.floor_geometry()
			var reach:=LayeredReach.search(LayeredGrid.new(layout,f,s.figures),layout.node(f.surface_id,f.pos),3.0)
			var node: Variant=null
			var target:=Vector3(caster.pos.x,caster.elevation,caster.pos.y)
			var best:=Vector3(f.pos.x,f.elevation,f.pos.y).distance_squared_to(target)
			for n: Vector3i in reach.cost:
				var score:=layout.world(n).distance_squared_to(target)
				if score<best-0.001:
					best=score
					node=n
			if node!=null:
				ForcedRelocation.apply_floor(c,f,node)


static func before_fight_damage(c: GameController,a: Figure,b: Figure,res: Dictionary) -> void:
	if b.def.id==FireAndAsh.MAGMITE and int(res["a_roll"])<=5:
		c.emit("creature_test",{"id":a.id,"source":b.id,"trait":"lava_splash","roll":res["a_roll"],"success":false})
		c._hurt(a,2,b,false)
	if a.def.id==FireAndAsh.MAGMITE and int(res["b_roll"])<=5:
		c.emit("creature_test",{"id":b.id,"source":a.id,"trait":"lava_splash","roll":res["b_roll"],"success":false})
		c._hurt(b,2,a,false)


static func magma_weapon_damage(c: GameController,a: Figure,b: Figure,aw: WeaponDef,bw: WeaponDef,res: Dictionary) -> void:
	if b.def.id==FireAndAsh.MAGMITE and int(res["b_dmg"])>0 and a.in_play() and aw.id not in ["natural","unarmed"] and not WeaponActions.magic_attack(a,aw) and c.dice.d20()<=6:
		WeaponActions.new(c).destroy(a,aw.id)
	if a.def.id==FireAndAsh.MAGMITE and int(res["a_dmg"])>0 and b.in_play() and bw.id not in ["natural","unarmed"] and not WeaponActions.magic_attack(b,bw) and c.dice.d20()<=6:
		WeaponActions.new(c).destroy(b,bw.id)
