extends TestCase


func test_legacy_identity_is_stable_and_rename_is_individual() -> void:
	var p:=CampaignProgress.new()
	p.start({"name":"Test","figures":[{"type":"wizard"},{"type":"thug"},{"type":"thug"}]})
	var a: Dictionary=p.data["units"][1]
	var b: Dictionary=p.data["units"][2]
	var default_name:=CampaignIdentity.name_of(a)
	check(default_name!=CampaignIdentity.name_of(b))
	check(not a.has("personal_name"))
	check(CampaignIdentity.rename(p.data,1,"Kestrel"))
	check_eq(CampaignIdentity.name_of(a),"Kestrel")
	check(CampaignIdentity.name_of(b)!="Kestrel")
	check_eq(p.deployment()["figures"][1]["personal_name"],"Kestrel")
	check(CampaignIdentity.rename(p.data,1,""))
	check_eq(CampaignIdentity.name_of(a),default_name)


func test_personal_name_survives_battle_snapshot() -> void:
	var f:=fig("thug",0,Vector2(4,4))
	f.personal_name="Kestrel"
	var packed:=BattleSnapshotParts.figure_data(f)
	var rebuilt:=BattleSnapshotParts.make_figure(packed,db())
	check_eq(rebuilt.personal_name,"Kestrel")
	check(rebuilt.label().contains("Thug"))
	packed.erase("personal_name")
	check_eq(BattleSnapshotParts.make_figure(packed,db()).personal_name,"")


func test_settlement_records_career_and_chronicle_without_extra_dice() -> void:
	var p:=CampaignProgress.new()
	p.start({"name":"Test","figures":[{"type":"wizard"},{"type":"thug"}]})
	var units: Array[Figure]=[fig("wizard",0,Vector2(10,10)),fig("thug",0,Vector2(12,10)),fig("thug",1,Vector2(20,20))]
	var c:=make_game(make_board(),units,Dice.new(1))
	units[0].campaign_id=0
	units[1].campaign_id=1
	c.state.over=true
	c.state.winner=0
	c.emit("treasure_pickup",{"id":2,"treasure":0})
	c.emit("out_of_action",{"id":3,"by":2})
	check(p.settle(c,LoadedDice.new([])))
	check_eq(p.data["chronicle"].size(),1)
	check_eq(p.data["chronicle"][0]["result"],"victory")
	check_eq(p.data["units"][1]["career"]["battles"],1)
	check_eq(p.data["units"][1]["career"]["pickups"],1)
	check_eq(p.data["units"][1]["career"]["takedowns"],1)
	check_eq(p.data["units"][0]["career"]["battles"],1)
	check(not CampaignChronicle.summary(p.data).is_empty())
