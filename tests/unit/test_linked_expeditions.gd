extends TestCase


func test_limited_recovery_formula() -> void:
	check_eq(LinkedExpeditions.recovered_health(2,20,false),10)
	check_eq(LinkedExpeditions.recovered_health(8,20,false),14)
	check_eq(LinkedExpeditions.recovered_health(18,20,false),20)
	check_eq(LinkedExpeditions.recovered_health(0,15,true),7)
	check_eq(LinkedExpeditions.recovered_health(0,15,false),8)


func test_lock_and_ritual_budget() -> void:
	var d: Dictionary={"pd_linked_next":"pd_vaults","pd_linked_recovery":{"0":{"loss":8},"1":{"loss":3}},"ritual_attempts":{"0:heal":true},"units":[{"id":0,"dead":false},{"id":1,"dead":false},{"id":2,"dead":false}]}
	check(LinkedExpeditions.active(d))
	check(RedKingCampaign.economy_locked(d))
	check(RedKingCampaign.suppress_base_after(d,"pd_fire_and_ash"))
	check(RedKingCampaign.permits(d,"pd_vaults"))
	check(not RedKingCampaign.permits(d,"genie_in_the_bottle"))
	check(LinkedExpeditions.present(d,0))
	check(not LinkedExpeditions.present(d,2))
	check(LinkedExpeditions.attempted(d,0))
	check(not LinkedExpeditions.attempted(d,1))
	check_eq(LinkedExpeditions.heal_choices(d),["0","1"])
	LinkedExpeditions.heal(d,"0")
	check_eq(LinkedExpeditions.loss(d,0,0),3)
	d.erase("pd_linked_next")
	check(not RedKingCampaign.economy_locked(d))
	check(LinkedExpeditions.present(d,2))
	check_eq(LinkedExpeditions.loss(d,0,1),1)
