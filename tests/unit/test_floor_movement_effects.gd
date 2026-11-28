extends TestCase


func _game() -> GameController:
	var b:=make_board([],Vector2(20,16))
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,20,16],"level":0},{"id":"roof","rect":[0,0,20,16],"level":4}],"solids":[[0,3.8,0,20,0.2,16],[7,0,0,1,3,16]]}
	var f:=fig("wizard",0,Vector2(5,5))
	f.surface_id="street"
	var c:=make_game(b,[f],LoadedDice.new([20]))
	c.state.spell_catalog=JsonFile.read("res://data/spells.json")
	c.state.spellbooks[0]={"plane_walk":10,"mud":10}
	c.state.active_id=f.id
	f.actions_left=2
	return c


func test_plane_walk_crosses_wall_not_ceiling() -> void:
	var c:=_game()
	var f:=c.state.active()
	var layout:=c.state.board.floor_geometry()
	var far:=layout.node("street",Vector2(9,5))
	var roof:=layout.node("roof",Vector2(5,5))
	check(not c.layered_reach().can_reach(far))
	check(c.start_cast("plane_walk",f.id))
	check(c.finish_cast(0))
	check(c.layered_reach().can_reach(far))
	check(not c.layered_reach().can_reach(roof))
	check(c.move_on_floor(far))
	check_eq(f.pos,Vector2(9,5))
	check_eq(f.surface_id,"street")


func test_active_mud_does_not_disable_movement() -> void:
	var c:=_game()
	var f:=c.state.active()
	f.pos=Vector2(12,6)
	var layout:=c.state.board.floor_geometry()
	c._magic.terrain.apply(f,"mud",Vector2(13,6),false,14,false,"street")
	check_eq(c.state.board.pieces.size(),1)
	var reach:=c.layered_reach()
	var dest:=layout.node("street",Vector2(13,6))
	check(reach.can_reach(dest))
	if reach.can_reach(dest):
		check_eq(float(reach.cost[dest]),2.0)
		check(c.move_on_floor(dest))
		check_eq(f.pos,Vector2(13,6))


func test_suggestion_cannot_cross_masonry_or_ceiling() -> void:
	var c:=_game()
	var f:=c.state.active()
	f.pos=Vector2(6,5)
	var layout:=c.state.board.floor_geometry()
	var options:=SpellAvailability.floor_suggestion_points(c._magic,f)
	check(options.has(layout.node("street",Vector2(4,5))))
	check(not options.has(layout.node("street",Vector2(9,5))))
	check(not options.has(layout.node("roof",Vector2(6,5))))


func test_flight_ignores_wall_but_not_ceiling_or_void() -> void:
	var b:=make_board([],Vector2(20,16))
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,20,16],"level":0}],"solids":[[7,0,0,1,3,16]]}
	var f:=fig("wizard",0,Vector2(5,5))
	f.def=f.def.with_bonuses({})
	f.def.traits.append("flying")
	f.surface_id="street"
	var c:=make_game(b,[f],Dice.new(17))
	c.state.active_id=f.id
	f.actions_left=2
	var l:=b.floor_geometry()
	var dest:=l.node("street",Vector2(9,5))
	check(c.layered_reach().air_paths.has(dest))
	check_eq(c.layered_reach().cost.get(dest),4.0)
	b.void_regions.append(Rect2(7,0,1,16))
	check(not c.layered_reach().can_reach(dest))
	b.void_regions.clear()
	b.floor_layout["solids"].append([0,3.8,0,20,0.2,16])
	check(not c.layered_reach().can_reach(dest))
	b.floor_layout["solids"].pop_back()
	check(c.move_on_floor(dest))
	check_eq(f.pos,Vector2(9,5))
	check_eq(f.actions_left,1)
	var hp:=f.health
	LayeredFall.apply(c,f,6.0,f)
	check_eq(f.health,hp)


func test_immobilized_guard_cannot_intercept() -> void:
	var c:=_game()
	var f:=c.state.active()
	var guard:=fig("thug",1,Vector2(5,7),99)
	guard.surface_id="street"
	c.state.figures.append(guard)
	guard.spell_effects["bones_of_the_earth"]=true
	check(not c._displacement.guard_can_intercept(f,guard,[]))
	guard.spell_effects.erase("bones_of_the_earth")
	check(c._displacement.guard_can_intercept(f,guard,[]))


## Reference from the original exact flight solver: no broad phase or
## shared ascent cache. Keep its samples and stopping rule unchanged.
func _reference_air_clear(s: GameState,f: Figure,l: FloorLayout,a: Vector3,b: Vector3) -> bool:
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


func _reference_air_route(s: GameState,f: Figure,l: FloorLayout,a: Vector3,b: Vector3) -> PackedVector3Array:
	for i in range(21):
		var h:=maxf(a.y,b.y)+2.0+float(i)*0.5
		var up:=Vector3(a.x,h,a.z)
		var down:=Vector3(b.x,h,b.z)
		if not _reference_air_clear(s,f,l,a,up) or not _reference_air_clear(s,f,l,down,b):
			break
		if _reference_air_clear(s,f,l,up,down):
			return PackedVector3Array([a,up,down,b])
	return PackedVector3Array()


func test_cached_flight_matches_exhaustive_trajectories() -> void:
	var b:=make_board([],Vector2(20,16))
	b.floor_layout={"surfaces":[{"id":"street","rect":[0,0,20,16],"level":0},{"id":"roof","rect":[11,2,6,6],"level":4}],"solids":[[7,0,2,1,3,10],[11,3.8,2,6,0.2,6]],"null_regions":[[2,8,2,2]]}
	var f:=fig("wizard",0,Vector2(5,5))
	f.surface_id="street"
	var guard:=fig("thug",1,Vector2(9,5))
	guard.surface_id="street"
	var elevated:=fig("archer",1,Vector2(14,5))
	elevated.surface_id="roof"
	elevated.elevation=4.0
	var c:=make_game(b,[f,guard,elevated],Dice.new(17))
	var layout:=b.floor_geometry()
	var a:=layout.world(layout.node("street",f.pos))
	var cache: Dictionary={}
	var valid:=0
	var blocked:=0
	for x in range(2,18):
		for z in range(2,11):
			var dest:=Vector3(x,4 if x>=12 and x<=16 and z<=7 else 0,z)
			var expected:=_reference_air_route(c.state,f,layout,a,dest)
			check_eq(LayeredFlight.air_route(c.state,f,layout,a,dest,cache),expected)
			if expected.is_empty():
				blocked+=1
			else:
				valid+=1
	check(valid>0 and blocked>0)
	check(cache.size()<valid+blocked)
	# New query: an intervening figure must not be ignored because the
	# previous ascent was cached.
	guard.pos=f.pos
	guard.elevation=2.0
	var destination:=Vector3(6,0,5)
	check_eq(LayeredFlight.air_route(c.state,f,layout,a,destination,{}),_reference_air_route(c.state,f,layout,a,destination))
