class_name PerilousDarkHooks
extends RefCounted
## Perilous Dark pp. 13–15. Applies only to encounters declaring its solo rules.
## The two creature phases reuse the same phase ID and the persisted cursor.
static func install() -> void:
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


static func active(s: GameState) -> bool:
	return s.side_count()==1 and s.content_profile.rule("pd_solo") and bool(s.scenario_data.get("pd_solo",false))


static func phase_sequence(s: GameState) -> Variant:
	if not active(s):
		return null
	return [Phase.WIZARD,Phase.CREATURE,Phase.APPRENTICE,Phase.CREATURE,Phase.SOLDIER]


static func creature_phase_excluded(s: GameState,f: Figure) -> bool:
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
	if not standing.is_empty():
		return {}
	if not WrithingFumes.active(c.state):
		return {"winner":-1}
	# Extraction, not mere survival on the board, secures loot.
	for token in c.state.treasures:
		if token.unresolved():
			c._loot.lose(token)
	for f in c.state.figures:
		if f.original_side==0 and f.exited:
			return {"winner":0}
	return {"winner":-1}


static func turn_limit(s: GameState) -> Variant:
	return 0 if active(s) else null
