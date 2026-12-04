extends TestCase


func _profile() -> ContentProfile:
	var packs:=ContentProfile.registered().duplicate(true)
	packs["perilous_dark"]["status"]="playtest"
	return ContentProfile.new(["perilous_dark"],packs)


func test_trail_reuses_location_history() -> void:
	var profile:=_profile()
	var d: Dictionary={}
	check_eq(CampaignExpeditions.next(d,profile),"pd_writhing_fumes")
	d["location_visits"]={"pd_writhing_fumes":{"wins":1,"visits":1}}
	check_eq(CampaignExpeditions.next(d,profile),"pd_ishers_weapon_shop")
	d["location_visits"]["pd_ishers_weapon_shop"]={"wins":0,"visits":1}
	check_eq(CampaignExpeditions.next(d,profile),"pd_ishers_weapon_shop")
	d["location_visits"]["pd_ishers_weapon_shop"]["wins"]=1
	d["location_visits"]["pd_dog_days"]={"wins":1,"visits":1}
	check_eq(CampaignExpeditions.next(d,profile),"pd_reavers_crypt")
	for id in profile.packs["perilous_dark"]["content"]["scenarios"]:
		d["location_visits"][id]={"wins":1,"visits":1}
	check_eq(CampaignExpeditions.next(d,profile),"")
	check_eq(CampaignExpeditions.summary(d,profile).size(),11)


func test_core_and_development_profiles_expose_no_trail() -> void:
	check(CampaignExpeditions.summary({},ContentProfile.new()).is_empty())
	var locked:=ContentProfile.registered().duplicate(true)
	locked["perilous_dark"]["status"]="development"
	check(CampaignExpeditions.summary({},ContentProfile.new(["perilous_dark"],locked)).is_empty())
