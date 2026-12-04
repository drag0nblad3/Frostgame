class_name RatFlute
extends RefCounted
const ITEM := "gear_pd_rat_flute"
const SKIP := "pd_rat_skip"
const CALM := "pd_rat_calm_turn"
const INTERRUPT := "pd_rat_interrupt"


static func can_play(c: GameController) -> bool:
	var f:=c.state.active()
	return c.can_act() and f!=null and ActiveGear.has(f,ITEM) and not MagicEquipment.suppressed(f) and not Contact.in_combat(c.state.figures,f)


static func command(c: GameController,key: String,_args: Dictionary) -> Variant:
	if key!="pd_rat_flute":
		return null
	if not can_play(c):
		return false
	var f:=c.state.active()
	c._spend(f)
	c.emit("gear_used",{"id":f.id,"gear":ITEM})
	var enraged: Array[int]=[]
	for rat in c.state.figures:
		if not visible_rat(c,f,rat):
			continue
		var raw:=StatRoll.will_raw(c,rat,16,rat.effective_will()+rat.roll_penalty())
		var success:=StatRoll.succeeds(raw,rat.effective_will()+rat.roll_penalty(),16)
		c.emit("creature_test",{"id":rat.id,"trait":"rat_flute","roll":raw,"tn":16,"success":success})
		if raw==20:
			enraged.append(rat.id)
			c.emit("rat_enraged",{"id":rat.id,"target":f.id})
		elif not success:
			rat.used_gear[SKIP]=true
			rat.used_gear[CALM]=c.state.turn
	if not enraged.is_empty():
		c.state.scenario_data[INTERRUPT]={"target":f.id,"queue":enraged}
		_next(c)
	return true


static func visible_rat(c: GameController,f: Figure,rat: Figure) -> bool:
	return rat!=f and rat.def.id=="giant_rat" and rat.in_play() and rat.ring_side==f.ring_side and IllusionRules.visible_to(c.state.figures,f,rat) and LineOfSight.check_figures(c.state.board,f,rat).clear


static func bot_wants(c: GameController,f: Figure) -> bool:
	if not can_play(c) or c.state.active()!=f or f.side<0:
		return false
	var pressure:=0
	for rat in c.state.figures:
		if not visible_rat(c,f,rat):
			continue
		if rat.side==f.side:
			return false
		if skips(rat):
			continue
		for ally in c.state.side_figures(f.side):
			if ally.ring_side==rat.ring_side and Shooting.distance(ally,rat)<=float(rat.effective_move())+Contact.CONTACT:
				pressure+=1
				break
	return pressure>=2 or (pressure>=1 and f.health<=4)


static func skips(f: Figure) -> bool:
	return f!=null and f.used_gear.get(SKIP,false)


static func finish_activation(f: Figure) -> void:
	f.used_gear.erase(SKIP)


static func movement_exempt(_mover: Figure,other: Figure) -> bool:
	if other==null or other.battle_ref==null:
		return false
	var s:=other.battle_ref.get_ref() as GameState
	if s==null:
		return false
	if _mover!=null and interrupting(s):
		var p: Dictionary=s.scenario_data[INTERRUPT]
		if _mover.id==int(p.get("rat",-1)) and other.id!=int(p["target"]):
			return true
	return other.def.id=="giant_rat" and int(other.used_gear.get(CALM,-1))==s.turn

static func interrupting(s: GameState) -> bool:
	return s.scenario_data.has(INTERRUPT)


static func _next(c: GameController) -> void:
	var p: Dictionary=c.state.scenario_data[INTERRUPT]
	var target:=c.state.figure(int(p["target"]))
	while not p["queue"].is_empty() and target.in_play():
		var rat:=c.state.figure(int(p["queue"].pop_front()))
		if rat==null or not rat.in_play():
			continue
		p["rat"]=rat.id
		p["saved"]=BattleSnapshot.pack(rat,["actions_left","moves_taken","acted","non_moves","used_stored_action"])
		p["side"]=rat.side
		p["controller"]=rat.controller_id
		# Enraged rats attack even if the flute wearer previously controlled them.
		rat.side=-1
		c.state.active_id=rat.id
		rat.actions_left=rat.action_limit()
		rat.moves_taken=0
		rat.acted=false
		rat.non_moves=0
		rat.used_stored_action=false
		# The interruption itself is the next activation, including a prior skip.
		if skips(rat):
			finish_activation(rat)
		c.emit("activate",{"id":rat.id,"interrupt":true})
		return
	c.state.active_id=target.id
	c.state.scenario_data.erase(INTERRUPT)


static func finish_interrupt(c: GameController,f: Figure) -> bool:
	if not interrupting(c.state):
		return false
	var p: Dictionary=c.state.scenario_data[INTERRUPT]
	if int(p.get("rat",-1))!=f.id:
		return false
	BattleSnapshot.restore(f,p["saved"],["actions_left","moves_taken","acted","non_moves","used_stored_action"])
	if f.side==-1 and f.controller_id==int(p["controller"]):
		f.side=int(p["side"])
	_next(c)
	return true


static func play_interrupt(c: GameController,f: Figure) -> void:
	var p: Dictionary=c.state.scenario_data[INTERRUPT]
	var t:=c.state.figure(int(p["target"]))
	if t==null or not t.in_play() or not f.in_play() or f.actions_left<=0 or c.awaiting_reaction():
		return
	if c.can_fight(t.id):
		c.fight(t.id)
		return
	if f.moves_taken>0 or not c.can_move():
		return
	if c.state.board.floor_layout.is_empty():
		var reach:=c.reach()
		var best: Variant=null
		var distance:=f.pos.distance_to(t.pos)
		for n: Vector2i in reach.nodes():
			var d:=MoveGrid.to_pos(n).distance_to(t.pos)
			if d<distance-0.001:
				distance=d
				best=n
		if best!=null:
			c.move_from_fresh_flat_reach(best,reach)
	else:
		var reach:=c.layered_reach()
		var layout:=c.state.board.floor_geometry()
		var best: Variant=null
		var distance:=BattleSpace.center(f).distance_to(BattleSpace.center(t))
		for n: Vector3i in reach.cost:
			var d:=layout.world(n).distance_to(BattleSpace.center(t))
			if d<distance-0.001:
				distance=d
				best=n
		if best!=null:
			c.move_from_fresh_reach(best,reach)
	if not c.awaiting_reaction() and c.can_fight(t.id):
		c.fight(t.id)
