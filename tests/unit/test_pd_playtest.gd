extends TestCase
## Verify the installed pack rather than a synthetic unlocked registry.


func test_playtest_profile_and_all_solo_maps() -> void:
	var profile:=ContentProfile.new(["perilous_dark"])
	var core:=ContentProfile.new()
	check(profile.errors().is_empty())
	check_eq(profile.packs["perilous_dark"]["status"],"playtest")
	var figures:=FigureDb.load_files(FigureDb.FIGURES,FigureDb.WEAPONS,profile)
	check_eq(CampaignExpeditions.stages(profile).size(),10)
	for chapter: Array in CampaignExpeditions.stages(profile):
		var id:=str(chapter[0])
		check(ScenarioBriefing.available_entries(profile).has(id),id)
		check(not ScenarioBriefing.available_entries(core).has(id),id)
		var source: Dictionary=JsonFile.read(ScenarioLoader.DIR+id+".json")
		for creature: Dictionary in source.get("creatures",[]):
			check(figures.available(creature["type"]),id+" creature "+str(creature["type"]))
		var s:=ScenarioLoader.from_dict(source,figures,terrain())
		var c:=GameController.new(s,Dice.new(19))
		check_eq(s.side_count(),1,id)
		check(PerilousDarkHooks.active(s),id)
		check(not s.scenario_data.has("deployment_error"),id)
		check(c.begin_deployment(-1).done,id)
		c.start_game()
		check_eq(s.turn,1,id)
		check(not s.over,id)
		check(not c.activatable().is_empty(),id)


func test_equipment_award_equip_and_loadout() -> void:
	var profile:=ContentProfile.new(["perilous_dark"])
	var figures:=FigureDb.load_files(FigureDb.FIGURES,FigureDb.WEAPONS,profile)
	var draft:=WarbandDraft.new(figures)
	draft.choose_defaults()
	for id in [RatFlute.ITEM,PersistencePotion.ITEM,Spellcatcher.ITEM,WhitestarDiamond.ITEM]:
		var progress:=CampaignProgress.new()
		progress.start(draft.as_warband(),profile)
		var d:=progress.data
		check(PerilousRewards.award(d,id,Dice.new(19)),id)
		var index: int=d["loot"].size()-1
		check(CampaignInventory.assign_item(d,index,0,figures),id)
		var loadout:=CampaignInventory.loadout(d,0)
		var present:=false
		for item: Dictionary in loadout:
			if item.get("gear","")==id:
				present=true
				check(item["gear_info"]["live"],id)
		check(present,id)
		d["expansions"]=[]
		check(not CampaignInventory.assign_item(d,index,0,figures),id+" core-only assignment")
		check_eq(PerilousRewards.catalog()[id]["buy"],0,id)


func test_custom_and_campaign_rosters_use_solo_deployment_zones() -> void:
	var profile:=ContentProfile.new(["perilous_dark"])
	var figures:=FigureDb.load_files(FigureDb.FIGURES,FigureDb.WEAPONS,profile)
	var draft:=WarbandDraft.new(figures)
	draft.choose_defaults()
	var roster:=draft.as_warband()
	var progress:=CampaignProgress.new()
	progress.start(roster,profile)
	roster["pd_custom_roster"]=true
	for chapter: Array in CampaignExpeditions.stages(profile):
		var id:=str(chapter[0])
		for band in [roster,progress.deployment()]:
			var source: Dictionary=JsonFile.read(ScenarioLoader.DIR+id+".json")
			source["warbands"][0]=band.duplicate(true)
			var s:=ScenarioLoader.from_dict(source,figures,terrain())
			var c:=GameController.new(s,Dice.new(19))
			check(not s.scenario_data.has("deployment_error"),id+" "+str(s.scenario_data.get("deployment_error","")))
			check_eq(s.side_figures(0).size(),band["figures"].size(),id)
			for unit in s.side_figures(0):
				check(CampaignDeployment.zone(s,0,unit.pos),id+" deployment zone")
				check(s.board.can_stand(unit.pos,Figure.BASE_RADIUS),id+" terrain")
				for other in s.side_figures(0):
					if unit!=other:
						check(unit.pos.distance_to(other.pos)>=Contact.OVERLAP-0.001,id+" overlap")


func test_installed_treasure_catalog_and_pack_isolation() -> void:
	var profile:=ContentProfile.new(["perilous_dark"])
	var core:=ContentProfile.new()
	var red:=ContentProfile.new(["red_king"])
	var catalog:=PerilousRewards.catalog()
	var declared: Array=profile.packs["perilous_dark"]["content"]["magic_equipment"]
	check_eq(declared.size(),catalog.size())
	for id: String in catalog:
		check(declared.has(id),id)
		check(profile.item_allowed(id),id)
		check(not core.item_allowed(id),id)
		check(not red.item_allowed(id),id)
		check(catalog[id]["live"],id)
		check_eq(catalog[id]["buy"],0,id)
		check(CampaignInventory.catalog().has(id),id)
	for pack in ["maze_of_malcor","frostgrave_folio"]:
		check(not ContentProfile.new([pack]).errors().is_empty(),pack)
