extends TestCase


func _campaign() -> CampaignProgress:
	var p:=CampaignProgress.new()
	p.start({"name":"Test","gold":200,"figures":[{"type":"wizard"},{"type":"thug"}]})
	return p


func test_recruit_comparison_is_non_mutating() -> void:
	var p:=_campaign()
	var previous:=p.data.duplicate(true)
	var text:=CampaignComparison.recruit_text(p,db(),"archer","thug")
	check(text.contains("Archer"))
	check(text.contains("Versus Thug"))
	check(text.contains("After hiring: 125 gc"))
	check_eq(p.data,previous)
	p.data["gold"]=0
	check(CampaignComparison.recruit_text(p,db(),"archer").contains("Need 75 more gc"))


func test_equipment_transfer_preview_uses_real_assignment() -> void:
	var p:=_campaign()
	p.data["loot"].append({"kind":"potion","potion":"healing","owner":-1})
	var previous:=p.data.duplicate(true)
	var text:=CampaignComparison.assignment(p.data,0,1,db())
	check(text.contains("Before:"))
	check(text.contains("After:"))
	check_eq(p.data,previous)
	check_eq(CampaignComparison.assignment(p.data,0,99,db()),"Assignment not permitted.")


func test_preparation_does_not_make_optional_tasks_mandatory() -> void:
	var p:=_campaign()
	p.data["xp"]=100
	p.data["games"]=1
	var before:=p.data.duplicate(true)
	var tasks:=ExpeditionStage.checklist(p.data,db(),[])
	check(not tasks.is_empty())
	for task in tasks:
		check(not task["required"])
	check_eq(p.data,before)


func test_pending_rewards_are_first_and_required() -> void:
	var p:=_campaign()
	p.data["pending_treasure"]=[{"token":0}]
	var tasks:=ExpeditionStage.checklist(p.data,db(),["Resolve rewards"])
	check_eq(tasks.size(),1)
	check(tasks[0]["required"])
	check_eq(tasks[0]["section"],0)
