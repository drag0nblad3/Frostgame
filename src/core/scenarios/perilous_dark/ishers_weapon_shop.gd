class_name IshersWeaponShop
extends RefCounted
## Perilous Dark, printed pp. 24–27. Authored 30-inch shop.
const ID:="pd_ishers_weapon_shop"
const THUG:="pd_gnoll_thug"
const ARCHER:="pd_gnoll_archer"
const KNIGHT:="pd_gnoll_knight"
const BOROCK:="pd_borock"


static func active(s: GameState) -> bool:
	return PerilousDarkHooks.active(s) and s.scenario_special==ID


static func setup(s: GameState) -> void:
	if not active(s):
		return
	s.random_encounters=false
	s.scenario_data["expedition_gate"]={"at":[15.0,1.0],"opened":true,"exit_radius":2.5}
	s.scenario_data["pd_cabinet_open"]=false
	s.scenario_data["pd_borock_arrived"]=false
	# Reserve stable token IDs and positions before building view/checkpoint maps.
	for token in s.treasures:
		token.lost=true


static func locks(s: GameState) -> Array[Vector2]:
	return [Vector2(s.board.size.x*0.5-8.0,s.board.size.y-1.0),Vector2(s.board.size.x*0.5+8.0,s.board.size.y-1.0)]


static func operator_at(s: GameState,at: Vector2) -> Figure:
	for f in s.figures:
		if f.side==0 and f.in_play() and not IllusionRules.phantom(f) and not f.spell_effects.has("plane_walk") and not Contact.in_combat(s.figures,f) and absf(f.elevation-s.board.height_at(at))<0.5 and f.pos.distance_to(at)<=1.0:
			return f
	return null


static func start_turn(c: GameController) -> void:
	var s:=c.state
	if not active(s) or s.scenario_data.get("pd_cabinet_open",false):
		return
	var markers:=locks(s)
	var left:=operator_at(s,markers[0])
	var right:=operator_at(s,markers[1])
	if left==null or right==null or left==right:
		return
	s.scenario_data["pd_cabinet_open"]=true
	for token in s.treasures:
		token.lost=false
		c.emit("expedition_treasure_reveal",{"treasure":token.id})
	c.emit("expedition_cabinet_open",{"side":0,"left":left.id,"right":right.id})


static func encounter(roll: int,arrived: bool) -> Dictionary:
	var r:=clampi(roll,1,20)-1
	var types: Array[String]=[]
	match floori(float(r)/4.0):
		0: types.assign([THUG,THUG])
		1: types.assign([ARCHER])
		2: types.assign([KNIGHT])
		3: types.assign([THUG,ARCHER])
		4: types.assign([KNIGHT,ARCHER] if arrived else [BOROCK])
	return {"point":r%4,"types":types}


static func spawn_points(s: GameState) -> Array[Vector2]:
	var m:=1.0
	return [Vector2(m,m),Vector2(s.board.size.x-m,m),Vector2(m,s.board.size.y-m),s.board.size-Vector2.ONE*m]


static func end_turn(c: GameController) -> void:
	var s:=c.state
	if not active(s) or s.over or s.side_figures(0).is_empty():
		return
	var arrived:=bool(s.scenario_data.get("pd_borock_arrived",false))
	var entry: Dictionary
	if s.turn>=5 and not arrived:
		entry={"point":c.dice.pick(4),"types":[BOROCK]}
	else:
		entry=encounter(c.dice.d20(),arrived)
	var at:=spawn_points(s)[int(entry["point"])]
	for type: String in entry["types"]:
		var spawned:=ExpeditionSpawn.near(c,type,at)
		if spawned!=null and type==BOROCK:
			s.scenario_data["pd_borock_arrived"]=true
		c.emit("expedition_spawn",{"type":type,"at":at,"success":spawned!=null})


static func idle_heading(s: GameState,f: Figure) -> Variant:
	if not active(s) or not f.def.traits.has("pd_gnoll"):
		return null
	var offset:=s.board.size*0.5-f.pos
	return Vector2.ZERO if offset.length()<0.25 else offset.normalized()


static func no_slowdown(f: Figure) -> bool:
	if f.battle_ref==null or f.side<0:
		return false
	var s:=f.battle_ref.get_ref() as GameState
	return s!=null and active(s)


## Borock's aura applies to other gnolls within 12 inches.
static func savagery(f: Figure,_enemy: Figure) -> int:
	if f.def.id==BOROCK or not f.def.traits.has("pd_gnoll") or f.battle_ref==null:
		return 0
	var s:=f.battle_ref.get_ref() as GameState
	if s==null:
		return 0
	for other in s.figures:
		if other.def.id==BOROCK and other.in_play() and Shooting.distance(f,other)<=12.0:
			return 1
	return 0


static func xp(c: GameController,side: int) -> int:
	var s:=c.state
	var secured:=s.secured_count(side)
	var result:=20*secured
	if s.scenario_data.get("pd_cabinet_open",false):
		result+=40
	for f in s.figures:
		if secured>0 and f.original_side==side and f.campaign_id>=0 and f.exited:
			result+=20
		if f.def.id==BOROCK and f.out_of_action:
			result+=40
	return mini(300,result+PerilousDarkHooks.casting_xp(c,side))
