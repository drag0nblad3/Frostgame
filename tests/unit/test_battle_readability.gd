extends TestCase


func test_command_columns_fit_available_width() -> void:
	check_eq(BattleHud.action_columns(250.0,160.0,true),1)
	check_eq(BattleHud.action_columns(350.0,160.0,true),2)
	check_eq(BattleHud.action_columns(350.0,210.0,true),1)
	check_eq(BattleHud.action_columns(700.0,160.0,false),4)
	check_eq(BattleHud.action_columns(700.0,300.0,false),2)
	check_eq(BattleHud.action_columns(100.0,300.0,false),1)
	check_eq(BattleHud.action_columns(900.0,160.0,true),2)


func test_shared_command_glyphs() -> void:
	for key: String in ["move_confirm","attack_confirm","cast_confirm","resist_confirm","group_begin"]:
		check_eq(ActionArt.command(key,{}),MenuSymbols.ICONS["save"],key)
	for key: String in ["move_undo","items_back","mind_back"]:
		check_eq(ActionArt.command(key,{}),MenuSymbols.ICONS["back"],key)
	for key: String in ["jump","run_for_it","push_self_15"]:
		check_eq(ActionArt.command(key,{}),ActionArt.ICONS["move"],key)
	check_eq(ActionArt.command("attack_cancel",{}),ActionArt.ICONS["cancel"])
	check_eq(ActionArt.command("ammo_shot",{}),ActionArt.ICONS["shoot"])
	check_eq(ActionArt.command("fight_hand",{}),ActionArt.ICONS["fight"])


func test_journal_retains_recent_nonempty_entries() -> void:
	var history: Array[String]=[]
	BattleJournal.record(history,"")
	check_eq(history.size(),0)
	for i in range(BattleJournal.LIMIT+5):
		BattleJournal.record(history,str(i))
	check_eq(history.size(),BattleJournal.LIMIT)
	check_eq(history[0],"5")
	check_eq(history[-1],str(BattleJournal.LIMIT+4))


func test_floor_filter_follows_new_active_figure_without_overriding_manual_browsing() -> void:
	check_eq(FloorViewFilter.follow_active("upper",1,"upper",2,"street"),"")
	check_eq(FloorViewFilter.follow_active("upper",1,"street",1,"street"),"upper")
	check_eq(FloorViewFilter.follow_active("upper",1,"upper",1,"street"),"")
	check_eq(FloorViewFilter.follow_active(FloorViewFilter.CLIMBING,1,"street",2,"climb:wall"),FloorViewFilter.CLIMBING)
	check_eq(FloorViewFilter.follow_active("upper",1,"street",-1,""),"upper")


func test_locator_reuses_mesh_and_material_and_can_hide() -> void:
	var a:=FigureView.new()
	var b:=FigureView.new()
	a.set_locator(1)
	b.set_locator(1)
	check(a._locator.visible)
	check(a._locator.mesh==b._locator.mesh)
	check(a._locator.material_override==b._locator.material_override)
	check((a._locator.material_override as StandardMaterial3D).no_depth_test)
	a.set_locator(2)
	check(a._locator.material_override!=b._locator.material_override)
	a.set_locator(0)
	check(not a._locator.visible)
	check(b._locator.visible)
	a.free()
	b.free()


func test_focus_points_fit_phone_play_area() -> void:
	var points:=PackedVector3Array([Vector3(14,3,12),Vector3(14,4.8,12)])
	for viewport: Rect2 in [Rect2(0,0,780,360),Rect2(0,0,360,780)]:
		var area:=Rect2(10,60,480,290) if viewport.size.x>viewport.size.y else Rect2(10,100,340,330)
		var pose:=CameraRig.fitted_pose(points,area,viewport,50.0,PI,deg_to_rad(52.0),8.0,80.0)
		var center: Vector3=pose["position"]
		var normal:=Vector3(0,sin(pose["pitch"]),-cos(pose["pitch"]))
		var right:=Vector3.LEFT
		var up:=normal.cross(right).normalized()
		var eye:=center+normal*float(pose["distance"])
		var tan_y:=tan(deg_to_rad(25.0))
		var tan_x:=tan_y*viewport.size.x/viewport.size.y
		for at in points:
			var ray:=at-eye
			var depth:=-ray.dot(normal)
			check(depth>0)
			var screen:=viewport.get_center()+Vector2(ray.dot(right)/(depth*tan_x),-ray.dot(up)/(depth*tan_y))*viewport.size*0.5
			check(area.has_point(screen),str(screen)+" outside "+str(area))
