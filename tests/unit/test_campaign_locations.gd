extends TestCase


func test_legacy_chronicle_merges_board_and_scenario_ids() -> void:
	var data: Dictionary={"chronicle":[{"scenario":"frozen_ruins","number":1,"secured":2,"result":"victory"},{"scenario":"treasure_skirmish","number":2,"secured":1,"result":"defeat"},{"scenario":"the_keep","number":3,"secured":3,"result":"draw"}]}
	var old:=data.duplicate(true)
	var sites:=CampaignLocations.visits(data)
	check_eq(sites["treasure_skirmish"]["visits"],2)
	check_eq(sites["treasure_skirmish"]["wins"],1)
	check_eq(sites["treasure_skirmish"]["secured"],3)
	check_eq(sites["treasure_skirmish"]["last_result"],"defeat")
	check_eq(CampaignLocations.count(data,["treasure_skirmish","the_keep","mausoleum"]),2)
	check_eq(data,old)


func test_settlement_uses_exact_id_and_does_not_double_count_history() -> void:
	var before: Dictionary={"chronicle":[{"scenario":"frozen_ruins","number":1,"secured":2,"result":"victory"}]}
	var after:=before.duplicate(true)
	after["chronicle"].append({"scenario":"unknown_board","number":2,"secured":1,"result":"defeat"})
	CampaignLocations.record(after,before,"treasure_skirmish")
	var sites:=CampaignLocations.visits(after)
	check_eq(sites["treasure_skirmish"]["visits"],2)
	check(not sites.has("unknown_board"))
	check(not before.has(CampaignLocations.KEY))
	var next:=after.duplicate(true)
	next["chronicle"]=[{"scenario":"the_keep","number":3,"secured":3,"result":"draw"}]
	CampaignLocations.record(next,after,"the_keep")
	check_eq(CampaignLocations.visits(next)["treasure_skirmish"]["visits"],2)
	check_eq(CampaignLocations.visits(next)["the_keep"]["visits"],1)


func test_map_catalog_matches_core_scenarios() -> void:
	check_eq(CampaignLocations.SITES.size(),ScenarioBriefing.ENTRIES.size())
	for id in ScenarioBriefing.ENTRIES:
		check(CampaignLocations.SITES.has(id))
	check_eq(CampaignLocations.description({}),"Not yet explored.")
