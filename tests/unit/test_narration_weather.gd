extends TestCase


func test_headlines_follow_recorded_outcomes() -> void:
	var fight:=GameEvent.new("fight",{"winner":1,"a_roll":20,"b_roll":3,"b_dmg":6})
	check_eq(BattleNarration.headline(fight,true),"CRITICAL CLASH")
	check_eq(BattleNarration.headline(fight,false),"DEVASTATING BLOW")
	check_eq(BattleNarration.headline(GameEvent.new("fight",{"winner":-1}),false),"TIED CLASH")
	check_eq(BattleNarration.headline(GameEvent.new("shoot",{"dmg":0}),true),"")
	check_eq(BattleNarration.headline(GameEvent.new("cast_result",{"success":false,"failure_damage":2}),false),"MAGIC BACKLASH")
	check_eq(BattleNarration.headline(GameEvent.new("cast_result",{"success":true,"spent":2}),false),"MAGIC AT A COST")


func test_narration_preserves_factual_explanation() -> void:
	var event:=GameEvent.new("treasure_secured",{"id":2,"treasure":1})
	var line:="A soldier secures treasure."
	check_eq(BattleNarration.decorate(event,false,line),"TREASURE SECURED · "+line)
	check_eq(BattleNarration.decorate(event,false,""),"")
	check_eq(BattleNarration.decorate(GameEvent.new("move"),false,line),line)
	check_eq(event.data["treasure"],1)


func test_weather_profiles_are_bounded_and_scenario_specific() -> void:
	var snow:=BattleWeather.profile("worm_hunts",128)
	var dust:=BattleWeather.profile("underground_library",0)
	var ash:=BattleWeather.profile("red_king_back_into_fire",12)
	var motes:=BattleWeather.profile("red_king_bridge",0)
	check_eq(snow["kind"],"snow")
	check_eq(dust["kind"],"dust")
	check_eq(ash["kind"],"ash")
	check_eq(motes["kind"],"motes")
	for p in [snow,dust,ash,motes]:
		check(int(p["count"])<=128)
		check(float(p["lifetime"])>0.0)
		check(float(p["size"])<=0.025)


func test_weather_drift_is_deterministic_and_normalized() -> void:
	var base:=Vector3(0.3,-1,0.08)
	var a:=BattleWeather.drift(base,0.18,3.0)
	var b:=BattleWeather.drift(base,0.18,3.0)
	check_eq(a,b)
	check(is_equal_approx(a.length(),1.0))
	check(a.distance_to(BattleWeather.drift(base,0.18,4.0))<0.2)
