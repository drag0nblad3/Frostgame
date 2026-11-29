extends TestCase


func test_ruler_reports_three_dimensional_distance() -> void:
	var description:=BattleRuler.describe(Vector3.ZERO,Vector3(3,4,0))
	check(description.contains("Straight 5.00"))
	check(description.contains("Horizontal 3.00"))
	check(description.contains("Rise +4.00"))
	check(BattleRuler.describe(Vector3(0,4,0),Vector3.ZERO).contains("Rise -4.00"))


func test_ruler_reset_is_view_only() -> void:
	var ruler:=BattleRuler.new()
	ruler.start=Vector3(1,0,1)
	ruler.finish=Vector3(2,3,4)
	ruler.reset()
	check(ruler.start==null)
	check(ruler.finish==null)


func test_adaptive_pacing_prioritizes_consequences() -> void:
	var move:=GameEvent.new("move",{})
	var defeat:=GameEvent.new("out_of_action",{})
	var spell_move:=GameEvent.new("layered_move",{"teleport":true})
	var heavy:=GameEvent.new("damage",{"amount":8})
	var light:=GameEvent.new("damage",{"amount":1})
	check(BattlePresentation.adaptive_speed(move,1.0)>1.0)
	check(BattlePresentation.adaptive_speed(defeat,1.0)<1.0)
	check(BattlePresentation.adaptive_speed(spell_move,1.0)<BattlePresentation.adaptive_speed(move,1.0))
	check(BattlePresentation.adaptive_speed(heavy,1.0)<BattlePresentation.adaptive_speed(light,1.0))
	check(is_equal_approx(BattlePresentation.adaptive_speed(move,2.0),BattlePresentation.adaptive_speed(move,1.0)*2.0))


func test_objective_score_distinguishes_carried_and_banked() -> void:
	var units: Array[Figure]=[fig("thug",0,Vector2(10,10)),fig("thug",1,Vector2(20,20))]
	var c:=make_game(make_board(),units,Dice.new(1))
	var carried:=TreasureToken.new(0,Vector2(10,10))
	carried.carrier_id=1
	units[0].treasure_id=0
	var secured:=TreasureToken.new(1,Vector2(12,12))
	secured.secured_by=0
	c.state.treasures.append(carried)
	c.state.treasures.append(secured)
	check(BattleObjectiveSummary.side_score(c.state,0).contains("1 secured +1 carried"))
	check(BattleObjectiveSummary.side_score(c.state,1).contains("0 secured"))
	check(not BattleObjectiveSummary.side_score(c.state,1).contains("carried"))
