extends TestCase


func test_equal_fight_distribution_and_no_rng() -> void:
	var units: Array[Figure]=[fig("thug",0,Vector2(10,10)),fig("thug",1,Vector2(11,10))]
	var c:=make_game(make_board(),units,LoadedDice.new([12,13]))
	c.state.active_id=1
	c.state.active().actions_left=2
	var p: Dictionary=BattleAction.attack_preview(c,"fight",2).get("prediction",{})
	check(not p.is_empty())
	if p.is_empty():
		return
	check_eq(p["outcomes"],400)
	check_eq(p["wins"],190)
	check_eq(p["ties"],20)
	check_eq(p["hurt_actor"],p["hurt_target"])
	check_eq(p["mean_received"],p["mean_dealt"])
	check_eq((c.dice as LoadedDice).queue,[12,13])
	check_eq(units[0].actions_left,2)
	check_eq(units[1].health,10)


func test_shoot_prediction_matches_uncached_resolution() -> void:
	var units: Array[Figure]=[fig("archer",0,Vector2(10,10)),fig("thug",1,Vector2(20,10))]
	var c:=make_game(make_board([["rubble",14,8,2,4]]),units,LoadedDice.new([12,13]))
	c.state.active_id=1
	c.state.active().actions_left=2
	c.state.critical_hits=true
	var p: Dictionary=BattleAction.attack_preview(c,"shoot",2).get("prediction",{})
	check(not p.is_empty())
	if p.is_empty():
		return
	var sum:=0
	var hurt:=0
	var lethal:=0
	for a in range(1,21):
		for b in range(1,21):
			var dmg:=int(Shooting.resolve_rolls(c.state.board,units[0],units[1],a,b,true)["dmg"])
			sum+=dmg
			hurt+=1 if dmg>0 else 0
			lethal+=1 if dmg>=units[1].health else 0
	check_eq(p["hurt_target"],hurt)
	check_eq(p["lethal_target"],lethal)
	check_eq(p["mean_dealt"],float(sum)/400)
	check_eq(p["hurt_actor"],0)
	check_eq((c.dice as LoadedDice).queue,[12,13])


func test_random_target_forecast_is_explicitly_conditional() -> void:
	var units: Array[Figure]=[fig("archer",0,Vector2(10,10)),fig("thug",1,Vector2(20,10)),fig("thug",0,Vector2(21,10))]
	var c:=make_game(make_board(),units,Dice.new(1))
	c.state.active_id=1
	c.state.active().actions_left=2
	var p:=BattleAction.attack_preview(c,"shoot",2)
	check(p.get("random_target",false))
	check(CombatPrediction.describe(p.get("prediction",{}),false,true).contains("if the shot selects this figure"))
