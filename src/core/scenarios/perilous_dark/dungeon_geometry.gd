class_name DungeonGeometry
extends RefCounted
## Incremental planar geometry on a bounded one-inch authoring lattice.
## Actual movement remains on the ordinary quarter-inch grid.
const SIZE:=64
const START:=Vector2i(32,32)
const DIRS: Array[Vector2i]=[Vector2i(0,1),Vector2i(1,0),Vector2i(0,-1),Vector2i(-1,0)]


static func initial() -> Dictionary:
	var cells: Array[Vector2i]=[]
	for x in range(31,33):
		for y in range(26,32):
			cells.append(Vector2i(x,y))
	return {"cells":cells,"entry":Vector2i(32,26),"dir":DIRS[0],"card":0,"center":Vector2(32,29)}


static func rooms(s: GameState) -> Array:
	return s.scenario_data.get("pd_dungeon_rooms",[])


static func doors(s: GameState) -> Array:
	return s.scenario_data.get("pd_dungeon_doors",[])


static func occupied(s: GameState) -> Dictionary:
	var out: Dictionary={}
	var list:=rooms(s)
	for i in list.size():
		for cell: Vector2i in list[i]["cells"]:
			out[cell]=i
	return out


static func local_rect(width: int,depth: int) -> Rect2i:
	return Rect2i(-floori(width*0.5),0,width,depth)


## Local x points to the right of the direction of entry; local y forward.
static func world(at: Vector2i,dir: Vector2i,p: Vector2) -> Vector2:
	return Vector2(at)+Vector2(dir.y,-dir.x)*p.x+Vector2(dir)*p.y


static func shape(at: Vector2i,dir: Vector2i,spec: Dictionary) -> Dictionary:
	var seen: Dictionary={}
	var cells: Array[Vector2i]=[]
	var center:=Vector2.ZERO
	for rect: Rect2i in spec["rects"]:
		for x in range(rect.position.x,rect.end.x):
			for y in range(rect.position.y,rect.end.y):
				var p:=Vector2i(world(at,dir,Vector2(x+0.5,y+0.5)).floor())
				if not seen.has(p):
					seen[p]=true
					cells.append(p)
					center+=Vector2(p)+Vector2.ONE*0.5
	var exits: Array[Dictionary]=[]
	for item: Array in spec["exits"]:
		var point:=Vector2i(world(at,dir,Vector2(item[0])))
		var direction:=Vector2i(world(Vector2i.ZERO,dir,Vector2(item[1])))
		exits.append({"at":point,"dir":direction,"state":"locked"})
	return {"cells":cells,"entry":at,"dir":dir,"center":center/maxi(1,cells.size()),"exits":exits}


static func fits(s: GameState,room: Dictionary) -> bool:
	var used:=occupied(s)
	for cell: Vector2i in room["cells"]:
		if cell.x<1 or cell.y<1 or cell.x>=SIZE-1 or cell.y>=SIZE-1 or used.has(cell):
			return false
	return not room["cells"].is_empty()


static func edge(cell: Vector2i,dir: Vector2i) -> Vector3i:
	if dir.x!=0:
		return Vector3i(1,cell.x+maxi(0,dir.x),cell.y)
	return Vector3i(0,cell.y+maxi(0,dir.y),cell.x)


static func open_edges(s: GameState) -> Dictionary:
	var out: Dictionary={}
	for door: Dictionary in doors(s):
		if door["state"]!="open":
			continue
		var p: Vector2i=door["at"]
		var d: Vector2i=door["dir"]
		if d.x!=0:
			out[Vector3i(1,p.x,p.y-1)]=true
			out[Vector3i(1,p.x,p.y)]=true
		else:
			out[Vector3i(0,p.y,p.x-1)]=true
			out[Vector3i(0,p.y,p.x)]=true
	return out


static func line_for(axis: Vector2i,start: int,end: int) -> Dictionary:
	var a:=Vector2(axis.y,start) if axis.x==1 else Vector2(start,axis.y)
	var b:=Vector2(axis.y,end) if axis.x==1 else Vector2(end,axis.y)
	return {"a":a,"b":b,"movement":true,"sight":true,"stop":true}


## Merge collinear unit edges and void strips so navigation does not scan
## one collision object per room cell. No hidden-room geometry exists.
static func synchronize(s: GameState) -> void:
	var used:=occupied(s)
	var open:=open_edges(s)
	var segments: Dictionary={}
	for cell: Vector2i in used:
		for dir: Vector2i in DIRS:
			if used.get(cell+dir,-1)==used[cell]:
				continue
			var e:=edge(cell,dir)
			if open.has(e):
				continue
			var key:=Vector2i(e.x,e.y)
			if not segments.has(key):
				segments[key]={}
			segments[key][e.z]=true
	var lines: Array[Dictionary]=[]
	for axis: Vector2i in segments:
		var offsets: Array=segments[axis].keys()
		offsets.sort()
		var start:=int(offsets[0])
		var last:=start
		for i in range(1,offsets.size()):
			var next:=int(offsets[i])
			if next!=last+1:
				lines.append(line_for(axis,start,last+1))
				start=next
			last=next
		lines.append(line_for(axis,start,last+1))
	var voids: Array[Rect2]=[]
	var prior: Dictionary={}
	for y in SIZE:
		var row: Dictionary={}
		var x:=0
		while x<SIZE:
			if used.has(Vector2i(x,y)):
				x+=1
				continue
			var begin:=x
			while x<SIZE and not used.has(Vector2i(x,y)):
				x+=1
			var key:=Vector2i(begin,x-begin)
			if prior.has(key):
				var index:=int(prior[key])
				var r:=voids[index]
				r.size.y+=1.0
				voids[index]=r
				row[key]=index
			else:
				row[key]=voids.size()
				voids.append(Rect2(begin,y,x-begin,1))
		prior=row
	s.board.void_regions=voids
	s.board.set_boundaries(lines)


static func room_at(s: GameState,at: Vector2) -> int:
	var cell:=Vector2i(at.floor())
	for i in rooms(s).size():
		if rooms(s)[i]["cells"].has(cell):
			return i
	return -1


static func adjacent(s: GameState,f: Figure,door: Dictionary) -> bool:
	return f.in_play() and f.pos.distance_to(Vector2(door["at"]))<=1.5 and room_at(s,f.pos)==int(door["room"])


static func points(room: Dictionary,near: Vector2,far: bool=false) -> Array[Vector2]:
	var out: Array[Vector2]=[]
	for cell: Vector2i in room["cells"]:
		out.append(Vector2(cell)+Vector2.ONE*0.5)
	out.sort_custom(func(a: Vector2,b: Vector2)->bool:
		var da:=a.distance_squared_to(near)
		var db:=b.distance_squared_to(near)
		if not is_equal_approx(da,db):
			return da>db if far else da<db
		return a.x<b.x or (a.x==b.x and a.y<b.y))
	return out


static func spawn(c: GameController,type: String,room: Dictionary,at: Vector2,far: bool=false) -> Figure:
	if not c.state.creature_db.available(type):
		return null
	var grid:=MoveGrid.new(c.state.board,null,c.state.figures)
	for p in points(room,at,far):
		if grid.open(MovePlanner.node_at(p)):
			return c._encounters._spawn_at(type,p)
	return null


static func secret_candidates(s: GameState,f: Figure) -> Array[Dictionary]:
	var out: Array[Dictionary]=[]
	var list:=rooms(s)
	var index:=room_at(s,f.pos)
	if index<0:
		return out
	var used:=occupied(s)
	var existing:=doors(s)
	for cell: Vector2i in list[index]["cells"]:
		for dir: Vector2i in DIRS:
			var tangent:=Vector2i(dir.y,-dir.x)
			var next:=cell+tangent
			if used.get(next,-1)!=index or used.has(cell+dir) or used.has(next+dir):
				continue
			var midpoint:=Vector2(cell)+Vector2.ONE*0.5+Vector2(dir+tangent)*0.5
			if f.pos.distance_to(midpoint)>1.5:
				continue
			var p:=Vector2i(midpoint.round())
			var duplicate:=false
			for door: Dictionary in existing:
				if door["at"]==p:
					duplicate=true
					break
			if duplicate:
				continue
			out.append({"at":p,"dir":dir,"room":index,"state":"locked"})
	return out
