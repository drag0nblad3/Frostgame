extends TestCase

func test_preferences_are_bounded_stable_and_leave_creatures_unchanged() -> void:
	var f:=fig("knight",0,Vector2(4,4))
	var c:=make_game(make_board(),[f],Dice.new(19))
	var before:=c.dice._rng.state
	var first:=BotPreference.variation(c.state,f,8,"shot")
	check_eq(first,BotPreference.variation(c.state,f,8,"shot"))
	var different:=false
	for turn in range(1,10):
		c.state.turn=turn
		var v:=BotPreference.appeal(c.state,f,8,"shot")
		check(v>=0.68 and v<=1.32)
		different=different or not is_equal_approx(v,1.0+0.22*first)
	check(different)
	check_eq(c.dice._rng.state,before)
	f.side=-1
	check_eq(BotPreference.appeal(c.state,f,8,"shot"),1.0)

func test_firing_sample_is_bounded_and_contains_only_supplied_positions() -> void:
	var f:=fig("archer",0,Vector2(4,4))
	var c:=make_game(make_board(),[f],Dice.new(19))
	var nodes: Array=[]
	for i in 200:
		nodes.append(Vector3i(i,1,0))
	var sample:=BotPreference.positions(c.state,f,nodes)
	check(sample.size()>=20 and sample.size()<=BotPreference.SHOT_POSITIONS)
	check_eq(sample,BotPreference.positions(c.state,f,nodes))
	for n in sample:
		check(nodes.has(n))
	f.side=-1
	check_eq(BotPreference.positions(c.state,f,nodes),nodes)

func test_contact_neighborhood_respects_overlapping_floors() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0},{"id":"deck","rect":[8,8,5,5],"level":3}]}
	var f:=fig("knight",0,Vector2(9,10))
	var enemy:=fig("thug",1,Vector2(10,10))
	f.surface_id="street"
	enemy.surface_id="deck"
	enemy.elevation=3.0
	var c:=make_game(b,[f,enemy],Dice.new(19))
	var l:=b.floor_geometry()
	var grid:=LayeredGrid.new(l,f,c.state.figures)
	check(grid.open(l.node("street",enemy.pos)))
	check(not grid.stops(l.node("street",f.pos)))
	check(not grid.open(l.node("deck",enemy.pos)))
	check(grid.stops(l.node("deck",Vector2(9,10))))


func test_individual_tendencies_are_independent_of_type_and_turn() -> void:
	var f:=fig("knight",0,Vector2(4,4))
	var other:=fig("archer",0,Vector2(6,4))
	var c:=make_game(make_board(),[f,other],Dice.new(5))
	var original:=BotPreference.profile(f)
	check(original!=BotPreference.profile(other))
	c.state.turn=10
	check_eq(BotPreference.profile(f),original)
	var definition:=f.def
	f.def=other.def
	check_eq(BotPreference.profile(f),original)
	f.def=definition
	f.campaign_id=24
	other.campaign_id=24
	check_eq(BotPreference.profile(f),BotPreference.profile(other))


func test_loyalty_responds_to_threatened_companions_without_role_lock() -> void:
	var f:=fig("thug",0,Vector2(4,4))
	var ally:=fig("archer",0,Vector2(8,4),2)
	var enemy:=fig("knight",1,Vector2(9,4),3)
	var c:=make_game(make_board(),[f,ally,enemy],Dice.new(19))
	# Use a nonzero loyalty identity without prescribing a soldier type.
	for id in range(10,100):
		f.campaign_id=id
		if BotPreference.trait_value(f,"loyalty")>0.25:
			break
	var ordinary:=BotPreference.ally_pressure(c.state,f,enemy)
	check(ordinary>0.0)
	ally.treasure_id=0
	var carrier:=BotPreference.ally_pressure(c.state,f,enemy)
	check(carrier>ordinary)
	var original:=f.def
	f.def=ally.def
	check_eq(BotPreference.ally_pressure(c.state,f,enemy),carrier)
	f.def=original
	enemy.pos=Vector2(20,20)
	check_eq(BotPreference.ally_pressure(c.state,f,enemy),0.0)
	f.side=-1
	enemy.pos=Vector2(9,4)
	check_eq(BotPreference.ally_pressure(c.state,f,enemy),0.0)


func test_treasure_cooperation_respects_ally_availability_and_support() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0},{"id":"deck","rect":[10,6,6,6],"level":3}]}
	var f:=fig("thug",0,Vector2(4,8))
	var ally:=fig("archer",0,Vector2(12,8),2)
	f.surface_id="street"
	ally.surface_id="street"
	var c:=make_game(b,[f,ally],Dice.new(19))
	var token:=TreasureToken.new(0,Vector2(14,8))
	token.surface_id="street"
	c.state.treasures.append(token)
	var rng:=c.dice._rng.state
	var competition:=BotPreference.treasure_penalty(c.state,f,token)
	check(competition>0.0)
	ally.activated=true
	check_eq(BotPreference.treasure_penalty(c.state,f,token),0.0)
	ally.activated=false
	ally.surface_id="deck"
	ally.elevation=3.0
	check_eq(BotPreference.treasure_penalty(c.state,f,token),0.0)
	ally.surface_id="street"
	ally.elevation=0.0
	ally.treasure_id=1
	check_eq(BotPreference.treasure_penalty(c.state,f,token),0.0)
	ally.treasure_id=-1
	check_eq(BotPreference.treasure_penalty(c.state,f,token),competition)
	check_eq(c.dice._rng.state,rng)

## Compare the optimized scan with the original node-major decision,
## including hidden targets, different heights and deterministic tie order.
func test_charge_scan_preserves_original_selection() -> void:
	var f:=fig("knight",0,Vector2(4,4))
	var a:=fig("thug",1,Vector2(8,4))
	var b:=fig("thug",1,Vector2(8,6))
	var ally:=fig("thug",0,Vector2(6,4))
	var c:=make_game(make_board(),[f,a,b,ally],Dice.new(19))
	var reach:=MoveReach.new()
	for n: Vector2i in [MovePlanner.node_at(Vector2(7,4)),MovePlanner.node_at(Vector2(7,6)),MovePlanner.node_at(Vector2(7.5,4)),MovePlanner.node_at(Vector2(7.5,6))]:
		reach.cost[n]=3.0
	var rng:=c.dice._rng.state
	check(not BotTargets.charge_spot(c.state,f,reach).is_empty())
	check_eq(BotTargets.charge_spot(c.state,f,reach),_original_charge(c.state,f,reach))
	a.spell_effects["invisibility"]=true
	check_eq(BotTargets.charge_spot(c.state,f,reach),_original_charge(c.state,f,reach))
	b.elevation=3.0
	check(BotTargets.charge_spot(c.state,f,reach).is_empty())
	check_eq(c.dice._rng.state,rng)


func _original_charge(s: GameState,f: Figure,r: MoveReach) -> Dictionary:
	var best: Dictionary={}
	var best_score:=INF
	for n: Vector2i in r.nodes():
		var at:=MoveGrid.to_pos(n)
		for t in s.figures:
			if t.side==f.side or not t.in_play() or RingworldBot.protected_key(s,f,t) or t.ring_side!=f.ring_side or not IllusionRules.visible_to(s.figures,f,t) or not Contact.touching(at,t.pos) or absf(s.board.height_at(at)-t.elevation)>=0.5:
				continue
			var score: float=t.health*10.0/BotPreference.appeal(s,f,t.id,"charge")+r.cost[n]+(0.0 if BotTargets.can_harm(f,t,f.melee) else 1000.0)
			if RedKingTethers.pylon(t) or RedKingRingworld.key_master(t) or RedKingMadMan.is_ryce(t):
				score-=50.0
			if score<best_score:
				best_score=score
				best={"node":n,"target":t}
	return best


func test_empty_enemy_set_skips_destination_scans() -> void:
	var f:=fig("archer",0,Vector2(4,4))
	var c:=make_game(make_board(),[f],Dice.new(19))
	var reach:=MoveReach.new()
	reach.cost[Vector2i(10,8)]=1.0
	check(BotTargets.charge_spot(c.state,f,reach).is_empty())
	check(BotTargets.shooting_spot(c.state,f,reach).is_empty())


func test_casting_risk_varies_with_identity_and_never_spends_reserve() -> void:
	var f:=fig("wizard",0,Vector2(4,4))
	var budgets: Dictionary={}
	var thresholds: Dictionary={}
	for identity in range(100):
		f.campaign_id=identity
		f.health=f.def.health
		var budget:=BotPreference.casting_health_budget(f)
		budgets[budget]=true
		thresholds[BotPreference.healing_threshold(f)]=true
		check(budget>=0 and budget<=3)
		check_eq(budget,BotPreference.casting_health_budget(f))
		for health in range(1,6):
			f.health=health
			check(BotPreference.casting_health_budget(f)<=maxi(0,health-2))
	check(budgets.size()>1)
	check(thresholds.size()>1)


func test_activation_order_is_stable_and_prioritizes_unengaged_carrier() -> void:
	var a:=fig("thug",0,Vector2(4,4))
	var b:=fig("archer",0,Vector2(6,4))
	var c:=make_game(make_board(),[a,b],Dice.new(19))
	var options: Array[Figure]=[a,b]
	var rng:=c.dice._rng.state
	var first:=Bot.pick_from(c.state,options)
	check(options.has(first))
	check_eq(first,Bot.pick_from(c.state,options))
	a.treasure_id=0
	check_eq(Bot.pick_from(c.state,options),a)
	check_eq(c.dice._rng.state,rng)
	check_eq(c.history.size(),0)


func test_loyalty_affects_support_without_changing_spell_effects() -> void:
	var f:=fig("wizard",0,Vector2(4,4))
	var ally:=fig("thug",0,Vector2(6,4))
	var enemy:=fig("thug",1,Vector2(8,4))
	var highest:=0.0
	var lowest:=INF
	for identity in range(100):
		f.campaign_id=identity
		var value:=BotPreference.support_appeal(f,ally)
		highest=maxf(highest,value)
		lowest=minf(lowest,value)
		check_eq(BotPreference.support_appeal(f,enemy),1.0)
		check(value>=0.75 and value<=1.4)
	check(highest-lowest>0.2)
	f.side=-1
	check_eq(BotPreference.support_appeal(f,ally),1.0)
