extends TestCase


func test_ruins_keep_logical_bounding_box() -> void:
	var mesh := RuinedMesh.build(Vector2(6,4),4.0,17)
	var bounds := mesh.get_aabb()
	check(is_equal_approx(bounds.size.x,6.0))
	check(is_equal_approx(bounds.size.y,4.0))
	check(is_equal_approx(bounds.size.z,4.0))


func test_outskirts_do_not_reach_playing_surface() -> void:
	var board := Board.new()
	board.size = Vector2(36,36)
	var city := CityScenery.build(board,"treasure_skirmish")
	check(city.get_child_count()>0)
	for child in city.get_children():
		if child is MeshInstance3D:
			check((child.transform*child.mesh.get_aabb()).end.y<0.0)
	city.free()
	var indoor := CityScenery.build(board,"underground_library")
	check_eq(indoor.get_child_count(),4)
	for side in 4:
		check(indoor.has_node("District%d"%side))
		for entry in ExteriorProfile.plan(board.size,"underground_library",1,2,side):
			check(entry["kind"] in ["shelf","pillar","archive","colonnade"])
	indoor.free()


func test_city_regions_preserve_independent_foreground_visibility() -> void:
	var board:=Board.new()
	board.size=Vector2(36,36)
	var city:=CityScenery.build_procedural(board,"treasure_skirmish")
	for side in 4:
		var district:=city.get_node("District%d"%side)
		check(district.get_child_count()>1)
		for child in district.get_children():
			check(str(child.name).begins_with("Row"))
	CityScenery.update_foreground(city,Vector3(18,2,-10),board.size)
	check(not city.get_node("District0").visible)
	check(city.get_node("District2").visible)
	CityScenery.update_foreground(city,Vector3(18,45,18),board.size)
	for side in 4:
		check(city.get_node("District%d"%side).visible)
	city.free()
