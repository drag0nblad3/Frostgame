extends TestCase


func test_preset_round_trip_does_not_replace_active_roster() -> void:
	var path:="user://frostgame_test_presets.json"
	var original:=WarbandSlots.roster().duplicate(true)
	var draft:=WarbandDraft.new(db())
	draft.choose_defaults()
	draft.wizard_name="Preset Alpha"
	check(WarbandPresets.store(0,"Expedition Alpha",draft,path))
	var expected:=draft.as_warband()
	draft.wizard_name="Preset Beta"
	check(WarbandPresets.store(1,"Expedition Beta",draft,path))
	check(WarbandPresets.apply(0,draft,path))
	check_eq(draft.as_warband(),expected)
	check_eq(WarbandSlots.roster(),original)
	check(not WarbandPresets.apply(5,draft,path))
	check_eq(draft.as_warband(),expected)
	DirAccess.remove_absolute(path)


func test_invalid_preset_does_not_overwrite_valid_one() -> void:
	var path:="user://frostgame_test_presets_invalid.json"
	var draft:=WarbandDraft.new(db())
	draft.choose_defaults()
	check(WarbandPresets.store(0,"Valid",draft,path))
	draft.wizard_name=""
	check(not WarbandPresets.store(0,"Invalid",draft,path))
	check_eq(WarbandPresets.read(path)["0"]["name"],"Valid")
	DirAccess.remove_absolute(path)


func test_autosave_writer_round_trip_and_history_limit() -> void:
	var path:="user://frostgame_test_autosave.dat"
	var c:=make_game(make_board(),[fig("wizard",0,Vector2(10,10)),fig("thug",1,Vector2(20,20))],Dice.new(7))
	c.emit("move",{"id":1})
	for i in 30:
		c.replay_frames.append({"event_end":i})
	var writer:=ExpeditionAutosave.new()
	var rng:=c.dice._rng.state
	check(writer.request(c,"treasure_skirmish","test_hash",false,true,path))
	writer.finish()
	check(not writer.failed)
	var data:=BattleSnapshot.read(path)
	check(not data.is_empty())
	check_eq(data.get("history",[]).size(),c.history.size())
	check_eq(data.get("replay_frames",[]).size(),24)
	check_eq(data.get("rng",0),rng)
	check(not writer.request(c,"treasure_skirmish","test_hash",false,true,path))
	c.emit("heal",{"id":1,"amount":1})
	check(writer.request(c,"treasure_skirmish","test_hash",false,true,path))
	writer.finish()
	check_eq(BattleSnapshot.read(path).get("history",[]).size(),c.history.size())
	check_eq(c.dice._rng.state,rng)
	DirAccess.remove_absolute(path)


func test_autosave_refuses_unresolved_cast() -> void:
	var c:=make_game(make_board(),[fig("wizard",0,Vector2(10,10)),fig("thug",1,Vector2(20,20))],Dice.new(7))
	c.state.pending_cast={"id":1}
	var writer:=ExpeditionAutosave.new()
	check(not writer.request(c,"treasure_skirmish","test_hash",false,true,"user://frostgame_test_pending.dat"))
	writer.finish()
