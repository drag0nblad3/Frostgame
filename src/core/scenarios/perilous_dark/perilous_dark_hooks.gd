class_name PerilousDarkHooks
extends RefCounted
## Perilous Dark pp. 13–15. Applies only to encounters declaring its solo rules.
## The two creature phases reuse the same phase ID and the persisted cursor.
static func install() -> void:
	RuleHooks.add("scenario_command",WhitestarDiamond.command)
	RuleHooks.add("will_preauthorized",WhitestarDiamond.preauthorized)
	RuleHooks.add("will_substitution_ready",WhitestarDiamond.ready)
	RuleHooks.add("will_substitution",WhitestarDiamond.use)
	RuleHooks.add("scenario_command",PersistencePotion.command)
	RuleHooks.add("defer_defeat",PersistencePotion.defer)
	RuleHooks.add("force_defeat_after_damage",PersistencePotion.active)
	RuleHooks.add("figure_defeated",PersistencePotion.clear)
	RuleHooks.add("turn_end",PersistencePotion.end_turn)
	RuleHooks.add("victory_after_turn",PersistencePotion.victory_after_turn)
	RuleHooks.add("battle_finished",PersistencePotion.finish_battle)
	RuleHooks.add("scenario_command",Spellcatcher.command)
	RuleHooks.add("phase_sequence",phase_sequence)
	RuleHooks.add("creature_phase_excluded",creature_phase_excluded)
	RuleHooks.add("no_initiative_roll",active)
	RuleHooks.add("figure_will_modifier",will_modifier)
	RuleHooks.add("spell_expiry_threshold",expiry_threshold)
	RuleHooks.add("figure_spell_upkeep",figure_upkeep)
	RuleHooks.add("scenario_victory",victory)
	RuleHooks.add("turn_limit",turn_limit)
	RuleHooks.add("scenario_command",ExpeditionGate.command)
	RuleHooks.add("turn_end_resume",WrithingFumes.end_turn)
	RuleHooks.add("treasure_no_slowdown",WrithingFumes.no_slowdown)
	RuleHooks.add("turn_start",IshersWeaponShop.start_turn)
	RuleHooks.add("turn_end_resume",IshersWeaponShop.end_turn)
	RuleHooks.add("treasure_no_slowdown",IshersWeaponShop.no_slowdown)
	RuleHooks.add("melee_damage_bonus",IshersWeaponShop.savagery)
	RuleHooks.add("scenario_command",DogDays.command)
	RuleHooks.add("turn_end_resume",DogDays.end_turn)
	RuleHooks.add("treasure_guarded",DogDays.crystal)
	RuleHooks.add("turn_end_resume",ReaversCrypt.end_turn)
	RuleHooks.add("turn_end_resume",TheWarrens.end_turn)
	RuleHooks.add("turn_end_resume",HuntingGround.end_turn)
	RuleHooks.add("treasure_no_slowdown",HuntingGround.no_slowdown)
	RuleHooks.add("shoot_modifier",HuntingGround.shoot_modifier)
	RuleHooks.add("scenario_command",ExpeditionRooms.command)
	RuleHooks.add("scenario_command",ExpeditionClues.command)
	RuleHooks.add("scenario_command",FireAndAsh.command)
	RuleHooks.add("scenario_command",DungeonExpedition.command)
	RuleHooks.add("scenario_command",ExpeditionPotions.command)
	RuleHooks.add("scenario_command",PerilousGear.command)
	RuleHooks.add("scenario_command",RatFlute.command)
	RuleHooks.add("skip_activation",RatFlute.skips)
	RuleHooks.add("activation_finished",RatFlute.finish_activation)
	RuleHooks.add("movement_contact_exempt",RatFlute.movement_exempt)
	RuleHooks.add("scenario_command",PerilousAttackGear.command)
	RuleHooks.add("scenario_command",TycoBlock.command)
	RuleHooks.add("scenario_command",CommandRing.command)
	RuleHooks.add("turn_start",DungeonExpedition.start_turn)
	RuleHooks.add("turn_end_resume",DungeonExpedition.end_turn)
	RuleHooks.add("turn_end_resume",PlanarLurker.end_turn)
	RuleHooks.add("treasure_no_slowdown",DungeonExpedition.no_slowdown)
	RuleHooks.add("turn_start",Doorway.start_turn)
	RuleHooks.add("turn_start",FireAndAsh.start_turn)
	RuleHooks.add("turn_end_resume",Doorway.end_turn)
	RuleHooks.add("turn_end_resume",FireAndAsh.end_turn)
	RuleHooks.add("treasure_no_slowdown",Doorway.no_slowdown)
	RuleHooks.add("treasure_no_slowdown",FireAndAsh.no_slowdown)


static func active(s: GameState) -> bool:
	return s!=null and s.side_count()==1 and s.content_profile.rule("pd_solo") and bool(s.scenario_data.get("pd_solo",false))


static func phase_sequence(s: GameState) -> Variant:
	if not active(s):
		return null
	return [Phase.WIZARD,Phase.CREATURE,Phase.APPRENTICE,Phase.CREATURE,Phase.SOLDIER]


static func creature_phase_excluded(s: GameState,f: Figure) -> bool:
	if FireAndAsh.active(s) and f.def.id==FireAndAsh.STATUE:
		return true
	if not active(s) or int(s.scenario_data.get("phase_cursor",0))!=1:
		return false
	var early: Array=s.scenario_data.get("pd_early_creatures",[])
	if not early.is_empty():
		return not early.has(f.def.id)
	return f.def.fight<5 and f.def.health<20


static func will_modifier(f: Figure) -> int:
	if f.battle_ref==null or f.original_side>=0:
		return 0
	var s:=f.battle_ref.get_ref() as GameState
	return 2 if s!=null and active(s) else 0


static func expiry_threshold(s: GameState,id: String) -> Variant:
	if active(s) and id in ["wall","circle_of_protection"]:
		return 10
	return null


static func figure_upkeep(c: GameController,f: Figure) -> void:
	if not active(c.state) or not f.in_play():
		return
	for id: String in ["invisibility","monstrous_form"]:
		if f.spell_effects.has(id) and c.dice.d20()<=10:
			f.spell_effects.erase(id)
			c.emit("spell_expired",{"id":f.id,"spell":id})


## A single remaining warband is not a victory in a solo expedition.
## Individual scenario objective policies must be registered before this fallback.
static func victory(c: GameController,standing: Array[int]) -> Variant:
	if not active(c.state):
		return null
	var dog: Variant=DogDays.victory(c,standing)
	if dog!=null:
		return dog
	var crypt: Variant=ReaversCrypt.victory(c,standing)
	if crypt!=null:
		return crypt
	if not standing.is_empty():
		return {}
	if not WrithingFumes.active(c.state) and not IshersWeaponShop.active(c.state) and not TheWarrens.active(c.state) and not HuntingGround.active(c.state) and not Doorway.active(c.state) and not FireAndAsh.active(c.state) and not DungeonExpedition.active(c.state):
		return {"winner":-1}
	# Extraction, not mere survival on the board, secures loot.
	for token in c.state.treasures:
		if token.unresolved():
			c._loot.lose(token)
	for f in c.state.figures:
		if f.original_side==0 and f.exited and (not Doorway.active(c.state) or Doorway.through_portal(c.state,f.pos)):
			return {"winner":0}
	return {"winner":-1}


static func turn_limit(s: GameState) -> Variant:
	return 0 if active(s) else null


static func idle_heading(s: GameState,f: Figure) -> Variant:
	var heading: Variant=WrithingFumes.idle_heading(s,f)
	return IshersWeaponShop.idle_heading(s,f) if heading==null else heading


static func casting_xp(c: GameController,side: int) -> int:
	var xp:=0
	for event in c.history:
		if event.type!="cast_result":
			continue
		var e:=event.data
		var f:=c.state.figure(int(e["id"]))
		if f!=null and f.original_side==side and not e.get("scroll",false):
			if e["success"] and int(e.get("tn",7))>6:
				xp+=10
			elif not e["success"] and int(e.get("failure_damage",0))>0:
				xp+=5
	return xp
