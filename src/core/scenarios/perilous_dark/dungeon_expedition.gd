class_name DungeonExpedition
extends RefCounted
const VAULTS:="pd_vaults"
const DEEP:="pd_dungeons_deep"


static func active(s: GameState) -> bool:
	return PerilousDarkHooks.active(s) and s.scenario_special in [VAULTS,DEEP]


static func vaults(s: GameState) -> bool:
	return s.scenario_special==VAULTS


static func setup(s: GameState) -> void:
	if not active(s):
		return
	s.random_encounters=false
	s.scenario_data["pd_dungeon_rooms"]=[DungeonGeometry.initial()]
	s.scenario_data["pd_dungeon_doors"]=[{"at":DungeonGeometry.START,"dir":Vector2i(0,1),"room":0,"state":"locked"}]
	DungeonGeometry.synchronize(s)


static func count(s: GameState) -> int:
	return maxi(0,DungeonGeometry.rooms(s).size()-1)


static func next_card(c: GameController) -> int:
	var s:=c.state
	if vaults(s):
		var deck: Array=s.scenario_data.get("pd_vault_deck",[])
		return int(deck[0]) if not deck.is_empty() else -1
	# Conditional roll excludes Gateway until six rooms have been discovered.
	return c.dice.pick(19)+1 if count(s)<6 else c.dice.d20()


static func open_door(c: GameController,id: int) -> bool:
	var s:=c.state
	var doors:=DungeonGeometry.doors(s)
	if id<0 or id>=doors.size() or doors[id]["state"]!="locked":
		return false
	var door: Dictionary=doors[id]
	var card:=next_card(c)
	if card<0:
		door["state"]="dead_end"
		return false
	var spec:=DungeonTables.vault(card) if vaults(s) else DungeonTables.deep(card,c.dice.pick(3) if card==18 else 0)
	var room:=DungeonGeometry.shape(door["at"],door["dir"],spec)
	if not DungeonGeometry.fits(s,room):
		door["state"]="dead_end"
		c.emit("expedition_dungeon_blocked",{"door":id})
		return true
	if vaults(s):
		s.scenario_data["pd_vault_deck"].pop_front()
	door["state"]="open"
	room["card"]=card
	var list:=DungeonGeometry.rooms(s)
	var index:=list.size()
	list.append(room)
	for exit: Dictionary in room["exits"]:
		exit["room"]=index
		doors.append(exit)
	DungeonGeometry.synchronize(s)
	c.emit("boundary_changed",{"room":index})
	c.emit("expedition_room_revealed",{"room":index,"card":card,"penalty":false})
	populate(c,room,index)
	return true


static func start_turn(c: GameController) -> void:
	var s:=c.state
	if not active(s) or s.scenario_data.get("pd_dungeon_started",false):
		return
	s.scenario_data["pd_dungeon_started"]=true
	if vaults(s):
		s.scenario_data["pd_vault_deck"]=DungeonTables.vault_deck(c.dice)
	open_door(c,0)


static func spawn_group(c: GameController,room: Dictionary,entries: Array,far: bool=false) -> void:
	var at: Vector2=Vector2(room["entry"]) if far else room["center"]
	for pair: Array in entries:
		for i in int(pair[1]):
			if str(pair[0])=="pd_planar_lurker":
				c.state.scenario_data["pd_pending_lurkers"]=int(c.state.scenario_data.get("pd_pending_lurkers",0))+1
				c.emit("expedition_lurker_waiting",{})
				continue
			var f:=DungeonGeometry.spawn(c,str(pair[0]),room,at,far)
			c.emit("expedition_spawn",{"type":pair[0],"at":at,"success":f!=null})


static func corner_points(room: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2]=[]
	var center: Vector2=room["center"]
	for offset: Vector2 in [Vector2(-100,-100),Vector2(100,-100),Vector2(-100,100),Vector2(100,100)]:
		var p:=DungeonGeometry.points(room,center+offset)[0]
		if not out.has(p):
			out.append(p)
	return out


static func loot(c: GameController,at: Vector2,clue: bool=false) -> void:
	if clue:
		ExpeditionClues.create(c,at)
		return
	var t:=TreasureToken.new(c.state.treasures.size(),at)
	t.central=false
	c.state.treasures.append(t)
	c.emit("expedition_new_treasure",{"treasure":t.id})


static func populate(c: GameController,room: Dictionary,index: int) -> void:
	var s:=c.state
	var card:=int(room["card"])
	var corners:=corner_points(room)
	if vaults(s):
		spawn_group(c,room,DungeonTables.vault_contents(card),true)
		if card in [4,5,8]:
			loot(c,corners[c.dice.pick(corners.size())],true)
		elif card==9:
			s.scenario_data["pd_hoard_found"]=true
			for p in corners:
				loot(c,p)
		elif card==10:
			set_exit(c,corners[c.dice.pick(corners.size())])
		return
	spawn_group(c,room,DungeonTables.deep_encounter(c.dice.d20()),index>1 and card!=20)
	if card==20:
		spawn_group(c,room,DungeonTables.deep_encounter(c.dice.d20()))
		set_exit(c,DungeonGeometry.points(room,Vector2(room["entry"]),true)[0])
	elif index>1:
		var roll:=c.dice.d20()
		if roll>=15:
			loot(c,corners[c.dice.pick(corners.size())],roll<=16)


static func set_exit(c: GameController,at: Vector2) -> void:
	c.state.scenario_data["pd_dungeon_exit"]=at
	c.emit("expedition_stairway",{"at":at})


static func frontier(s: GameState) -> bool:
	for door: Dictionary in DungeonGeometry.doors(s):
		if door["state"]=="locked":
			return true
	return false


static func choices(c: GameController) -> Array[String]:
	var out: Array[String]=[]
	var s:=c.state
	var f:=s.active()
	if not active(s) or f==null or f.side!=0 or IllusionRules.phantom(f) or f.spell_effects.has("plane_walk"):
		return out
	if c.can_move():
		if s.scenario_data.has("pd_dungeon_exit") and f.pos.distance_to(s.scenario_data["pd_dungeon_exit"])<=1.0:
			out.append("pd_dungeon_escape")
		if MoveRules.allowance(f)>=3.0:
			var doors:=DungeonGeometry.doors(s)
			for i in doors.size():
				if doors[i]["state"]=="locked" and DungeonGeometry.adjacent(s,f,doors[i]):
					out.append("pd_dungeon_door_"+str(i))
	if c.can_act() and not Contact.in_combat(s.figures,f) and not frontier(s) and (not s.scenario_data.has("pd_dungeon_exit") or (vaults(s) and not s.scenario_data.get("pd_hoard_found",false))) and not DungeonGeometry.secret_candidates(s,f).is_empty():
		out.append("pd_dungeon_secret")
	return out


static func command(c: GameController,key: String,_args: Dictionary) -> Variant:
	if not key.begins_with("pd_dungeon_"):
		return null
	if not choices(c).has(key):
		return false
	var f:=c.state.active()
	var s:=c.state
	if key=="pd_dungeon_escape":
		c.spend_move(f)
		c._loot.complete_exit(f)
		return true
	if key=="pd_dungeon_secret":
		var candidates:=DungeonGeometry.secret_candidates(s,f)
		var raw:=StatRoll.will_raw(c,f,20,f.effective_will()+f.roll_penalty())
		c._spend(f)
		var success:=StatRoll.succeeds(raw,f.effective_will()+f.roll_penalty(),20)
		if success:
			DungeonGeometry.doors(s).append(candidates[0])
		c.emit("expedition_secret_door",{"id":f.id,"roll":raw,"success":success})
		return true
	# Opening uses the normal movement action. At present unused movement
	# after the three-inch cost is forfeited; split-move UI is future work.
	c.spend_move(f)
	return open_door(c,int(key.trim_prefix("pd_dungeon_door_")))


static func end_turn(c: GameController) -> void:
	var s:=c.state
	if not active(s) or s.over or count(s)==0 or s.side_figures(0).is_empty():
		return
	var first: Dictionary=DungeonGeometry.rooms(s)[1]
	if vaults(s) and s.turn%2==0:
		spawn_group(c,first,DungeonTables.vault_encounter(c.dice.d20()))
	elif not vaults(s) and s.turn%3==0:
		var tiers: Array=JsonFile.read("res://data/encounters.json").get("tiers",[])
		if not tiers.is_empty():
			var roll:=c.dice.d20()
			var tier:=0 if roll<=12 else (1 if roll<=18 else 2)
			var entry: Dictionary=tiers[tier][c.dice.d20()-1]
			spawn_group(c,first,[[entry.get("type",""),entry.get("count",1)]])


static func pursuit(s: GameState,f: Figure) -> Figure:
	var best: Figure=null
	if not active(s) or f.side>=0:
		return best
	for other in s.side_figures(0):
		if other.ring_side!=f.ring_side or other.spell_effects.has("plane_walk"):
			continue
		if best==null or Shooting.distance(f,other)<Shooting.distance(f,best):
			best=other
	return best


static func no_slowdown(f: Figure) -> bool:
	return f.battle_ref!=null and active(f.battle_ref.get_ref() as GameState)


static func xp(c: GameController,side: int) -> int:
	var s:=c.state
	var result:=10*count(s) if vaults(s) else mini(150,10*count(s))
	if s.scenario_data.get("pd_hoard_found",false):
		result+=40
	if s.scenario_data.has("pd_dungeon_exit"):
		result+=40 if vaults(s) else 30
	for f in s.figures:
		if f.original_side==side and f.campaign_id>=0 and f.exited:
			result+=10 if vaults(s) else 20
	return mini(300,result+PerilousDarkHooks.casting_xp(c,side))
