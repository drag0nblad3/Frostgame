extends TestCase


func _original_clear(s: GameState,f: Figure,l: FloorLayout,a: Vector3,b: Vector3) -> bool:
	var steps:=maxi(1,ceili(a.distance_to(b)*4.0))
	for i in range(steps+1):
		var at:=a.lerp(b,float(i)/steps)
		var p:=Vector2(at.x,at.z)
		if not l.clearance(at,Figure.BASE_RADIUS,1.6) or ScenarioNull.field_at(s.board,p) or TerrainMagic.ward_blocks(s.board,f,p,at.y):
			return false
		for other in s.figures:
			if other!=f and other.in_play() and other.ring_side==f.ring_side and absf(other.elevation-at.y)<0.5 and other.pos.distance_to(p)<Contact.OVERLAP:
				return false
	return true


func _original_route(s: GameState,f: Figure,l: FloorLayout,a: Vector3,b: Vector3) -> PackedVector3Array:
	var low:=maxf(a.y,b.y)+2.0
	for i in range(21):
		var h:=low+float(i)*0.5
		var up:=Vector3(a.x,h,a.z)
		var down:=Vector3(b.x,h,b.z)
		if not _original_clear(s,f,l,a,up) or not _original_clear(s,f,l,down,b):
			break
		if _original_clear(s,f,l,up,down):
			return PackedVector3Array([a,up,down,b])
	return PackedVector3Array()


func test_flight_samples_preserve_routes_and_landing_occupancy() -> void:
	var b:=make_board()
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,36,36],"level":0}],"solids":[[8,0,4,1,4,6],[12,3,5,3,0.5,3]],"null_regions":[[15,4,2,4]]}
	var f:=fig("thug",0,Vector2(5,6))
	var other:=fig("thug",1,Vector2(10,6))
	var c:=make_game(b,[f,other],Dice.new(1))
	var l:=b.floor_geometry()
	var a:=Vector3(5,0,6)
	var ascents: Dictionary={}
	var samples: Dictionary={}
	for x in range(5,19):
		for z in range(3,10):
			for h: float in [0.0,0.5,2.0]:
				var dest:=Vector3(x,h,z)
				check_eq(LayeredFlight.air_route(c.state,f,l,a,dest,ascents,samples),_original_route(c.state,f,l,a,dest))
	check(not samples.is_empty())
	check(samples.size()<=32768)
	# New reach query starts empty after a figure changes position.
	other.pos=Vector2(7,6)
	var dest:=Vector3(7,0,6)
	check_eq(LayeredFlight.air_route(c.state,f,l,a,dest),_original_route(c.state,f,l,a,dest))
