class_name RedKingSquatter
extends RefCounted
## The Red King pp. 24–25. All persistent encounter flags live in scenario_data.
const ID := "red_king_squatter"
const ROOM := Rect2(15.5,14,5,8)


static func active(s: GameState) -> bool:
	return s.scenario_special==ID


static func awaken_near(c: GameController,at: Vector2,side: int,height: float=0.0) -> void:
	var s := c.state
	if not active(s) or side<0 or s.scenario_data.get("troll_awake",false):
		return
	for troll in s.figures:
		if troll.in_play() and troll.def.id=="snow_troll" and maxf(0.0,Vector2(troll.pos.distance_to(at),troll.elevation-height if not s.board.floor_layout.is_empty() else 0.0).length()-2.0*Figure.BASE_RADIUS)<=10.0:
			s.scenario_data["troll_awake"]=true
			c.emit("troll_awake",{"id":troll.id})
			return


static func dormant(c: GameController,f: Figure) -> bool:
	if not active(c.state) or f.def.id!="snow_troll":
		return false
	for unit in c.state.figures:
		if unit.in_play() and unit.side>=0:
			awaken_near(c,unit.pos,unit.side,unit.elevation)
	return not c.state.scenario_data.get("troll_awake",false)


static func scent(s: GameState,f: Figure,t: Figure) -> bool:
	return active(s) and f.def.id=="snow_troll" and s.scenario_data.get("troll_awake",false) and Shooting.distance(f,t)<=10.0


static func _xp_once(c: GameController,side: int,key: String,xp: int) -> void:
	var flags: Dictionary=c.state.scenario_data.get("squatter_xp",{})
	var id := "%d:%s"%[side,key]
	if flags.has(id):
		return
	flags[id]=true
	c.state.scenario_data["squatter_xp"]=flags
	c.emit("squatter_xp",{"side":side,"xp":xp,"reason":key})


static func permit_step(c: GameController,f: Figure,at: Vector2,height: float=NAN) -> bool:
	if not active(c.state):
		return true
	var s := c.state
	var target_height:=f.elevation if is_nan(height) else height
	if not ROOM.has_point(at) or (ROOM.has_point(f.pos) and f.elevation<0.5) or target_height>=0.5:
		awaken_near(c,at,f.side,target_height)
		return true
	var passed: Dictionary=s.scenario_data.get("squatter_passed",{})
	if not passed.has(f.id):
		var automatic := f.is_undead() or f.def.traits.has("construct")
		var roll := 20 if automatic else StatRoll.will_raw(c,f,14,f.effective_will()+f.roll_penalty())
		var success := automatic or StatRoll.succeeds(roll,f.effective_will()+f.roll_penalty(),14)
		c.emit("squatter_will",{"id":f.id,"roll":roll,"success":success})
		if not success:
			var failed: Dictionary=s.scenario_data.get("squatter_failed",{})
			failed[f.id]=s.turn
			s.scenario_data["squatter_failed"]=failed
			f.actions_left=0
			return false
		passed[f.id]=true
		s.scenario_data["squatter_passed"]=passed
	if f.side>=0 and f.def.role in ["wizard","apprentice"]:
		_xp_once(c,f.side,"central_room",20)
	awaken_near(c,at,f.side,target_height)
	return true


static func failed_this_turn(s: GameState,f: Figure) -> bool:
	return active(s) and int(s.scenario_data.get("squatter_failed",{}).get(f.id,-1))==s.turn


static func record_contact(c: GameController) -> void:
	if not active(c.state):
		return
	for f in c.state.figures:
		if not f.in_play() or f.side<0 or f.def.role not in ["wizard","apprentice"]:
			continue
		for enemy in Contact.enemies_of(c.state.figures,f):
			if enemy.def.id=="blood_marked_berserker":
				_xp_once(c,f.side,"berserker_combat",10)


static func record_kill(c: GameController,victim: Figure,attacker: Figure) -> void:
	if not active(c.state) or victim.side>=0 or attacker.side<0:
		return
	if victim.def.id=="blood_marked_berserker":
		c.emit("squatter_xp",{"side":attacker.side,"xp":5,"reason":"berserker_killed"})
	elif victim.def.id=="snow_troll":
		c.emit("squatter_xp",{"side":attacker.side,"xp":20,"reason":"troll_killed"})


static func end_turn(c: GameController) -> void:
	var s := c.state
	if not active(s) or s.turn<1 or s.turn>6 or s.creature_db==null or not s.creature_db.available("blood_marked_berserker"):
		return
	var corner := c.dice.pick(4)
	var target := Vector2(0.5 if corner%2==0 else s.board.size.x-0.5,0.5 if corner<2 else s.board.size.y-0.5)
	if not s.board.floor_layout.is_empty():
		var landing: Variant=BattlePlacement.nearest_ground(s,target,3.0)
		if landing!=null:
			c._encounters._spawn_on_floor("blood_marked_berserker",landing)
		return
	var grid := MoveGrid.new(s.board,null,s.figures)
	var nodes: Array[Vector2i]=[]
	var center := MovePlanner.node_at(target)
	for x in range(-6,7):
		for y in range(-6,7):
			var n := center+Vector2i(x,y)
			if grid.open(n):
				nodes.append(n)
	nodes.sort_custom(func(a: Vector2i,b: Vector2i) -> bool:return MoveGrid.to_pos(a).distance_squared_to(target)<MoveGrid.to_pos(b).distance_squared_to(target))
	if not nodes.is_empty():
		c._encounters._spawn_at("blood_marked_berserker",MoveGrid.to_pos(nodes[0]))


static func treasure_target(s: GameState,f: Figure) -> Variant:
	if not active(s) or f.def.id!="blood_marked_berserker":
		return null
	var best: Variant=null
	var distance := INF
	for token in s.treasures:
		if not token.unresolved():
			continue
		var carrier := s.figure(token.carrier_id)
		var at := carrier.pos if carrier!=null else token.pos
		var d := f.pos.distance_to(at)
		if d<distance:
			distance=d
			best=at
	return best


static func approach_treasure(s: GameState,f: Figure,r: MoveReach,at: Vector2) -> Variant:
	if f.pos.distance_to(at)<=Figure.BASE_RADIUS+TreasureRules.TOKEN_RADIUS+0.25:
		return null
	var field := MovePlanner.distance_field(s.board,at)
	var best_distance: float=field.get(MovePlanner.node_at(f.pos),INF)
	var best: Variant=null
	for node: Vector2i in r.nodes():
		var d: float=field.get(node,INF)
		if d<best_distance-0.25:
			best_distance=d
			best=node
	return best


## Same special pursuit as the flat-board creature policy, with real
## support identity and a legal route prefix rather than a random heading.
static func approach_floor_treasure(c: GameController,f: Figure,reach: LayeredReach,grid: LayeredGrid) -> bool:
	var target: Variant=null
	var best:=INF
	var layout:=grid.layout
	for token in c.state.treasures:
		if not token.unresolved() or token.ring_side!=f.ring_side:
			continue
		var carrier:=c.state.figure(token.carrier_id)
		var n:=layout.node(carrier.surface_id,carrier.pos) if carrier!=null else layout.node(token.surface_id,token.pos)
		if n.z<0:
			continue
		var distance:=layout.world(reach.start).distance_to(layout.world(n))
		if distance<best:
			best=distance
			target=n
	if target==null or best<=Figure.BASE_RADIUS+TreasureRules.TOKEN_RADIUS+0.25:
		return false
	var dest: Vector3i=target
	var heuristic:=func(n: Vector3i) -> float:return maxf(0.0,layout.coarse_distance(n,dest)-0.8)
	var evaluate:=func(n: Vector3i) -> float:return 0.0 if n.z==dest.z and layout.point(n).distance_to(layout.point(dest))<=0.8 else INF
	var route:=LayeredCombatRoute.search_or_reuse(grid,reach.start,heuristic,evaluate,reach,"berserker_loot",false,BotPreference.route_budget(f))
	if route.is_empty():
		return false
	var path: Array[Vector3i]=route["path"]
	for i in range(path.size()-1,0,-1):
		if reach.can_reach(path[i]):
			return c.move_from_fresh_reach(path[i],reach)
	return false
