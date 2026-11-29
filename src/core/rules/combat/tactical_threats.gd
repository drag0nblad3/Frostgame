class_name TacticalThreats
extends RefCounted
## Advisory snapshot of known enemies. No route searches, spell forecasts,
## activation prediction, random rolls or hypothetical figure mutations.


static func inspect(s: GameState,actor: Figure,at: Vector3,surface: String="") -> Array[Dictionary]:
	var out: Array[Dictionary]=[]
	if actor==null or not actor.in_play():
		return out
	var point:=Vector2(at.x,at.z)
	for enemy in s.figures:
		if enemy.side==actor.side or enemy.ring_side!=actor.ring_side or not enemy.in_play() or RuleHooks.any("objective_figure",[enemy]) or not IllusionRules.visible_to(s.figures,actor,enemy):
			continue
		var center:=BattleSpace.center(enemy)
		var distance:=RealityCrackGeometry.world_distance(s.board,at,center)
		var relation:=RealityCrackGeometry.cross_relation(s.board,point,enemy.pos)
		var edge:=distance if relation!=0 else maxf(0.0,distance-2.0*Figure.BASE_RADIUS)
		var contact:=Contact.touches_position(enemy,point,at.y,surface)
		var move_range:=float(enemy.effective_move())
		if enemy.carries_normal_treasure() and not RuleHooks.any("treasure_no_slowdown",[enemy]):
			move_range=maxf(1.0,move_range-1.0) if RuleHooks.any("treasure_light_slowdown",[enemy]) else move_range*0.5
		var melee:=contact or (edge<=move_range and MoveRules.can_move(enemy,s.figures) and not enemy.activated and enemy.action_limit()>=2)
		var sight:=false
		var ranged:=false
		if enemy.ranged!=null and edge<=enemy.ranged.range_in and not enemy.spell_effects.has("blinding_light") and not Swimming.prevents_bow(enemy) and (not enemy.ranged.needs_reload or enemy.loaded) and not Contact.in_combat(s.figures,enemy):
			# Outgoing physical sight from the proposed spot is an advisory
			# reverse-ray proxy, not an authorization of the enemy's shot.
			sight=LineOfSight.check_from_world(s.board,actor,at,enemy).clear
			ranged=sight and IllusionRules.visible_to(s.figures,enemy,actor)
		if melee or ranged:
			out.append({"id":enemy.id,"name":enemy.label(),"world":center,"surface":enemy.surface_id,"distance":edge,"contact":contact,"melee":melee,"ranged":ranged,"spent":enemy.activated})
	return out
