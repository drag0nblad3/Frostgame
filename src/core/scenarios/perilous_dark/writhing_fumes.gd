class_name WrithingFumes
extends RefCounted
const ID:="pd_writhing_fumes"
const SMALL:="pd_small_vapour_snake"
const LARGE:="pd_large_vapour_snake"
const BALLISTA:="pd_ballista_ii"


static func active(s: GameState) -> bool:
	return PerilousDarkHooks.active(s) and s.scenario_special==ID


static func spawn_points(s: GameState) -> Array[Vector2]:
	var center:=s.board.size*0.5
	var d:=10.0/sqrt(2.0)
	return [center,center+Vector2(-d,-d),center+Vector2(d,-d),center+Vector2(-d,d),center+Vector2(d,d)]


static func setup(s: GameState) -> void:
	if not active(s):
		return
	s.scenario_data["expedition_gate"]={"at":[s.board.size.x-1.0,s.board.size.y-1.0],"contact":1.5,"exit_radius":2.5,"tn":14,"opened":false}
	s.random_encounters=false


static func encounter(roll: int) -> Dictionary:
	var r:=clampi(roll,1,25)-1
	var types: Array[String]=[]
	match floori(float(r)/5.0):
		0: types.assign([SMALL])
		1: types.assign([SMALL,SMALL])
		2: types.assign([LARGE])
		3: types.assign([LARGE,SMALL])
		4: types.assign([LARGE,LARGE])
	return {"point":r%5,"types":types}


static func end_turn(c: GameController) -> void:
	var s:=c.state
	if not active(s) or s.over or s.side_figures(0).is_empty():
		return
	var entry:=encounter(c.dice.d20())
	var at:=spawn_points(s)[int(entry["point"])]
	for type: String in entry["types"]:
		var spawned:=ExpeditionSpawn.near(c,type,at)
		c.emit("expedition_spawn",{"type":type,"at":at,"success":spawned!=null})


static func no_slowdown(f: Figure) -> bool:
	if f.battle_ref==null or f.side<0:
		return false
	var s:=f.battle_ref.get_ref() as GameState
	return s!=null and active(s)


## null: ordinary wandering; Vector2.ZERO: stand; otherwise head toward gate.
static func idle_heading(s: GameState,f: Figure) -> Variant:
	if not active(s):
		return null
	var offset:=ExpeditionGate.anchor(s)-f.pos
	if f.def.id==BALLISTA:
		return Vector2.ZERO if offset.length()<=6.0+Figure.BASE_RADIUS else offset.normalized()
	if f.def.id in [SMALL,LARGE] and s.turn>=3:
		return offset.normalized()
	return null
