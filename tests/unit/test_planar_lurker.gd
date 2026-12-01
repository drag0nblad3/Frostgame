extends TestCase


func _game() -> GameController:
	var packs:=ContentProfile.registered().duplicate(true)
	packs["perilous_dark"]["status"]="playtest"
	var profile:=ContentProfile.new(["perilous_dark"],packs)
	var figures:=FigureDb.load_files(FigureDb.FIGURES,FigureDb.WEAPONS,profile)
	return GameController.new(ScenarioLoader.load_id(DungeonExpedition.VAULTS,figures,terrain()),LoadedDice.new([1,16]))


func test_pending_manifestation_and_ability() -> void:
	var c:=_game()
	var s:=c.state
	s.scenario_data["pd_pending_lurkers"]=1
	PlanarLurker.cast(c,true)
	PlanarLurker.end_turn(c)
	check_eq(s.scenario_data["pd_pending_lurkers"],0)
	var lurker: Figure=null
	for f in s.figures:
		if f.def.id==PlanarLurker.ID:
			lurker=f
	check(lurker!=null)
	if lurker==null:
		return
	check_eq(lurker.def.health,25)
	check(PlanarLurker.ability(lurker,"spell_scatter"))
	check_eq(PlanarLurker.magic_damage(lurker,true,9),4)
	check_eq(PlanarLurker.magic_damage(lurker,false,9),9)
	lurker.used_gear["pd_lurker_ability"]="spell_reflection"
	var wizard:=s.figure(1)
	check_eq(CreatureEffects.reflection_target(c,wizard,lurker,"elemental_bolt",14),lurker)
	check_eq(CreatureEffects.reflection_target(c,wizard,lurker,"elemental_bolt",15),wizard)
	var count:=s.figures.size()
	PlanarLurker.end_turn(c)
	check_eq(s.figures.size(),count)
