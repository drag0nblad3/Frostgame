class_name TycoBlock
extends RefCounted
const ITEM:="gear_pd_tyco_block"
const DIRS: Array[Vector2]=[Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]


## Four adjacent orientations, with a small sliding offset along the wall.
## Exact existing wall placement checks are shared by flat and layered play.
static func placement(c: GameController,index: int) -> Dictionary:
	var f:=c.state.active()
	if f==null or index<0 or index>=12:
		return {}
	var direction:=DIRS[floori(index/3.0)]
	var tangent:=Vector2(direction.y,-direction.x)
	var at:=f.pos+direction*(Figure.BASE_RADIUS+0.5)+tangent*float(index%3-1)*2.0
	var rotated:=direction.x!=0
	var s:=c.state
	var surface:=""
	if s.board.floor_layout.is_empty():
		if not c._magic.terrain.can_place(f,"wall",at,rotated):
			return {}
	else:
		var layout:=s.board.floor_geometry()
		var n:=layout.node(f.surface_id,at)
		if not layout.contains(n,0.0):
			return {}
		at=layout.point(n)
		if not c._magic.terrain.can_place_floor(f,"wall",n,rotated):
			return {}
		surface=f.surface_id
	var rect:=c._magic.terrain.footprint("wall",at,rotated)
	if absf(f.pos.distance_to(f.pos.clamp(rect.position,rect.end))-Figure.BASE_RADIUS)>0.02:
		return {}
	return {"at":at,"rotated":rotated,"surface":surface}


static func choices(c: GameController) -> Array[String]:
	var out: Array[String]=[]
	var f:=c.state.active()
	if f==null or not ActiveGear.has(f,ITEM) or not GearActions.can_use(c,ITEM):
		return out
	for i in 12:
		if not placement(c,i).is_empty():
			out.append("pd_tyco_wall_"+str(i))
	return out


static func command(c: GameController,key: String,_args: Dictionary) -> Variant:
	if not key.begins_with("pd_tyco_wall_"):
		return null
	if not choices(c).has(key):
		return false
	var f:=c.state.active()
	var p:=placement(c,int(key.trim_prefix("pd_tyco_wall_")))
	if p.is_empty():
		return false
	c._spend(f)
	c._magic.terrain.apply(f,"wall",p["at"],p["rotated"],14,false,p["surface"])
	f.items.erase(PerilousGear.item(f,ITEM))
	c.emit("gear_used",{"id":f.id,"gear":ITEM})
	return true
