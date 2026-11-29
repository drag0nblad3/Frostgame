extends TestCase


func test_threats_include_known_shots_and_charge_without_mutation() -> void:
	var units: Array[Figure]=[fig("thug",0,Vector2(10,10)),fig("archer",1,Vector2(20,10)),fig("thug",1,Vector2(13,10))]
	var c:=make_game(make_board(),units,Dice.new(14))
	var rng:=c.dice._rng.state
	var results:=TacticalThreats.inspect(c.state,units[0],Vector3(10,0,10))
	var by_id: Dictionary={}
	for p in results:
		by_id[p["id"]]=p
	check(by_id.has(2))
	if by_id.has(2):
		check(by_id[2]["ranged"])
	check(by_id.has(3))
	if by_id.has(3):
		check(by_id[3]["melee"])
	check_eq(units[0].pos,Vector2(10,10))
	check_eq(c.dice._rng.state,rng)
	check(c.history.is_empty())


func test_threats_exclude_invisible_and_other_ring() -> void:
	var units: Array[Figure]=[fig("thug",0,Vector2(10,10)),fig("archer",1,Vector2(20,10)),fig("thug",1,Vector2(13,10))]
	var c:=make_game(make_board(),units,Dice.new(14))
	units[1].spell_effects["invisibility"]=true
	units[2].ring_side=1
	check(TacticalThreats.inspect(c.state,units[0],Vector3(10,0,10)).is_empty())


func test_blocked_ranged_threat_and_draft_position() -> void:
	var units: Array[Figure]=[fig("thug",0,Vector2(10,10)),fig("archer",1,Vector2(20,10))]
	var c:=make_game(make_board([["ruin",14,8,2,4]]),units,Dice.new(14))
	check(TacticalThreats.inspect(c.state,units[0],Vector3(10,0,10)).is_empty())
	var draft:=TacticalThreats.inspect(c.state,units[0],Vector3(17,0,10))
	check_eq(draft.size(),1)
	if not draft.is_empty():
		check(draft[0]["ranged"])
	check_eq(units[0].pos,Vector2(10,10))


func test_tactical_status_is_owned_and_reports_readiness() -> void:
	var units: Array[Figure]=[fig("crossbowman",0,Vector2(10,10)),fig("thug",1,Vector2(20,10))]
	var c:=make_game(make_board(),units,Dice.new(14))
	var waiting: Array[Figure]=[units[0]]
	units[0].loaded=false
	check_eq(TacticalStatus.describe(c.state,units[0],0,waiting)["text"],"READY · RELOAD")
	check(TacticalStatus.describe(c.state,units[1],0,waiting).is_empty())
	c.state.active_id=1
	units[0].actions_left=1
	units[0].spell_effects["slow"]=true
	check_eq(TacticalStatus.describe(c.state,units[0],0,waiting)["text"],"1 ACT · SLOW · RELOAD")


func test_last_action_ignores_later_bookkeeping() -> void:
	var entries: Array[Dictionary]=[{"type":"move"},{"type":"shoot"},{"type":"damage"},{"type":"end_activation"},{"type":"phase"}]
	check_eq(BattleTimeline.latest_action(entries),1)
	check_eq(BattleTimeline.latest_action([]),0)
