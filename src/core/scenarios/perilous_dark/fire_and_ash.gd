class_name FireAndAsh
extends RefCounted
## Four fixed physical chambers, revealed in sequence with five unique
## room cards. Geometry and figures use the normal battle systems.
const ID:="pd_fire_and_ash"
const POINTS:=[1,1,1,1,2,2,2,2,3,3]
const HELLCROW:="pd_hellcrow"
const MAGMITE:="pd_magmite"
const STATUE:="pd_ash_statue"


static func active(s: GameState) -> bool:
	return PerilousDarkHooks.active(s) and s.scenario_special==ID


static func setup(s: GameState) -> void:
	if active(s):
		s.random_encounters=false
		s.scenario_data["pd_ash_rooms"]=[]
		s.scenario_data["pd_stair_points"]=0


static func center(index: int) -> Vector2:
	return [Vector2(7.5,7.5),Vector2(22.5,7.5),Vector2(22.5,22.5),Vector2(7.5,22.5)][index]


static func door(index: int) -> Vector2:
	return [Vector2(15,7.5),Vector2(22.5,15),Vector2(15,22.5)][index]


static func room_index(at: Vector2) -> int:
	if at.y<15.0:
		return 0 if at.x<15.0 else 1
	return 3 if at.x<15.0 else 2


static func rooms(s: GameState) -> Array:
	return s.scenario_data.get("pd_ash_rooms",[])


static func corners(index: int) -> Array[Vector2]:
	var at:=center(index)
	return [at+Vector2(-6,-6),at+Vector2(6,-6),at+Vector2(-6,6),at+Vector2(6,6)]


static func spawn(c: GameController,type: String,at: Vector2) -> void:
	ExpeditionSpawn.near(c,type,at,1.5)


static func reveal(c: GameController,index: int,penalty: bool) -> void:
	var s:=c.state
	var list:=rooms(s)
	if index!=list.size() or index>=4:
		return
	var card:=ExpeditionClues.draw(c,"pd_ash_cards",[1,1,1,1,1])+1
	var room: Dictionary={"card":card,"turn":s.turn,"penalty":penalty,"flames":[]}
	list.append(room)
	s.scenario_data["pd_ash_rooms"]=list
	var at:=center(index)
	var corners_at:=corners(index)
	var entry:=Vector2(0,7.5) if index==0 else door(index-1)
	corners_at.sort_custom(func(a: Vector2,b: Vector2)->bool:return a.distance_squared_to(entry)>b.distance_squared_to(entry))
	c.emit("expedition_room_revealed",{"room":index,"card":card,"penalty":penalty})
	if card==5:
		ExpeditionClues.create(c,at)
		spawn(c,"major_demon",at+Vector2(0,1.5))
		spawn(c,"minor_demon",at+Vector2(-1.5,0))
		spawn(c,"minor_demon",at+Vector2(1.5,0))
		room["statues"]=[]
		for point in corners_at:
			var statue:=ExpeditionSpawn.near(c,STATUE,point,1.5)
			room["statues"].append(statue.id if statue!=null else -1)
		return
	for i in 2:
		ExpeditionClues.create(c,corners_at[i])
	match card:
		1:
			for p in corners_at:
				spawn(c,"minor_demon",p)
			for i in 2:
				spawn(c,"imp",at+Vector2(i*1.5,0))
			if penalty:
				for i in 2:
					spawn(c,"minor_demon",at+Vector2(i*1.5,2))
		2:
			room["flames"]=[at+Vector2(-2,-2),at+Vector2(2,-2),at+Vector2(-2,2),at+Vector2(2,2)]
			if penalty:
				room["flames"].append(at.lerp(door(index) if index<3 else corners_at[0],0.75))
			for i in 8:
				spawn(c,"imp",corners_at[0].lerp(corners_at[1],float(i)/7.0))
		3:
			for p in corners_at:
				spawn(c,HELLCROW,p)
			spawn(c,HELLCROW,at)
			if penalty:
				spawn(c,HELLCROW,at+Vector2(-1.5,0))
				spawn(c,HELLCROW,at+Vector2(1.5,0))
		4:
			for i in 4:
				spawn(c,MAGMITE,at+Vector2.RIGHT.rotated(TAU*i/4.0)*3.5)


static func start_turn(c: GameController) -> void:
	if active(c.state) and rooms(c.state).is_empty():
		reveal(c,0,not c.state.scenario_data.get("pd_catacomb_map",false))


static func adjacent(f: Figure,at: Vector2) -> bool:
	return f.in_play() and f.pos.distance_to(at)<=1.5


static func choices(c: GameController) -> Array[String]:
	var out: Array[String]=[]
	var s:=c.state
	var f:=s.active()
	if not active(s) or f==null or f.side!=0 or Contact.in_combat(s.figures,f) or IllusionRules.phantom(f):
		return out
	var list:=rooms(s)
	if list.size()>0 and list.size()<4 and c.can_act() and adjacent(f,door(list.size()-1)):
		out.append("pd_open_room")
	if s.scenario_data.has("pd_stairway") and c.can_move() and adjacent(f,s.scenario_data["pd_stairway"]):
		out.append("pd_exit_stair")
	return out


static func command(c: GameController,key: String,_args: Dictionary) -> Variant:
	if key not in ["pd_open_room","pd_exit_stair"]:
		return null
	if not choices(c).has(key):
		return false
	var s:=c.state
	var f:=s.active()
	if key=="pd_exit_stair":
		c.spend_move(f)
		c._loot.complete_exit(f)
		return true
	var list:=rooms(s)
	var index:=list.size()-1
	var bonus:=0
	for ally in s.figures:
		if ally!=f and ally.side==f.side and adjacent(ally,door(index)) and not Contact.in_combat(s.figures,ally) and not IllusionRules.phantom(ally):
			bonus+=2
	var keys:=int(f.used_gear.get("pd_room_keys",0))
	var raw:=0 if keys>0 else c.dice.d20()
	var success:=keys>0 or StatRoll.succeeds(raw,f.effective_fight()+f.roll_penalty()+bonus,16)
	c._spend(f)
	c.emit("expedition_room_door",{"id":f.id,"room":index,"roll":raw,"success":success})
	if success:
		if keys>0:
			f.used_gear["pd_room_keys"]=keys-1
		var lines: Array[Dictionary]=[]
		for line in s.board.boundaries:
			if line.get("id","")!="pd_door_"+str(index):
				lines.append(line)
		s.board.set_boundaries(lines)
		c.emit("boundary_changed",{"room":index})
		reveal(c,index+1,s.turn>int(list[index]["turn"])+3)
	return true


static func investigate(c: GameController,f: Figure,t: TreasureToken) -> void:
	var s:=c.state
	var card:=ExpeditionClues.draw(c,"pd_ash_clues",[2,2,2,2,2,2,2,2,2,2])
	if card<0:
		return
	var result:="Treasure"
	if card in [3,4,5]:
		result="Healing potion"
		ExpeditionPotions.reveal(c,f,t,"healing",true)
	elif card in [6,7]:
		result="Door key"
		f.used_gear["pd_room_keys"]=int(f.used_gear.get("pd_room_keys",0))+1
	elif card==8:
		result="Minor demon ambush"
	elif card==9:
		result="Map of the rooms"
	if card not in [3,4,5]:
		ExpeditionClues.reveal(c,f,t,card<=2,result)
	if card==8:
		ExpeditionSpawn.near(c,"minor_demon",f.pos,Contact.CONTACT)
	s.scenario_data["pd_stair_points"]=int(s.scenario_data["pd_stair_points"])+POINTS[card]
	if int(s.scenario_data["pd_stair_points"])>=12 and not s.scenario_data.has("pd_stairway"):
		var at:=corners(3)
		s.scenario_data["pd_stairway"]=at[c.dice.pick(at.size())]
		c.emit("expedition_stairway",{"at":s.scenario_data["pd_stairway"]})


static func activation(c: GameController,f: Figure) -> void:
	if not active(c.state) or f.side<0 or not f.in_play():
		return
	var index:=room_index(f.pos)
	var list:=rooms(c.state)
	if index>=list.size():
		return
	var room: Dictionary=list[index]
	if int(room["card"])==1 and not f.is_undead() and not f.def.traits.has("construct") and not StatRoll.succeeds(StatRoll.will_raw(c,f,12,f.effective_will()+f.roll_penalty()),f.effective_will()+f.roll_penalty(),12):
		f.actions_left=mini(1,f.actions_left)
	if int(room["card"])==4:
		if room["penalty"] and not StatRoll.succeeds(StatRoll.will_raw(c,f,12,f.effective_will()+f.roll_penalty()),f.effective_will()+f.roll_penalty(),12):
			c._hurt(f,1,f,false)
		if f.pos.distance_to(center(index))<=3.0:
			ExpeditionHazards.attack(c,f,10,"lava")


static func end_turn(c: GameController) -> void:
	var s:=c.state
	if not active(s) or s.over:
		return
	var list:=rooms(s)
	for i in list.size():
		var room: Dictionary=list[i]
		var members: Array[Figure]=[]
		for f in s.side_figures(0):
			if room_index(f.pos)==i:
				members.append(f)
		if int(room["card"])==2:
			for j in room["flames"].size():
				var a: Vector2=room["flames"][j]
				var offset:=Vector2.RIGHT.rotated(float(c.dice.pick(8))*TAU/8.0)*4.0
				var b: Vector2=(a+offset).clamp(center(i)-Vector2.ONE*6.5,center(i)+Vector2.ONE*6.5)
				room["flames"][j]=b
				for f in members:
					if not f.is_demon() and Geometry2D.get_closest_point_to_segment(f.pos,a,b).distance_to(f.pos)<=1.0+Figure.BASE_RADIUS:
						c._hurt(f,2,f,false)
				c.emit("expedition_flame_move",{"from":a,"at":b})
		elif int(room["card"])==3 and not members.is_empty():
			ExpeditionHazards.attack(c,members[c.dice.pick(members.size())],2,"ash_wind")
		elif int(room["card"])==4 and not members.is_empty() and c.dice.d20()>=11:
			spawn(c,MAGMITE,center(i)+(members[0].pos-center(i)).normalized()*3.5)
		elif int(room["card"])==5 and not members.is_empty() and not room.get("statues",[]).is_empty():
			var statue:=s.figure(int(room["statues"][c.dice.pick(room["statues"].size())]))
			if statue==null or not statue.in_play():
				continue
			var target: Figure=null
			for f in members:
				if f.in_play() and Shooting.distance(statue,f)<=10.0 and LineOfSight.check_figures(s.board,statue,f).clear and (target==null or Shooting.distance(statue,f)<Shooting.distance(statue,target)):
					target=f
			if target!=null:
				ExpeditionHazards.attack(c,target,4 if room["penalty"] else 3,"flame_statue")


static func no_slowdown(f: Figure) -> bool:
	return f.battle_ref!=null and active(f.battle_ref.get_ref() as GameState)


static func xp(c: GameController,side: int) -> int:
	var s:=c.state
	var result:=5*int(s.scenario_data.get("pd_stair_points",0))+(25 if s.scenario_data.has("pd_stairway") else 0)
	for f in s.figures:
		if f.original_side==side and f.campaign_id>=0 and f.exited:
			result+=20
	return mini(300,result+PerilousDarkHooks.casting_xp(c,side))


static func smoke_blocks(f: Figure,a: Vector3,b: Vector3) -> bool:
	if f.battle_ref==null:
		return false
	var s:=f.battle_ref.get_ref() as GameState
	if not active(s):
		return false
	var index:=room_index(Vector2(a.x,a.z))
	var list:=rooms(s)
	return index<list.size() and int(list[index]["card"])==5 and a.distance_to(b)>10.0


## Check each hazard only on entry, not on every quarter-inch path step.
static func travel_contact(c: GameController,f: Figure,a: Vector2,b: Vector2) -> void:
	if not active(c.state) or f.side<0 or not f.in_play() or f.is_demon():
		return
	var list:=rooms(c.state)
	for i in list.size():
		var room: Dictionary=list[i]
		if int(room["card"])==2:
			for flame: Vector2 in room["flames"]:
				var radius:=1.0+Figure.BASE_RADIUS
				if a.distance_to(flame)>radius and Geometry2D.get_closest_point_to_segment(flame,a,b).distance_to(flame)<=radius:
					c._hurt(f,2,f,false)
		elif int(room["card"])==4 and a.distance_to(center(i))>3.0 and Geometry2D.get_closest_point_to_segment(center(i),a,b).distance_to(center(i))<=3.0:
			ExpeditionHazards.attack(c,f,10,"lava")
