extends TestCase


func _game(rolls: Array=[]) -> GameController:
	var figs: Array[Figure]=[fig("wizard",0,Vector2(2,2)),fig("apprentice",0,Vector2(2,10)),fig("thug",0,Vector2(2,20)),fig("snow_troll",-1,Vector2(20,20)),fig("skeleton",-1,Vector2(25,25))]
	var c:=make_game(make_board(),figs,LoadedDice.new(rolls))
	c.state.side_names.assign(["Expedition"])
	# Exercise development content without making incomplete campaigns selectable.
	var packs:=ContentProfile.registered().duplicate(true)
	packs["perilous_dark"]["status"]="playtest"
	c.state.content_profile=ContentProfile.new(["perilous_dark"],packs)
	c.state.scenario_data["pd_solo"]=true
	c.state.scenario_data["pd_early_creatures"]=["snow_troll"]
	return c


func test_solo_interleaving_and_no_initiative_roll() -> void:
	var c:=_game([17])
	c.start_game()
	check_eq((c.dice as LoadedDice).queue,[17])
	for id in [1,4,2,5,3]:
		var eligible:=c.activatable()
		check(not eligible.is_empty(),"expected a figure for phase cursor")
		if eligible.is_empty():
			return
		check_eq(eligible[0].id,id)
		check(c.activate(id))
		c.end_activation()
	check_eq(c.state.turn,2)
	check(not c.state.over)
	check_eq(c.state.phase,Phase.WIZARD)
	check_eq((c.dice as LoadedDice).queue,[17])


func test_will_and_early_phase_are_scoped() -> void:
	var c:=_game()
	var t:=c.state.figure(4)
	check_eq(t.effective_will(),t.def.will+2)
	check_eq(c.state.figure(1).effective_will(),c.state.figure(1).def.will)
	c.state.scenario_data.erase("pd_solo")
	check_eq(t.effective_will(),t.def.will)
	check_eq(RuleHooks.first("phase_sequence",[c.state]),null)


func test_spell_duration_detailed_rule_and_no_core_change() -> void:
	var c:=_game([10,11])
	var f:=c.state.figure(1)
	f.spell_effects["invisibility"]=true
	f.spell_effects["monstrous_form"]=true
	PerilousDarkHooks.figure_upkeep(c,f)
	check(not f.spell_effects.has("invisibility"))
	check(f.spell_effects.has("monstrous_form"))
	check_eq(RuleHooks.first("spell_expiry_threshold",[c.state,"wall"]),10)
	c.state.scenario_data.erase("pd_solo")
	check_eq(RuleHooks.first("spell_expiry_threshold",[c.state,"wall"]),null)


func test_incomplete_books_cannot_be_enabled() -> void:
	for id: String in ["perilous_dark","maze_of_malcor","frostgrave_folio"]:
		var p:=ContentProfile.new([id])
		check(not p.errors().is_empty())
		check(not ContentProfile.playable(p.packs[id]))
