class_name ExpeditionRooms
extends RefCounted
## A separate chamber is an isolated physical support; ordinary movement,
## melee, loot, creature activations and snapshots work inside it.
const PREFIX:="pd_hole_"


static func in_room(f: Figure) -> bool:
	return f!=null and f.surface_id.begins_with(PREFIX)


static func room_id(index: int) -> String:
	return PREFIX+str(index)


static func rooms(s: GameState) -> Array:
	return s.scenario_data.get("pd_rooms",[])


static func find(s: GameState,id: String) -> Dictionary:
	for room: Dictionary in rooms(s):
		if room["surface"]==id:
			return room
	return {}


## Each room has its own level and encounter identity. The identical x/z
## footprint never creates contact or sight between separate rooms.
static func create(c: GameController,f: Figure) -> bool:
	var s:=c.state
	if not HuntingGround.active(s) or not f.in_play() or in_room(f) or s.board.floor_layout.is_empty():
		return false
	var list:=rooms(s)
	var index:=list.size()
	var id:=room_id(index)
	var surface: Dictionary={"id":id,"rect":[12,12,6,6],"level":-8.0-6.0*index}
	var record: Dictionary={"surface":id,"origin":f.pos,"origin_surface":f.surface_id,"origin_height":f.elevation,"ring":index+1,"spider":-1}
	s.board.floor_layout["surfaces"].append(surface)
	list.append(record)
	s.scenario_data["pd_rooms"]=list
	s.board.invalidate_terrain()
	c.emit("floor_layout_changed",{"surface":id})
	var layout:=s.board.floor_geometry()
	var node:=layout.node(id,Vector2(12.75,12.75))
	var spider_node:=layout.node(id,Vector2(17.25,17.25))
	if not layout.standable(node) or not layout.standable(spider_node):
		c.emit("expedition_rule_pending",{"id":f.id,"rule":"room_support"})
		return false
	transfer(c,f,node,index+1)
	var spider:=c._encounters._spawn_at("ice_spider",layout.point(spider_node),-1,index+1,id,layout.height(spider_node))
	record["spider"]=spider.id
	if c.dice.d20()>=16:
		var token:=TreasureToken.new(s.treasures.size(),Vector2(12.75,17.25))
		token.central=false
		token.surface_id=id
		token.ring_side=index+1
		s.treasures.append(token)
		c.emit("expedition_new_treasure",{"treasure":token.id})
	c.emit("expedition_hole_open",{"id":f.id,"surface":id,"at":record["origin"]})
	return true


static func transfer(c: GameController,f: Figure,node: Vector3i,ring: int) -> void:
	var layout:=c.state.board.floor_geometry()
	var old:=Vector3(f.pos.x,f.elevation,f.pos.y)
	var surface:=f.surface_id
	f.pos=layout.point(node)
	f.elevation=layout.height(node)
	f.surface_id=layout.surface_id(node)
	f.ring_side=ring
	f.disengaged.clear()
	for other in c.state.figures:
		other.disengaged.erase(f.id)
	for id in f.carried_treasures():
		var token:=c.state.treasure(id)
		token.ring_side=ring
		token.surface_id=f.surface_id
		token.pos=f.pos
	c.emit("layered_move",{"id":f.id,"path":PackedVector3Array([old,layout.world(node)]),"surfaces":[surface,f.surface_id],"cost":0.0,"teleport":true})


static func spider_alive(s: GameState,room: Dictionary) -> bool:
	var spider:=s.figure(int(room.get("spider",-1)))
	return spider!=null and spider.in_play()


static func entrance(s: GameState,f: Figure,room: Dictionary) -> bool:
	return not in_room(f) and f.ring_side==0 and f.surface_id==room["origin_surface"] and f.pos.distance_to(room["origin"])<=Contact.CONTACT and absf(f.elevation-float(room["origin_height"]))<0.5


static func room_nodes(s: GameState,room: Dictionary) -> Array[Vector3i]:
	var layout:=s.board.floor_geometry()
	var out: Array[Vector3i]=[]
	for n in BattlePlacement.nodes(s.board,Vector2(15,15),5.0,layout.index_of(room["surface"])):
		if BattlePlacement.floor_open(s,n,null,Figure.BASE_RADIUS,1.6,true,null,int(room["ring"])):
			out.append(n)
	return out


static func return_node(s: GameState,f: Figure,room: Dictionary) -> Variant:
	var layout:=s.board.floor_geometry()
	var n:=layout.node(room["origin_surface"],room["origin"])
	# No automatic displacement to a different floor or across terrain.
	if BattlePlacement.floor_open(s,n,null,Figure.BASE_RADIUS,1.6,false,null,0):
		return n
	return null


static func choices(c: GameController) -> Array[String]:
	var out: Array[String]=[]
	var s:=c.state
	var f:=s.active()
	if not HuntingGround.active(s) or f==null or f.side!=0 or not c.can_move() or IllusionRules.phantom(f) or f.spell_effects.has("plane_walk"):
		return out
	if in_room(f):
		var room:=find(s,f.surface_id)
		if not room.is_empty() and not spider_alive(s,room) and MoveRules.allowance(f)>=5.0 and return_node(s,f,room)!=null:
			out.append("pd_climb_hole")
		return out
	for i in rooms(s).size():
		var room: Dictionary=rooms(s)[i]
		if entrance(s,f,room) and not room_nodes(s,room).is_empty():
			out.append("pd_enter_hole_"+str(i))
	return out


static func command(c: GameController,key: String,_args: Dictionary) -> Variant:
	if key!="pd_climb_hole" and not key.begins_with("pd_enter_hole_"):
		return null
	if not choices(c).has(key):
		return false
	var s:=c.state
	var f:=s.active()
	if key=="pd_climb_hole":
		var room:=find(s,f.surface_id)
		var n: Variant=return_node(s,f,room)
		if n==null:
			return false
		c.spend_move(f)
		transfer(c,f,n,0)
		return true
	var room: Dictionary=rooms(s)[int(key.trim_prefix("pd_enter_hole_"))]
	var nodes:=room_nodes(s,room)
	if nodes.is_empty():
		return false
	c.spend_move(f)
	transfer(c,f,nodes[0],int(room["ring"]))
	f.actions_left=0
	return true
