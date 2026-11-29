class_name SpellFollowup
extends RefCounted
## Conservative projected targeting. Only direct, learned, single-figure spells
## without a required secondary choice are offered. No speculative state edits.
const FRIENDLY: Array[String]=["heal","fleet_feet","strength","shield","combat_awareness","invisibility","enchant_armour","mind_lock"]
const HOSTILE: Array[String]=["elemental_bolt","bone_dart","poison_dart","glow","slow","curse","furious_quill","blinding_light","petrify","bones_of_the_earth","plague_of_insects","destroy_undead","steal_health"]
const SELF: Array[String]=["elemental_shield","beauty","true_sight"]


static func caster_ready(c: GameController,f: Figure) -> bool:
	return f!=null and f.in_play() and CasterLoadout.is_caster(f.def.role) and not f.magic_exhausted and not f.spell_effects.has("blinding_light") and not f.spell_effects.has("plane_walk") and not f.spell_effects.has("potion_empowerment") and not f.spell_effects.has("potion_shatterstar") and f.next_cast_gear.is_empty() and not TigerEye.active(f) and c._magic.shatter.first.is_empty() and c._magic.shatter.next.is_empty() and not c._magic.shatter.resolving and c.state.content_profile.enabled.is_empty()


static func known(s: GameState,f: Figure,id: String) -> bool:
	return s.spell_catalog.has(id) and s.spellbooks.get(f.side,{}).has(id) and (FRIENDLY.has(id) or HOSTILE.has(id) or SELF.has(id)) and not CircletDefence.immune(f,id)


static func candidate(c: GameController,f: Figure,t: Figure,id: String,at: Vector3,surface: String) -> bool:
	var s:=c.state
	if not caster_ready(c,f) or not known(s,f,id) or t==null or not t.in_play() or t.ring_side!=f.ring_side or t.def.traits.has("antithetical_magic"):
		return false
	if ScenarioNull.field_at(s.board,Vector2(at.x,at.z)) or (t!=f and ScenarioNull.muted(t)):
		return false
	if not MovementContact.enemies_at(s.figures,f,Vector2(at.x,at.z),at.y,surface).is_empty():
		return false
	if SELF.has(id):
		return t==f and (f.elemental_shield==0 if id=="elemental_shield" else not f.spell_effects.has(id))
	if FRIENDLY.has(id) and t.side!=f.side:
		return false
	if HOSTILE.has(id) and t.side==f.side:
		return false
	if not IllusionRules.visible_to(s.figures,f,t) or t.spell_effects.has("plane_walk") or t.spell_effects.has("invisibility") or t.spell_effects.has("potion_chameleon"):
		return false
	if BeautyActions.protected_from(s,f,t):
		return false
	# Do not queue a spell that randomly chooses another combat participant.
	if id in ["elemental_bolt","bone_dart","poison_dart"] and ShotTarget.participants(s.figures,t).size()!=1:
		return false
	if id=="heal":
		if t.health>=t.def.health or t.is_undead() or t.def.traits.has("construct"):
			return false
	elif id=="steal_health":
		if t.is_undead() or t.def.traits.has("construct"):
			return false
	elif id=="destroy_undead":
		if not t.is_undead():
			return false
	elif id=="enchant_armour":
		if t.def.role!="soldier" or t.def.armour<11 or t.spell_effects.has(id):
			return false
	elif id=="plague_of_insects":
		if t.insects_immune() or t.spell_effects.has(id):
			return false
	elif id=="bones_of_the_earth":
		if t.def.traits.has("large") or t.elevation>=0.01 or t.spell_effects.has(id):
			return false
	elif t.spell_effects.has(id):
		return false
	if t==f:
		return true
	var info: Dictionary=s.spell_catalog[id]
	var limit:=1.0 if info["kind"]=="touch" else float(info.get("range",24.0))
	# Use physical sight from the draft's exact height, not its highest floor.
	# Remote Wizard Eye and Tiger Eye targeting remain manual.
	return at.distance_to(BattleSpace.center(t))<=limit+0.001 and LineOfSight.check_from_world(s.board,f,at,t).clear


static func options(c: GameController,at: Vector3,surface: String) -> Array[Dictionary]:
	var out: Array[Dictionary]=[]
	var f:=c.state.active()
	if not caster_ready(c,f):
		return out
	var ids: Array[String]=[]
	ids.assign(c.state.spellbooks.get(f.side,{}).keys())
	ids.sort()
	for id in ids:
		if not known(c.state,f,id):
			continue
		for t in c.state.figures:
			if not candidate(c,f,t,id,at,surface):
				continue
			var info: Dictionary=c.state.spell_catalog[id]
			out.append({"key":"cast","spell":id,"target":t.id,"label":"Cast %s on %s (TN %d%s)"%[info["name"],t.label(),int(c.state.spellbooks[f.side][id]),", apprentice −2" if f.def.role=="apprentice" else ""]})
	return out


static func ready(c: GameController,p: Dictionary) -> bool:
	var f:=c.state.active()
	var id:=str(p.get("spell",""))
	var t:=c.state.figure(int(p.get("target",-1)))
	return f!=null and candidate(c,f,t,id,BattleSpace.center(f),f.surface_id) and c.can_cast(id,t.id)
