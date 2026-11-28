extends TestCase
## Ranking must retain the original spell and figure tie order and legality.

func _original_target_plan(c: GameController,f: Figure) -> Dictionary:
	var best: Dictionary={}
	var value:=1.5
	for id: String in c._magic.available_spells(f):
		if id not in MagicTactics.ATTACKS+MagicTactics.HINDERS+MagicTactics.BUFFS+["heal","true_sight"] and not SummonActions.CONTROL.has(id):
			continue
		for t in c.state.figures:
			if not t.in_play():
				continue
			var score:=MagicTactics.value(c,f,t,id)*BotPreference.spell_appeal(f,id)
			if score>value and BattleAction.legal(c,"cast",t.id,id):
				value=score
				best={"spell":id,"target":t.id,"score":score}
	return best


func test_ranked_casts_match_original_order() -> void:
	var s:=ScenarioLoader.load_id("skirmish",db(),terrain())
	var c:=GameController.new(s,Dice.new(19))
	var f: Figure=null
	for t in s.figures:
		if t.side==0 and t.def.role=="wizard":
			f=t
			break
	check(f!=null)
	if f==null:
		return
	s.active_id=f.id
	f.actions_left=2
	c.ai_profile_enabled=true
	var rng:=c.dice._rng.state
	var before:=c.history.size()
	var expected:=_original_target_plan(c,f)
	check_eq(MagicBot.target_plan(c,f),expected)
	check_eq(c.history.size(),before)
	check_eq(c.dice._rng.state,rng)
	for t in s.figures:
		if t.side==f.side and t!=f:
			t.health=maxi(1,t.def.health-5)
		elif t.side!=f.side:
			t.spell_effects["invisibility"]=true
	check_eq(MagicBot.target_plan(c,f),_original_target_plan(c,f))
	check_eq(c.dice._rng.state,rng)


func test_unavailable_summon_placement_is_empty() -> void:
	var f:=fig("wizard",0,Vector2(8,8))
	var c:=make_game(make_board(),[f],Dice.new(1))
	check(c.state.creature_db==null)
	for id: String in SummonActions.PLACEMENT:
		check(c._magic.summons.points(f,id,true).is_empty())
		check(c._magic.summons.points(f,id).is_empty())
