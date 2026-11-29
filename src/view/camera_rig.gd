class_name CameraRig
extends Node3D
## Orbit camera around a point on the table.
## Mouse: left-drag orbit, right-drag pan, wheel zoom.
## Touch: one-finger drag orbit, two-finger drag pan, pinch zoom.

signal tapped(at: Vector2)
signal plan_drag(at: Vector2)
var can_plan_drag: Callable
var _mouse_plan := false
var _touch_plan := false

const TAP_SLOP := 12.0
var _mouse_down := false
var _mouse_start := Vector2.ZERO
var _mouse_dragged := false
var _touch_start := Vector2.ZERO
var _touch_dragged := false

var yaw := PI
var pitch := deg_to_rad(55.0)
var distance := 34.0
var min_distance := 8.0
var max_distance := 80.0
var camera: Camera3D
var manual_revision := 0
var _presentation_tween: Tween
var _touches := {}
var _pinch_start := 0.0
var _pinch_distance := 0.0


func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 50.0
	add_child(camera)
	_apply()


func look_at_table(center: Vector3) -> void:
	position = center
	_apply()


## Fit the whole board, with enough margin for the command strips.
func frame_board(size: Vector2, overhead: bool = false) -> void:
	manual_camera()
	yaw = PI
	pitch = deg_to_rad(87.0 if overhead else 55.0)
	var viewport := get_viewport().get_visible_rect().size
	var aspect := maxf(0.5, viewport.x / maxf(1.0, viewport.y))
	var vertical := deg_to_rad(camera.fov * 0.5)
	var horizontal := atan(tan(vertical) * aspect)
	var along := size.y * sin(pitch) * 0.5
	var depth := size.y * cos(pitch) * 0.5
	var fit_x := size.x * 0.54 / tan(horizontal)
	var fit_y := along * 1.24 / tan(vertical)
	distance = maxf(fit_x, fit_y) + depth + 1.5
	max_distance = maxf(80.0, distance)
	look_at_table(TableSpace.to_world(size * 0.5))


func focus_figure(at: Vector3) -> void:
	manual_camera()
	var viewport:=get_viewport().get_visible_rect().size
	var aspect:=maxf(0.5,viewport.x/maxf(1.0,viewport.y))
	present_pose({"position":at,"distance":maxf(13.0,9.0/aspect),"pitch":deg_to_rad(52.0)})


func frame_surface(surface: FloorSurface) -> void:
	manual_camera()
	var center:=surface.rect.get_center()
	var extent:=maxf(surface.rect.size.x,surface.rect.size.y)
	var viewport:=get_viewport().get_visible_rect().size
	var aspect:=maxf(0.5,viewport.x/maxf(1.0,viewport.y))
	var fit:=extent*0.85/tan(deg_to_rad(camera.fov*0.5))/minf(1.0,aspect)
	present_pose({"position":TableSpace.to_world(center,surface.height_at(center)+0.5),"distance":clampf(fit+4.0,13.0,max_distance),"pitch":deg_to_rad(60.0)})


func _apply() -> void:
	if camera == null:
		return
	pitch = clampf(pitch, deg_to_rad(15.0), deg_to_rad(88.0))
	distance = clampf(distance, min_distance, max_distance)
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
	camera.position = offset
	camera.look_at(global_position, Vector3.UP)


func _pan(delta: Vector2) -> void:
	manual_camera()
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	position -= (right * delta.x + fwd * delta.y) * distance * 0.002
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if ModalInput.blocked():
		cancel_gesture()
		return
	# Native touch is handled below; ignore its emulated mouse events here.
	if event is InputEventMouse and event.device == -1:
		return
	if event is InputEventMouseButton:
		if event.pressed:
			manual_camera()
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_mouse_down = true
				_mouse_start = event.position
				_mouse_dragged = false
				_mouse_plan=can_plan_drag.is_valid() and can_plan_drag.call(event.position)
			else:
				if _mouse_down and not _mouse_dragged and event.position.distance_to(_mouse_start) <= TAP_SLOP:
					tapped.emit(event.position)
				_mouse_down = false
				_mouse_plan=false
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance *= 0.9
			_apply()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance *= 1.1
			_apply()
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			if _mouse_down and event.position.distance_to(_mouse_start) > TAP_SLOP:
				_mouse_dragged = true
			if _mouse_dragged:
				if _mouse_plan:
					plan_drag.emit(event.position)
				else:
					yaw -= event.relative.x * 0.008
					pitch += event.relative.y * 0.006
					_apply()
		elif event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_pan(event.relative)
	elif event is InputEventScreenTouch:
		if event.pressed:
			manual_camera()
			if _touches.is_empty():
				_touch_start = event.position
				_touch_dragged = false
				_touch_plan=can_plan_drag.is_valid() and can_plan_drag.call(event.position)
			else:
				_touch_dragged = true
				_touch_plan=false
			_touches[event.index] = event.position
		else:
			if _touches.has(event.index) and _touches.size() == 1 and not _touch_dragged and event.position.distance_to(_touch_start) <= TAP_SLOP and not event.canceled:
				tapped.emit(event.position)
			_touches.erase(event.index)
			if _touches.is_empty():
				_touch_plan=false
		if _touches.size() == 2:
			_pinch_start = _touch_span()
			_pinch_distance = distance
	elif event is InputEventScreenDrag:
		if not _touches.has(event.index):
			return
		_touches[event.index] = event.position
		if _touches.size() == 1:
			if event.position.distance_to(_touch_start) > TAP_SLOP:
				_touch_dragged = true
			if _touch_dragged:
				if _touch_plan:
					plan_drag.emit(event.position)
				else:
					yaw -= event.relative.x * 0.008
					pitch += event.relative.y * 0.006
					_apply()
		elif _touches.size() == 2:
			_pan(event.relative * 0.5)
			var span := _touch_span()
			if span > 1.0 and _pinch_start > 1.0:
				distance = _pinch_distance * _pinch_start / span
				_apply()


func _touch_span() -> float:
	var pts: Array = _touches.values()
	return (pts[0] as Vector2).distance_to(pts[1])


func cancel_gesture() -> void:
	_mouse_down=false
	_mouse_dragged=false
	_touches.clear()
	_touch_dragged=false
	_pinch_start=0.0
	_mouse_plan=false
	_touch_plan=false


func presentation_pose() -> Dictionary:
	return {"position":position,"distance":distance,"pitch":pitch}


## A camera move is animating.
func presenting() -> bool:
	return _presentation_tween!=null and _presentation_tween.is_valid() and _presentation_tween.is_running()


func manual_camera() -> void:
	manual_revision+=1
	if _presentation_tween!=null and _presentation_tween.is_valid():
		_presentation_tween.kill()
	_presentation_tween=null


func present_pose(pose: Dictionary) -> void:
	if _presentation_tween!=null and _presentation_tween.is_valid():
		_presentation_tween.kill()
	var from := presentation_pose()
	_presentation_tween=create_tween()
	_presentation_tween.tween_method(func(weight: float) -> void:
		position=(from["position"] as Vector3).lerp(pose["position"],weight)
		distance=lerpf(from["distance"],pose["distance"],weight)
		pitch=lerpf(from["pitch"],pose["pitch"],weight)
		_apply(),0.0,1.0,0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Fit a small set of visible world points using the current orbit direction
## and the unobstructed screen area, not the full viewport. No rules access.
func subject_pose(points: PackedVector3Array,area: Rect2) -> Dictionary:
	if points.is_empty():
		return presentation_pose()
	return fitted_pose(points,area,get_viewport().get_visible_rect(),camera.fov,yaw,pitch,min_distance,max_distance)


static func fitted_pose(points: PackedVector3Array,area: Rect2,viewport: Rect2,fov: float,orbit: float,incline: float,minimum: float,maximum: float) -> Dictionary:
	if points.is_empty():
		return {}
	var normal:=Vector3(sin(orbit)*cos(incline),sin(incline),cos(orbit)*cos(incline))
	var right:=Vector3(cos(orbit),0,-sin(orbit))
	var up:=normal.cross(right).normalized()
	var center:=Vector3.ZERO
	for point in points:
		center+=point
	center/=float(points.size())
	var vertical:=tan(deg_to_rad(fov*0.5))
	var horizontal:=vertical*viewport.size.x/maxf(1.0,viewport.size.y)
	var fraction:=Vector2(maxf(0.25,area.size.x/maxf(1.0,viewport.size.x)),maxf(0.25,area.size.y/maxf(1.0,viewport.size.y)))
	var fit:=maxf(12.0,minimum)
	for point in points:
		var delta:=point-center
		var depth:=delta.dot(normal)
		fit=maxf(fit,depth+(absf(delta.dot(right))+1.1)/maxf(0.01,horizontal*fraction.x*0.86))
		fit=maxf(fit,depth+(absf(delta.dot(up))+1.1)/maxf(0.01,vertical*fraction.y*0.86))
	fit=clampf(fit,minimum,maximum)
	var shift:=(area.get_center()-viewport.get_center())/Vector2(maxf(1.0,viewport.size.x),maxf(1.0,viewport.size.y))*2.0
	# Move the orbit center opposite the desired screen displacement.
	center-=right*shift.x*fit*horizontal
	center+=up*shift.y*fit*vertical
	return {"position":center,"distance":fit,"pitch":incline}


## Manual focus uses the same phone-safe rectangle as cinematic framing.
func focus_in_area(at: Vector3,area: Rect2,height: float=1.8) -> void:
	manual_camera()
	var points:=PackedVector3Array([at,at+Vector3.UP*height])
	present_pose(fitted_pose(points,area,get_viewport().get_visible_rect(),camera.fov,yaw,deg_to_rad(52.0),min_distance,max_distance))


## The board corners define the fit, independently of the current orbit.
func frame_board_in_area(size: Vector2,area: Rect2,overhead: bool=false) -> void:
	manual_camera()
	yaw=PI
	var incline:=deg_to_rad(87.0 if overhead else 55.0)
	var points:=PackedVector3Array([Vector3.ZERO,Vector3(size.x,0,0),Vector3(0,0,size.y),Vector3(size.x,0,size.y),Vector3(size.x*0.5,5.0,size.y*0.5)])
	# A narrow landscape play area needs more distance than a full viewport.
	var pose:=fitted_pose(points,area,get_viewport().get_visible_rect(),camera.fov,yaw,incline,min_distance,240.0)
	max_distance=maxf(80.0,float(pose["distance"]))
	# Explicit tabletop/overhead presets apply immediately; no moving
	# camera underneath the next tap. Cinematic focus still animates.
	position=pose["position"]
	distance=float(pose["distance"])
	pitch=float(pose["pitch"])
	_apply()


func frame_surface_in_area(surface: FloorSurface,area: Rect2) -> void:
	manual_camera()
	var points:=PackedVector3Array()
	for at: Vector2 in [surface.rect.position,Vector2(surface.rect.end.x,surface.rect.position.y),surface.rect.end,Vector2(surface.rect.position.x,surface.rect.end.y)]:
		points.append(TableSpace.to_world(at,surface.height_at(at)))
	var pose:=fitted_pose(points,area,get_viewport().get_visible_rect(),camera.fov,yaw,deg_to_rad(60.0),min_distance,240.0)
	max_distance=maxf(max_distance,float(pose["distance"]))
	present_pose(pose)


func quarter_turn(direction: int) -> void:
	manual_camera()
	yaw=wrapf(yaw+signf(float(direction))*PI*0.5,-PI,PI)
	_apply()
