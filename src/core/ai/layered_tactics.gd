class_name LayeredTactics
extends RefCounted
## Evaluate shortcuts to actual treasure/contact objectives. No spell can
## bypass the controller's placement, action, sight or null-field checks.


static func loot_nodes(s: GameState,layout: FloorLayout,grid: LayeredGrid) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for t in s.treasures:
		if not t.on_ground() or t.frozen or (grid.mover!=null and grid.mover.ring_side!=t.ring_side):
			continue
		var center := layout.node(t.surface_id,t.pos)
		if center.z<0:
			continue
		var radius:=ceili((Figure.BASE_RADIUS+TreasureRules.TOKEN_RADIUS+0.01)/MoveGrid.STEP)+1
		for dx in range(-radius,radius+1):
			for dy in range(-radius,radius+1):
				var n := center+Vector3i(dx,dy,0)
				if grid.open(n) and layout.point(n).distance_to(t.pos)<=Figure.BASE_RADIUS+TreasureRules.TOKEN_RADIUS+0.01:
					out.append(n)
	return out


static func shortcut(c: GameController,f: Figure,layout: FloorLayout,reach: LayeredReach,long_route: LayeredReach,grid: LayeredGrid,goal: Variant) -> bool:
	if f.treasure_id>=0 or goal==reach.start:
		return false
	var walk_cost: float = long_route.cost.get(goal,INF)
	if walk_cost<=MoveRules.allowance(f)+0.001:
		return false
	if not CasterLoadout.is_caster(f.def.role) or not c.can_act() or ScenarioNull.muted(f) or f.health<=3:
		return false
	if c._magic.available_spell(f,"bridge") and LayeredBridgeTactics.try_cast(c,f,layout,long_route,grid):
		return true
	var candidates: Array[Vector3i]=[]
	if c._magic.available_spell(f,"teleport"):
		candidates=loot_nodes(c.state,layout,grid)
	var best: Variant = null
	var gain := 3.0
	for n in candidates:
		var saved: float = long_route.cost.get(n,100.0)-MoveRules.allowance(f)
		if saved<=gain or reach.can_reach(n) or not LayeredMagic.can_teleport(c,n):
			continue
		best=n
		gain=saved
	if best!=null and BattleSpellAction.execute(c,"place",{"spell":"teleport","at":best}):
		return resolve(c)
	# Leap a friendly soldier to a token if its ordinary move cannot get
	# there. A landed target cannot pick up until the next turn.
	if not c._magic.available_spell(f,"leap"):
		return false
	for t in c.state.figures:
		if t==f or t.activated or t.magic_exhausted or t.treasure_id>=0 or not LayeredLeap.eligible(c,t):
			continue
		var target_grid := LayeredGrid.new(layout,t,c.state.figures)
		var start := layout.node(t.surface_id,t.pos)
		var normal := LayeredReach.search(target_grid,start,MoveRules.allowance(t))
		for n in loot_nodes(c.state,layout,target_grid):
			if normal.can_reach(n) or layout.world(start).distance_to(layout.world(n))<MoveRules.allowance(t)+1.0:
				continue
			if BattleSpellAction.execute(c,"move",{"spell":"leap","target":t.id,"at":n}):
				return resolve(c)
	return false


## Called only after a spell declaration has been accepted. A Beauty or
## resistance reaction can suspend that declaration before a roll exists.
## Do not continue planning or issue a movement using a stale reach field.
static func resolve(c: GameController) -> bool:
	if not c.awaiting_reaction() and not c.state.pending_cast.is_empty():
		MagicBot.resolve(c)
	return true


## Consider the same compound routes offered to the player, but only where
## an aerial shortcut is plausible. Compare progress with normal walking.
## This is deliberately a local heuristic, not an optimal multi-turn search.
static func aerial_progress(c: GameController,f: Figure,layout: FloorLayout,reach: LayeredReach,extracting: bool,quarry: Figure=null,shared_grid: LayeredGrid=null) -> bool:
	var s:=c.state
	if (f.side<0 and quarry==null) or reach.start.z<0 or PlaneWalk.uses_direct(f) or FuryRules.target(s,f)!=null or not reach.air_paths.is_empty():
		return false
	var support:=layout.surfaces[reach.start.z]
	var authored: bool=not s.board.floor_layout.get("jumps",[]).is_empty()
	var flat_street:=support.id=="street" and support.profiles.is_empty() and is_equal_approx(support.level,support.end_level)
	if flat_street and not authored and s.board.void_regions.is_empty():
		return false
	var origin:=layout.world(reach.start)
	var exits: Array[PackedVector3Array]=[]
	var objective: Variant=null
	if quarry!=null:
		objective=BattleSpace.center(quarry)
	elif extracting:
		exits=MagicBot._leap_exit_segments(s,layout,f.side)
		if exits.is_empty():
			return false
	else:
		var nearest:=INF
		if not f.def.traits.has("animal") and not RuleHooks.any("cannot_carry_treasure",[s,f]) and not BotPreference.prefers_combat(s,f):
			for token in s.treasures:
				if not token.on_ground() or token.ring_side!=f.ring_side:
					continue
				var height:=TreasureRules.token_height(s,token)
				if is_nan(height):
					continue
				var at:=Vector3(token.pos.x,height,token.pos.y)
				var score:=origin.distance_to(at)+BotPreference.variation(s,f,token.id,"aerial_loot")+BotPreference.treasure_penalty(s,f,token)
				if score<nearest:
					nearest=score
					objective=at
		if objective==null:
			for enemy in s.figures:
				if not enemy.in_play() or enemy.side==f.side or enemy.ring_side!=f.ring_side or RingworldBot.protected_key(s,f,enemy) or WormRider.ignored(f,enemy) or (RedKingMadMan.hunter(f) and RedKingMadMan.is_ryce(enemy)) or not IllusionRules.visible_to(s.figures,f,enemy) or not BotTargets.can_harm(f,enemy,f.melee):
					continue
				var at:=BattleSpace.center(enemy)
				var score:=origin.distance_to(at)/BotPreference.threat_appeal(f,enemy)
				if score<nearest:
					nearest=score
					objective=at
	if objective==null and exits.is_empty():
		return false
	var distance:=func(at: Vector3) -> float:
		return MagicBot._leap_exit_distance(exits,at) if extracting and quarry==null else at.distance_to(objective)
	var initial:=float(distance.call(origin))
	var walking:=initial
	for n: Vector3i in reach.cost:
		if quarry!=null and Contact.touches_position(quarry,layout.point(n),layout.height(n),layout.surface_id(n)):
			return false
		walking=minf(walking,float(distance.call(layout.world(n))))
	# Do not interrupt ordinary movement that already reaches the objective.
	if quarry==null and (walking<=0.8 or initial<=1.5):
		return false
	# Do not pay to explore aerial combinations when ordinary walking
	# already makes near-full progress toward the same strategic objective.
	if initial-walking>=MoveRules.allowance(f)*0.7:
		return false
	var caution:=BotPreference.trait_value(f,"caution")
	var best_score:=initial-walking+0.65+0.6*caution
	var best: Variant=null
	var mode:=""
	var chosen_plan: Dictionary={}
	var grid:=shared_grid if shared_grid!=null else LayeredGrid.new(layout,f,s.figures)
	grid.memoize_edges=true
	grid.ai_work=c.ai_work
	for kind: String in ["jump","drop_down"]:
		if kind=="drop_down" and flat_street:
			continue
		var budget:=BotPreference.aerial_budget(f)
		if not grid.spend_ai_work(100+budget*20):
			break
		var started:=c.ai_begin()
		var plans:=LayeredJump.plans(c,true,true,grid,false,distance,budget) if kind=="jump" else LayeredDrop.plans(c,true,grid,reach,false,distance,budget)
		c.ai_end("aerial_"+kind,started)
		# Rank cheap geometry first, then sample a bounded shortlist; do not
		# lose every useful landing merely because a floor has many cells.
		var shortlist: Array[Dictionary]=[]
		for n: Vector3i in plans:
			var progress:=initial-float(distance.call(layout.world(n)))
			if progress>0.25:
				shortlist.append({"node":n,"progress":progress})
		shortlist.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:return a["progress"]>b["progress"])
		var top: Array=[]
		for i in mini(shortlist.size(),48):
			top.append(shortlist[i]["node"])
		for n: Vector3i in BotPreference.positions(s,f,top):
			var plan: Dictionary=plans[n]
			var damage:=aerial_damage(s,f,plan)
			if damage>=f.health or (damage>0 and (f.treasure_id>=0 or f.side<0)):
				continue
			var at:=layout.world(n)
			var progress:=initial-float(distance.call(at))
			var score:=progress*BotPreference.appeal(s,f,hash(n),"aerial")-float(damage)*(1.5+2.0*caution)-0.05*float(plan["cost"])
			if quarry!=null and Contact.touches_position(quarry,layout.point(n),layout.height(n),layout.surface_id(n)):
				score+=MoveRules.allowance(f)+2.0
			if score>best_score:
				best_score=score
				best=n
				mode=kind
				chosen_plan=plan
	if best==null:
		return false
	# Inside a recorded bot_resume the replay reruns this deterministic
	# shortlist. Its route was produced by the exact jump/drop planners;
	# only candidate enumeration was reduced. Do not enumerate all player
	# alternatives again merely to find a possibly different cheaper route.
	if c.recording_command and not c.ai_work.is_empty():
		var declaration_start:=c.ai_begin()
		var accepted:=BattleRecord.run(c,"movement",{"mode":mode,"node":best},func() -> bool:return LayeredMovement.declare_aerial(c,best,chosen_plan))
		c.ai_end("aerial_declaration",declaration_start)
		return accepted
	# Standalone destination-only commands still need the canonical route.
	# The full validator can find a cheaper route omitted by the shortlist.
	# Inspect that actual route before committing, particularly for carriers.
	var started:=c.ai_begin()
	var validated:=LayeredJump.plans(c,true,true,grid) if mode=="jump" else LayeredDrop.plans(c,true,grid,reach)
	c.ai_end("aerial_canonical",started)
	if not validated.has(best):
		return false
	var damage:=aerial_damage(s,f,validated[best])
	if damage>=f.health or (damage>0 and (f.treasure_id>=0 or f.side<0)):
		return false
	return BattleRecord.run(c,"movement",{"mode":mode,"node":best},func() -> bool:return LayeredMovement.declare_aerial(c,best,validated[best]))


static func aerial_damage(s: GameState,f: Figure,plan: Dictionary) -> int:
	var damage:=LayeredFall.damage(s,f,float(plan.get("fall",0.0)))
	if plan.has("next"):
		damage+=aerial_damage(s,f,plan["next"])
	return damage


## Bridge planning compares hypothetical floor graphs, but direct Teleport
## and Leap can be considered using a few actual legal destinations.
## Called on ordinary unlinked topology, after checking exact local loot.
static func needs_bridge_field(c: GameController,f: Figure) -> bool:
	if not LayeredBridge.eligible(c):
		return false
	for token in c.state.treasures:
		if token.on_ground() and not token.frozen and token.ring_side==f.ring_side and token.surface_id!=f.surface_id:
			return true
	return false


static func direct_shortcut(c: GameController,f: Figure,layout: FloorLayout,reach: LayeredReach,grid: LayeredGrid) -> bool:
	if f.treasure_id>=0 or not CasterLoadout.is_caster(f.def.role) or not c.can_act() or f.health<=3 or ScenarioNull.muted(f):
		return false
	if c._magic.available_spell(f,"teleport"):
		var candidates: Array[Dictionary]=[]
		for n in loot_nodes(c.state,layout,grid):
			if reach.can_reach(n):
				continue
			var gain:=BattleSpace.center(f).distance_to(layout.world(n))-MoveRules.allowance(f)
			if gain<3.0:
				continue
			candidates.append({"node":n,"score":gain*BotPreference.appeal(c.state,f,hash(n),"teleport_loot")})
		candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:return a["score"]>b["score"])
		for i in mini(6,candidates.size()):
			if not grid.spend_ai_work(30):
				break
			if BattleSpellAction.execute(c,"place",{"spell":"teleport","at":candidates[i]["node"]}):
				return resolve(c)
	if not c._magic.available_spell(f,"leap"):
		return false
	var targets: Array[Dictionary]=[]
	for ally in c.state.figures:
		if ally==f or not ally.in_play() or ally.side!=f.side or ally.ring_side!=f.ring_side or ally.activated or ally.magic_exhausted or ally.treasure_id>=0 or ally.def.traits.has("animal"):
			continue
		var origin:=BattleSpace.center(ally)
		var value:=0.0
		for token in c.state.treasures:
			if not token.on_ground() or token.frozen or token.ring_side!=ally.ring_side:
				continue
			var node:=layout.node(token.surface_id,token.pos)
			if node.z<0:
				continue
			var d:=origin.distance_to(layout.world(node))
			if d<=10.8 and d>MoveRules.allowance(ally)+1.0:
				value=maxf(value,10.8-d+2.0)
		if value>0:
			targets.append({"figure":ally,"score":value*BotPreference.appeal(c.state,f,ally.id,"leap_loot")})
	targets.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:return a["score"]>b["score"])
	for i in mini(3,targets.size()):
		var ally: Figure=targets[i]["figure"]
		if not grid.spend_ai_work(40):
			break
		if not LayeredLeap.eligible(c,ally):
			continue
		var ally_grid:=LayeredGrid.new(layout,ally,c.state.figures)
		var origin:=BattleSpace.center(ally)
		var candidates: Array[Dictionary]=[]
		for n in loot_nodes(c.state,layout,ally_grid):
			var distance:=origin.distance_to(layout.world(n))
			if distance>10.001 or distance<=MoveRules.allowance(ally)+1.0:
				continue
			candidates.append({"node":n,"score":distance*BotPreference.appeal(c.state,f,hash(n),"leap_loot_node")})
		candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:return a["score"]>b["score"])
		for j in mini(4,candidates.size()):
			if not grid.spend_ai_work(40):
				break
			if BattleSpellAction.execute(c,"move",{"spell":"leap","target":ally.id,"at":candidates[j]["node"]}):
				return resolve(c)
	return false
