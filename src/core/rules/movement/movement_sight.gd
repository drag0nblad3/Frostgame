class_name MovementSight
extends RefCounted
## Conservative physical visibility from a proposed standing location.
## Do not reveal presently undetectable figures or imply weapon/action legality.


static func visible_enemies(s: GameState,actor: Figure,at: Vector3) -> Array[Figure]:
	var out: Array[Figure]=[]
	if actor==null or not actor.in_play():
		return out
	for target in s.figures:
		if target.side==actor.side or not target.in_play() or not IllusionRules.visible_to(s.figures,actor,target):
			continue
		# Chameleon can cease to be detectable as the observer moves away.
		if target.spell_effects.has("potion_chameleon") and at.distance_to(BattleSpace.center(target))-2.0*Figure.BASE_RADIUS>12.0:
			continue
		if LineOfSight.check_from_world(s.board,actor,at,target).clear:
			out.append(target)
	return out
