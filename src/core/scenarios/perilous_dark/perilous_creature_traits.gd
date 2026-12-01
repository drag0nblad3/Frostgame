class_name PerilousCreatureTraits
extends RefCounted
## Traits are isolated by their optional creature definitions.
const MISSILES:=["bow","crossbow","javelin","bone_dart","explosive_rune","grenade"]
const FIRE:=["elemental_ball","elemental_bolt","scattershot","explosive_cocktail"]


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
