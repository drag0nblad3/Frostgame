extends TestCase


func _source() -> Dictionary:
	return JsonFile.read(ScenarioLoader.DIR+CampaignRivals.SCENARIO+".json")


func _player() -> CampaignProgress:
	var p:=CampaignProgress.new()
	p.start({"name":"Player","figures":[{"type":"wizard"}]})
	return p


func test_rival_is_opt_in_and_keeps_authored_placement() -> void:
	var p:=_player()
	var source:=_source()
	var original: Dictionary=source["warbands"][1].duplicate(true)
	check(not CampaignRivals.prepare(p.data,source,db()))
	check_eq(source["warbands"][1],original)
	p.data[CampaignRivals.OPTION]=true
	check(not CampaignRivals.enabled(p.data,"underground_library"))
	check(CampaignRivals.prepare(p.data,source,db()))
	var rival: Dictionary=p.data[CampaignRivals.KEY]
	var entries: Array=source["warbands"][1]["figures"]
	check_eq(entries.size(),original["figures"].size())
	for i in entries.size():
		check_eq(entries[i]["at"],original["figures"][i]["at"])
		check_eq(entries[i]["campaign_id"],i)
	rival["units"][2]["miss"]=1
	var next:=_source()
	check(CampaignRivals.prepare(p.data,next,db()))
	check_eq(next["warbands"][1]["name"],rival["name"])
	check_eq(next["warbands"][1]["figures"].size(),entries.size()-1)
	for entry: Dictionary in next["warbands"][1]["figures"]:
		check(int(entry["campaign_id"])!=2)


func test_rival_settlement_keeps_player_dice_and_cannot_repeat() -> void:
	var p:=_player()
	p.data[CampaignRivals.OPTION]=true
	check(CampaignRivals.prepare(p.data,_source(),db()))
	var rival: Dictionary=p.data[CampaignRivals.KEY]
	var units: Array[Figure]=[fig("wizard",0,Vector2(10,10)),fig("wizard",1,Vector2(20,20)),fig("barbarian",1,Vector2(22,20))]
	var c:=make_game(make_board(),units,Dice.new(8))
	c.state.side_names.assign(["Player",str(rival["name"])])
	units[0].campaign_id=0
	units[1].campaign_id=0
	units[2].campaign_id=2
	units[2].out_of_action=true
	c.state.over=true
	c.state.winner=0
	p.data["games"]=1
	var rng:=c.dice._rng.state
	var gold:=int(p.data["gold"])
	var player_units: Array=p.data["units"].duplicate(true)
	check(CampaignRivals.settle(p.data,c,CampaignRivals.SCENARIO,db()))
	check_eq(c.dice._rng.state,rng)
	check_eq(p.data["gold"],gold)
	check_eq(p.data["units"],player_units)
	var updated: Dictionary=p.data[CampaignRivals.KEY]
	check_eq(updated["games"],1)
	check_eq(updated["units"][2]["career"]["knocked_out"],1)
	check(not CampaignRivals.settle(p.data,c,CampaignRivals.SCENARIO,db()))


func test_fallen_rival_wizard_is_replaced_by_new_band() -> void:
	var p:=_player()
	p.data[CampaignRivals.OPTION]=true
	check(CampaignRivals.prepare(p.data,_source(),db()))
	var old: Dictionary=p.data[CampaignRivals.KEY]
	old["units"][0]["dead"]=true
	check(CampaignRivals.prepare(p.data,_source(),db()))
	check(p.data[CampaignRivals.KEY]["name"]!=old["name"])
	check_eq(p.data[CampaignRivals.KEY]["games"],0)
