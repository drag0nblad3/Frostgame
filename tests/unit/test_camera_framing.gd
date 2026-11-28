extends TestCase
## Camera tests use a pure projection model; no rendering or battle state.

func test_phone_combat_framing_moves_subject_away_from_dock() -> void:
	var points:=PackedVector3Array([Vector3(12,0,12),Vector3(12,1.6,12),Vector3(14,0,13),Vector3(14,1.6,13)])
	for viewport: Rect2 in [Rect2(0,0,780,360),Rect2(0,0,360,780)]:
		var area:=Rect2(10,60,480,290) if viewport.size.x>viewport.size.y else Rect2(10,100,340,330)
		var pose:=CameraRig.fitted_pose(points,area,viewport,50.0,PI,deg_to_rad(55.0),8.0,80.0)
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
		check(float(pose["distance"])>=12.0)
