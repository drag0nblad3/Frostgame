extends TestCase


func test_appearance_choice_is_cosmetic_and_persists() -> void:
	var p:=CampaignProgress.new()
	p.start({"name":"Test","figures":[{"type":"wizard"},{"type":"thug"}]})
	var old: Dictionary=p.deployment()["figures"][1]
	check(CampaignAppearance.set_variant(p.data,1,6))
	var current: Dictionary=p.deployment()["figures"][1]
	check_eq(current["appearance"],6)
	check_eq(current["stat_bonus"],old["stat_bonus"])
	check_eq(current["type"],old["type"])
	check(not CampaignAppearance.set_variant(p.data,1,8))
	check(CampaignAppearance.set_variant(p.data,1,-1))
	check_eq(CampaignAppearance.variant(p.data["units"][1]),-1)


func test_titles_are_earned_and_stable() -> void:
	var unit: Dictionary={"id":1,"type":"thug","career":{"pickups":4,"battles":5}}
	check_eq(CampaignAppearance.award_title(unit),"the Relic-Seeker")
	unit["career"]["knocked_out"]=3
	check_eq(CampaignAppearance.award_title(unit),"")
	check_eq(unit["nickname"],"the Relic-Seeker")
	var dead: Dictionary={"dead":true,"career":{"takedowns":7}}
	check_eq(CampaignAppearance.award_title(dead),"")


func test_veteran_model_metadata_round_trips() -> void:
	var f:=fig("wizard",0,Vector2(4,4))
	f.campaign_id=1
	f.appearance=6
	f.survived_knockouts=2
	f.injury_types={"lost_eye":1}
	var restored:=BattleSnapshotParts.make_figure(BattleSnapshotParts.figure_data(f),db())
	check_eq(restored.appearance,6)
	check_eq(restored.survived_knockouts,2)
	check_eq(VeteranDetails.signature(restored),"1:0:2")
	check_eq(WizardSculpt.identity(restored),6)
