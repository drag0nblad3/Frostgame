class_name CreatureBot
extends RefCounted
## Uncontrolled creatures prioritize combat, the closest visible warband
## member and finally random movement. A pack uses its leader's pursuit.

static func weakest(s: GameState, f: Figure,avoid_mask: bool=true) -> Figure:
	if f.def.id==ReaversCrypt.WIGHT:
		var caster: Figure=null
		for enemy in Contact.enemies_of(s.figures,f):
			if enemy.def.role in ["wizard","apprentice"] and (caster==null or enemy.health<caster.health or (enemy.health==caster.health and enemy.id<caster.id)):
				caster=enemy
		if caster!=null:
			return caster
	var target: Figure = null
	var alternative: Figure=null
	for enemy in Contact.enemies_of(s.figures, f):
		if WormRider.ignored(f,enemy):
			continue
		if target == null or enemy.health < target.health or (enemy.health == target.health and enemy.id < target.id):
			target = enemy
		if not masked(enemy) and (alternative==null or enemy.health<alternative.health or (enemy.health==alternative.health and enemy.id<alternative.id)):
			alternative=enemy
	return alternative if avoid_mask and f.side<0 and alternative!=null else target


static func masked(f: Figure) -> bool:
	return ActiveGear.has(f,"gear_rk_creature_mask") and not MagicEquipment.suppressed(f)


static func apply_mask_cost(s: GameState,f: Figure,target: Figure) -> void:
	if f.side>=0:
		return
	var original := weakest(s,f,false)
	if original!=null and original!=target and masked(original) and not masked(target):
		original.used_gear["rk_mask_will"]=int(original.used_gear.get("rk_mask_will",0))+1


static func closest(c: GameController, f: Figure, shot: bool = false) -> Figure:
	var target: Figure = null
	for t in c.state.figures:
		if t.ring_side!=f.ring_side or t.side<0 or not t.in_play() or WormRider.ignored(f,t):
			continue
		if not shot and not Swimming.immune(f) and Swimming.figure_depth(t)==2:
			continue
		var normal := IllusionRules.visible_to(c.state.figures,f,t) and LineOfSight.check_figures(c.state.board,f,t).clear
		if not normal and (shot or (not CreatureSenses.detects(f,t) and not RedKingSquatter.scent(c.state,f,t))):
			continue
		if shot and not c.can_shoot(t.id):
			continue
		if f.def.id==PlanarLurker.ID and not shot and target!=null:
			var caster:=normal and t.def.role in ["wizard","apprentice"]
			var prior:=target.def.role in ["wizard","apprentice"] and LineOfSight.check_figures(c.state.board,f,target).clear
			if caster!=prior:
				if caster:
					target=t
				continue
		if target == null or Shooting.distance(f, t) < Shooting.distance(f, target):
			target = t
	return target


static func play(c: GameController, f: Figure) -> void:
	if RedKingRingworld.creature_turn(c,f):
		return
	if RedKingHill.is_herald(c.state,f):
		RedKingHill.play_herald(c,f)
		return
	if RedKingInvestigations.dormant(c.state,f):
		return
	if RedKingSquatter.dormant(c,f):
		return
	if ScenarioGenie.flee(c, f):
		return
	for i in 2:
		if not f.in_play() or f.actions_left <= 0 or c.awaiting_reaction():
			return
		var enemy := weakest(c.state, f)
		if enemy != null:
			if c.can_fight(enemy.id):
				PackRules.remember(c.state, f, enemy)
				c.fight(enemy.id)
			return
		if ReaversCrypt.active(c.state) and f.def.id==ReaversCrypt.RAT:
			return
		var target := PackRules.pursuit(c.state, f)
		if target == null:
			target = closest(c, f)
		if target==null:
			target=DungeonExpedition.pursuit(c.state,f)
		PackRules.remember(c.state, f, target)
		if f.def.traits.has("elemental_blast") and c.can_act() and not f.spell_effects.has("blinding_light"):
			var shot := _blast_target(c,f)
			if shot!=null:
				c._spend(f)
				c._magic._shot(f,shot,3,f.pos,true,true,"elemental_blast")
				continue
		if f.ranged != null:
			var shot := closest(c, f, true)
			if shot != null:
				c.shoot(shot.id)
				return
			if c.can_reload():
				c.reload()
				return
		if not c.can_move():
			return
		var r := c.reach()
		var node: Variant = PerilousTactics.flat_contact(c.state,f,r) if PerilousTactics.active(f) else null
		if node!=null:
			c.move_from_fresh_flat_reach(node,r)
			continue
		if target != null:
			node = BotTargets.advance_node(c.state, f, r, target)
		elif RedKingSquatter.active(c.state) and f.def.id=="blood_marked_berserker":
			var treasure: Variant=RedKingSquatter.treasure_target(c.state,f)
			if treasure!=null:
				node=RedKingSquatter.approach_treasure(c.state,f,r,treasure)
		elif i == 0 and f.moves_taken == 0:
			var heading: Variant=PerilousDarkHooks.idle_heading(c.state,f)
			node=wander_destination(c,f,r,PackRules.heading(c,f) if heading==null else heading)
		if node == null or MoveGrid.to_pos(node).distance_to(f.pos) < 0.01:
			return
		c.move_from_fresh_flat_reach(node,r)
		# A deliberate pursuit is one move; a second action is a fight only.
		# A blind wander may instead discover a target and proceed to step 2.
		if target!=null and weakest(c.state,f)==null:
			return


## Match the layered board's straight-heading restriction on legacy flat
## boards. Reachability alone does not prove the straight route is clear.
static func wander_destination(c: GameController,f: Figure,r: MoveReach,heading: Vector2) -> Variant:
	if heading.is_zero_approx():
		return null
	var grid:=MoveGrid.new(c.state.board,f,c.state.figures)
	var previous:=MovePlanner.node_at(f.pos)
	var direction:=heading.normalized()
	var allowance:=MoveRules.allowance(f)
	var best: Variant=null
	var spent:=0.0
	for i in range(1,ceili(allowance/0.25)+1):
		var n:=MovePlanner.node_at(f.pos+direction*minf(allowance,i*0.25))
		if n==previous:
			continue
		if not r.can_reach(n) or not grid.open(n) or MoveGrid.to_pos(n).distance_to(f.pos)>allowance+0.001:
			break
		var cost:=grid.step_cost(previous,n)
		if spent+cost>allowance+0.001:
			break
		var progress:=0.0
		var straight:=true
		for at in r.path_to(n):
			var offset:=at-f.pos
			var next:=offset.dot(direction)
			if next<progress-0.001 or absf(offset.cross(direction))>MoveGrid.STEP*0.708+0.001:
				straight=false
				break
			progress=next
		if not straight:
			break
		spent+=cost
		best=n
		previous=n
		if grid.stops(n):
			break
	return best


static func _blast_target(c: GameController,f: Figure) -> Figure:
	var best: Figure=null
	for t in c.state.figures:
		if t.side<0 or not t.in_play() or not IllusionRules.visible_to(c.state.figures,f,t) or Shooting.distance(f,t)>24.0 or not LineOfSight.check_figures(c.state.board,f,t).clear:
			continue
		if best==null or Shooting.distance(f,t)<Shooting.distance(f,best):
			best=t
	return best
