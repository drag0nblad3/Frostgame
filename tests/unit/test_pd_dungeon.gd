extends TestCase


func _game(id: String,rolls: Array=[]) -> GameController:
	var packs:=ContentProfile.registered().duplicate(true)
	packs["perilous_dark"]["status"]="playtest"
	var profile:=ContentProfile.new(["perilous_dark"],packs)
	var figures:=FigureDb.load_files(FigureDb.FIGURES,FigureDb.WEAPONS,profile)
	return GameController.new(ScenarioLoader.load_id(id,figures,terrain()),LoadedDice.new(rolls))


func test_staged_deck_and_tables() -> void:
	var c:=_game(DungeonExpedition.VAULTS)
	var deck:=DungeonTables.vault_deck(c.dice)
	check_eq(deck.size(),10)
	for i in 10:
		check(int(deck[i])<=6 if i<6 else int(deck[i])>=7)
		check_eq(deck.count(deck[i]),1)
	check_eq(DungeonTables.vault_encounter(20),[["pd_planar_lurker",1]])
	check_eq(DungeonTables.deep_encounter(1),[])
	check_eq(DungeonTables.deep_encounter(13),[["vampire",2],["zombie",3]])


func test_geometry_reveals_only_connected_rooms() -> void:
	var c:=_game(DungeonExpedition.VAULTS)
	var s:=c.state
	check_eq(DungeonGeometry.rooms(s).size(),1)
	check(s.board.can_stand(Vector2(31.5,28.5),Figure.BASE_RADIUS))
	check(not s.board.can_stand(Vector2(32,34),Figure.BASE_RADIUS))
	s.scenario_data["pd_vault_deck"]=[3,9,10]
	check(DungeonExpedition.open_door(c,0))
	check_eq(DungeonGeometry.rooms(s).size(),2)
	check(s.board.can_stand(Vector2(32,34),Figure.BASE_RADIUS))
	check(not BattleBoundary.blocks_segment(s.board.boundaries,Vector2(32,31.5),Vector2(32,32.5),"movement"))
	check(BattleBoundary.blocks_segment(s.board.boundaries,Vector2(31,33),Vector2(28,33),"sight"))
	check(not s.board.can_stand(Vector2(32,40),Figure.BASE_RADIUS))
	check_eq(DungeonExpedition.count(s),1)
	check(DungeonExpedition.open_door(c,1))
	check(s.scenario_data.get("pd_hoard_found",false))
	check_eq(s.treasures.size(),4)
	check_eq(DungeonGeometry.rooms(s).size(),3)
	var snapshot:=BattleSnapshot.capture(c)
	check(not snapshot.is_empty())
	var restored:=BattleSnapshot.rebuild(snapshot,s.creature_db)
	check(restored!=null)
	if restored!=null:
		check_eq(DungeonGeometry.rooms(restored.state),DungeonGeometry.rooms(s))
		check_eq(restored.state.board.void_regions,s.board.void_regions)


func test_gateway_not_drawn_early_and_no_normal_exit() -> void:
	var c:=_game(DungeonExpedition.DEEP)
	for i in 40:
		check(DungeonExpedition.next_card(c)<20)
	check(not ScenarioObjectives.exit_allowed(c.state,Vector2(0.5,32),0))
	check_eq(DungeonTables.deep(10)["exits"].size(),3)
	check_eq(DungeonTables.deep(11)["exits"].size(),0)
	check_eq(DungeonTables.deep(20)["rects"][0].size,Vector2i(12,12))


func test_potion_clue_is_not_treasure_and_can_be_left() -> void:
	var c:=_game(DungeonExpedition.VAULTS,[1])
	var s:=c.state
	var f:=s.figure(1)
	s.active_id=f.id
	f.actions_left=2
	var t:=ExpeditionClues.create(c,f.pos)
	check(ExpeditionClues.can_investigate(c,t))
	check(ExpeditionClues.command(c,"pd_clue_"+str(t.id),{}))
	check(ExpeditionPotions.known(s,t))
	check(not ExpeditionClues.can_investigate(c,t))
	check(not c._loot.can_claim_free(f,t))
	check_eq(ExpeditionPotions.sites(s)[t.id]["potion"],"healing")
	var before:=f.actions_left
	if ExpeditionPotions.has_slot(f):
		check(ExpeditionPotions.command(c,"pd_take_potion_"+str(t.id),{}))
		check_eq(f.actions_left,before)
		check(not t.on_ground())
		check(f.items.back().get("pd_discovered",false))
