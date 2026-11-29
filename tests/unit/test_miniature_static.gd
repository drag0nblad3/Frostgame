extends TestCase


func test_static_copy_merges_parts_and_keeps_bounds() -> void:
	var defs := db()
	var f := Figure.new(1, defs.get_def("wizard"), 0, Vector2.ZERO, defs.unarmed())
	var model := MiniatureFactory.create(f, Color.BLUE)
	var parts := MiniatureStatic.parts(model)
	var jointed := AABB()
	for mi in parts:
		var box := MiniatureStatic.local_transform(model, mi) * mi.get_aabb()
		jointed = box if jointed.size == Vector3.ZERO else jointed.merge(box)
	var merged := MiniatureStatic.ensure(model)
	check(not merged.visible, "hidden until a FigureView shows it")
	check(merged.get_child_count() > 0 and merged.get_child_count() < parts.size(), "fewer draws than jointed parts")
	var bounds := AABB()
	for mi: MeshInstance3D in merged.get_children():
		bounds = mi.get_aabb() if bounds.size == Vector3.ZERO else bounds.merge(mi.get_aabb())
	check(bounds.position.is_equal_approx(jointed.position) and bounds.size.is_equal_approx(jointed.size), "same silhouette")
	check_eq(MiniatureStatic.ensure(model), merged)
	check_eq(MiniatureStatic.parts(model).size(), parts.size())
	model.free()


func test_figure_view_shows_joints_only_while_animating() -> void:
	var defs := db()
	var f := Figure.new(1, defs.get_def("thug"), 0, Vector2(5, 5), defs.unarmed())
	var view := FigureView.new()
	view.setup(f, "Blue")
	check(view._static.visible and not view._jointed[0].visible, "standing figure uses merged copy")
	view.set_active(true)
	check(not view._static.visible and view._jointed[0].visible, "active figure uses joints")
	view.set_active(false)
	view.begin_move(2.0)
	check(not view._static.visible, "moving figure uses joints")
	view.end_move()
	check(view._static.visible, "back to merged copy")
	view.attack_pose(0.5)
	check(not view._static.visible, "posing figure uses joints")
	view.attack_pose(0.0)
	check(view._static.visible)
	view.free()


func test_frame_caps_follow_quality() -> void:
	var saved := GraphicsQuality._mode
	GraphicsQuality._mode = 0
	check_eq(FrameGovernor.active_fps(), 30)
	check_eq(FrameGovernor.idle_fps(), 30)
	GraphicsQuality._mode = 1
	check_eq(FrameGovernor.active_fps(), 60)
	check_eq(FrameGovernor.idle_fps(), 30)
	GraphicsQuality._mode = saved
	check(not FrameGovernor.enabled(), "headless runs stay uncapped")


func test_primitive_meshes_merge() -> void:
	var model := Node3D.new()
	MiniatureFactory.cylinder(model, Vector3.ZERO, 0.2, 0.2, 0.5, Color.RED)
	MiniatureFactory.sphere(model, Vector3.UP, Vector3.ONE * 0.3, Color.RED)
	var merged := MiniatureStatic.ensure(model)
	check(merged.get_child_count() > 0)
	model.free()
