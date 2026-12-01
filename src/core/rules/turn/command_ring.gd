class_name CommandRing
extends RefCounted
const ITEM:="gear_pd_command_ring"
const PHASE_KEY:="pd_command_phase"


static func active(f: Figure) -> bool:
	if f.battle_ref==null:
		return false
	var s:=f.battle_ref.get_ref() as GameState
	return s!=null and f.used_gear.get(PHASE_KEY,[])==[s.turn,s.phase]


static func candidates(c: GameController) -> Array[Figure]:
	var out: Array[Figure]=[]
	var s:=c.state
	if s.over or s.pending_initiative or s.active_id>=0 or c.awaiting_reaction() or s.group.in_progress() or s.phase not in [Phase.WIZARD,Phase.APPRENTICE]:
		return out
	var side:=s.current_side()
	if not s.early.leaders.has(side) or s.early.closed.get(side,false) or int(s.early.used.get(side,0))!=0:
		return out
	var leader:=s.figure(s.early.leaders[side])
	if leader==null or not leader.in_play() or leader.activated or not ActiveGear.ready(leader,ITEM):
		return out
	for f in s.side_figures(side):
		if Phase.of_figure(f)==Phase.SOLDIER and not f.activated and not s.is_fast(f) and f.ring_side==leader.ring_side and Shooting.distance(leader,f)<=12.0:
			out.append(f)
	return out


static func choices(c: GameController) -> Array[String]:
	var out: Array[String]=[]
	for f in candidates(c):
		out.append("pd_command_soldier_"+str(f.id))
	return out


static func command(c: GameController,key: String,_args: Dictionary) -> Variant:
	if not key.begins_with("pd_command_soldier_"):
		return null
	var s:=c.state
	var f:=s.figure(int(key.trim_prefix("pd_command_soldier_")))
	if not candidates(c).has(f):
		return false
	var side:=s.current_side()
	var leader:=s.figure(s.early.leaders[side])
	if not ActiveGear.spend(leader,ITEM):
		return false
	leader.used_gear[PHASE_KEY]=[s.turn,s.phase]
	# Replace, never extend, the normal phase-start eligible list.
	s.early.eligible[side]=[f.id]
	c.emit("gear_used",{"id":leader.id,"gear":ITEM,"target":f.id})
	return true
