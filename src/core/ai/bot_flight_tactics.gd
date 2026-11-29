class_name BotFlightTactics
extends RefCounted
## AI-only flight shortlist for fallback movement. Exact flight permission
## remains the ordinary LayeredFlight trajectory/landing checks.
const LIMIT:=24


static func rank(c: GameController,f: Figure,l: FloorLayout,start: Vector3i) -> Callable:
	var s:=c.state
	var origin:=l.world(start)
	var targets:=PackedVector3Array()
	var exits: Array[PackedVector3Array]=[]
	# Ringworld escape has a different goal from a normal table exit.
	if RedKingRingworld.active(s):
		for other in s.figures:
			if other.in_play() and other.ring_side==f.ring_side and RedKingRingworld.key_master(other) and other!=f:
				targets.append(BattleSpace.center(other))
	if targets.is_empty():
		for goal: Dictionary in BotTacticalRoute.strategic_goals(c,f,l,start):
			if goal["kind"]=="exit":
				exits.assign(goal["segments"])
			else:
				var n: Vector3i=goal["node"]
				targets.append(l.world(n))
	var board:=s.board
	return func(at: Vector3) -> float:
		var best:=MagicBot._leap_exit_distance(exits,at)
		for target in targets:
			var d:=at.distance_to(target)
			if BoardTopology.linked(board) and board.edge_links.is_empty():
				var horizontal:=LayeredPlanningEdges.distance(board,Vector2(at.x,at.z),Vector2(target.x,target.z))
				d=Vector2(horizontal,at.y-target.y).length()
			best=minf(best,d)
		# No known goal: diversify long legal moves rather than staying put.
		return best if is_finite(best) else -origin.distance_to(at)
