class_name HuntingGround
extends RefCounted
const ID:="pd_hunting_ground"
const MATRIARCH:="pd_matriarch"


static func active(s: GameState) -> bool:
	return PerilousDarkHooks.active(s) and s.scenario_special==ID


static func setup(s: GameState) -> void:
	if active(s):
		s.random_encounters=false
		s.scenario_data["pd_rooms"]=[]
		s.scenario_data["pd_snow"]=true


static func no_slowdown(f: Figure) -> bool:
	if f.battle_ref==null or f.side<0:
		return false
	return active(f.battle_ref.get_ref() as GameState)


static func shoot_modifier(f: Figure) -> int:
	if f.battle_ref==null or ExpeditionRooms.in_room(f):
		return 0
	return -2 if active(f.battle_ref.get_ref() as GameState) else 0


static func sight_limited(f: Figure,at: Vector3,to: Figure) -> bool:
	if f.battle_ref==null or ExpeditionRooms.in_room(f):
		return false
	return active(f.battle_ref.get_ref() as GameState) and at.distance_to(Vector3(to.pos.x,to.elevation,to.pos.y))>14.0


static func sheltered(s: GameState,f: Figure) -> bool:
	for p in s.board.pieces:
		if p.kind.id.begins_with("ruin") and Geom.point_rect_distance(f.pos,p.rect)<=Figure.BASE_RADIUS:
			return true
	return false


static func collapse(c: GameController,f: Figure,roll: int) -> void:
	if roll<=6:
		ExpeditionHazards.attack(c,f,0,"ground_collapse")
	elif roll<=11:
		var raw:=c.dice.d20()
		var success:=StatRoll.succeeds(raw,f.effective_move()+f.roll_penalty()+PerilousGear.move_test_bonus(f),18)
		c.emit("expedition_sinkhole_test",{"id":f.id,"roll":raw,"success":success})
		if not success:
			f.petrified_skip=true
	else:
		ExpeditionRooms.create(c,f)


static func end_turn(c: GameController) -> void:
	var s:=c.state
	if not active(s) or s.over or s.side_figures(0).is_empty():
		return
	var members:=s.side_figures(0)
	for f in members:
		if f.in_play() and not ExpeditionRooms.in_room(f) and c.dice.d20()<=(1 if sheltered(s,f) else 2):
			collapse(c,f,c.dice.d20())
	var roll:=c.dice.d20()
	# The printed encounter ranges overlap at 5. Use 1–5 as no encounter.
	if roll<=5:
		return
	if roll<=10:
		ExpeditionHazards.spawn_corner(c,"ice_spider")
	elif roll<=15:
		var surface_members: Array[Figure]=[]
		for f in s.side_figures(0):
			if not ExpeditionRooms.in_room(f):
				surface_members.append(f)
		if not surface_members.is_empty():
			var target:=surface_members[c.dice.pick(surface_members.size())]
			var angle:=float(c.dice.pick(8))*TAU/8.0
			ExpeditionSpawn.near(c,"ice_spider",target.pos+Vector2.RIGHT.rotated(angle)*3.0)
	else:
		ExpeditionHazards.spawn_corner(c,MATRIARCH)


static func xp(c: GameController,side: int) -> int:
	var s:=c.state
	var result:=mini(40,5*ExpeditionHazards.count(s,"ice_spider",false))+mini(40,10*ExpeditionHazards.count(s,MATRIARCH,false))+40*s.secured_count(side)
	for f in s.figures:
		if f.original_side==side and f.campaign_id>=0 and f.exited and f.pos.y>=s.board.size.y-Figure.BASE_RADIUS-0.01:
			result+=15
	return mini(300,result+PerilousDarkHooks.casting_xp(c,side))
