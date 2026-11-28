extends TestCase


func test_cutaway_only_near_intervening_geometry() -> void:
	var camera:=Vector3(5,5,-5)
	var focus:=Vector3(5,0.75,5)
	check(ArchitectureCutaway.blocks(camera,focus,AABB(Vector3(4,0,3),Vector3(2,3,0.5))))
	check(not ArchitectureCutaway.blocks(camera,focus,AABB(Vector3(8,0,3),Vector3(2,3,0.5))))
	check(not ArchitectureCutaway.blocks(camera,focus,AABB(Vector3(4,0,9),Vector3(2,3,0.5))))
	check(not ArchitectureCutaway.blocks(camera,focus,AABB(Vector3(4,-0.4,4),Vector3(2,0.4,2))))


func test_cutaway_does_not_use_convex_bounding_box_as_wall() -> void:
	var prism:=ArchitecturePrism.from_dict({"profile":[[2,0,2],[5,0,5],[5.2,0,4.8],[2.2,0,1.8]],"extrusion":[0,3,0]})
	check(prism.valid)
	check(not ArchitectureCutaway.blocks(Vector3(2.5,2,4.2),Vector3(2.5,1,5.5),prism.bounds,prism))


func test_batched_masonry_respects_original_cutaway_groups() -> void:
	var art:=LayeredGatehouseArt.new()
	var layout:=FloorLayout.from_dict({"surfaces":[{"id":"street","rect":[0,0,16,16],"level":0}],"solids":[[4,0,3,3,3,0.5],[11,0,8,2,3,0.5]]})
	art.build(layout,false)
	var strips: Array[MultiMeshInstance3D]=[]
	for child in art.get_children():
		if child is MultiMeshInstance3D and child.has_meta("occlusion_bounds"):
			strips.append(child)
	check_eq(strips.size(),2)
	art.apply_camera(Vector3(5,2,-5),Vector3(5,0.75,6))
	if strips.size()==2:
		check(not strips[0].visible)
		check(strips[1].visible)
	art.cut_at(INF)
	for strip in strips:
		check(strip.visible)
	art.free()


func test_dynamic_bridge_refresh_preserves_static_masonry() -> void:
	var data: Dictionary={"surfaces":[{"id":"street","rect":[0,0,16,16],"level":0},{"id":"upper","rect":[8,2,6,6],"level":3}],"solids":[[4,0,3,3,3,0.5]]}
	var art:=LayeredGatehouseArt.new()
	art.build(FloorLayout.from_dict(data),false)
	var wall:=art.get_child(0)
	var original:=BoardView.static_floor_key(data)
	data["bridges"]=[{"owner":1,"surface":{"id":"bridge:1","rect":[2,4,6,2],"level":0,"end_level":3},"links":[]}]
	check_eq(BoardView.static_floor_key(data),original)
	art.sync_bridges(FloorLayout.from_dict(data))
	check(art.get_child(0)==wall)
	check(art._bridges.has("bridge:1"))
	var bridge: Node3D=art._bridges["bridge:1"]["node"]
	art.sync_bridges(FloorLayout.from_dict(data))
	check(art._bridges["bridge:1"]["node"]==bridge)
	data["bridges"]=[]
	art.sync_bridges(FloorLayout.from_dict(data))
	check(art._bridges.is_empty())
	check(art.get_child(0)==wall)
	data["solids"].clear()
	check(BoardView.static_floor_key(data)!=original)
	art.free()
