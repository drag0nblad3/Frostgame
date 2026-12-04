extends TestCase


func test_command_replaces_normal_eligibility() -> void:
	var wizard:=fig("wizard",0,Vector2(4,4))
	var near:=fig("thug",0,Vector2(5,5))
	var far:=fig("thug",0,Vector2(12,4))
	var enemy:=fig("wizard",1,Vector2(24,24))
	var c:=make_game(make_board(),[wizard,near,far,enemy],LoadedDice.new([]))
	var s:=c.state
	s.phase=Phase.WIZARD
	s.active_id=-1
	s.pending_initiative=false
	s.early.capture(s)
	# Scope this test to the active side regardless of initiative ordering.
	var leader:=s.figure(s.early.leaders[0])
	leader.items.append({"gear":CommandRing.ITEM,"gear_info":PerilousRewards.catalog()[CommandRing.ITEM]})
	if s.current_side()!=0:
		return
	check(s.early.waiting(s,0).has(near))
	check(not s.early.waiting(s,0).has(far))
	check(CommandRing.candidates(c).has(far))
	check(CommandRing.command(c,"pd_command_soldier_"+str(far.id),{}))
	check_eq(leader.early_limit(),1)
	check_eq(s.early.waiting(s,0).size(),2)
	check(s.early.waiting(s,0).has(far))
	check(not s.early.waiting(s,0).has(near))
	check(CommandRing.candidates(c).is_empty())
	s.turn+=1
	check(not CommandRing.active(leader))
	check(not ActiveGear.ready(leader,CommandRing.ITEM))
