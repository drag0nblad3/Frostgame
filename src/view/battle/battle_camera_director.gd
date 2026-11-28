class_name BattleCameraDirector
extends RefCounted
## Frames visible combatants only. A manual camera gesture always wins.
var rig: CameraRig
var enabled := false
var framing_area: Callable
var _saved: Dictionary={}
var _revision := 0
var _interrupted := false


func before(event: GameEvent,views: Dictionary) -> void:
	if not enabled or rig==null or ModalInput.blocked():
		finish()
		return
	var beat := BattlePresentation.beat(event)
	if beat=="context" and event.type in ["activate","end_activation","phase","turn_start","game_over"]:
		finish()
	if beat not in ["action","movement"] or _interrupted:
		return
	var a: FigureView=views.get(event.data.get("id",-1))
	var b: FigureView=views.get(event.data.get("target",-1))
	if not is_instance_valid(a) or not a.is_visible_in_tree():
		return
	if event.type in ["fight","shoot","spell_shot"] and (not is_instance_valid(b) or not b.is_visible_in_tree()):
		return
	var points:=PackedVector3Array([a.global_position,a.global_position+Vector3.UP*1.6])
	if is_instance_valid(b) and b.is_visible_in_tree():
		points.append(b.global_position)
		points.append(b.global_position+Vector3.UP*1.6)
	# For visible movement only, frame a short destination, not a
	# cross-board portal or a route to an unseen floor.
	if beat=="movement":
		var path: Variant=event.data.get("path")
		if path is PackedVector3Array and path.size()>1 and path[-1].distance_to(a.global_position)<9.0 and absf(path[-1].y-a.global_position.y)<2.0:
			points.append(path[-1])
			points.append(path[-1]+Vector3.UP*1.6)
		elif not path is PackedVector3Array:
			return
		else:
			return
	if not _saved.is_empty() and rig.manual_revision!=_revision:
		_saved.clear()
		_interrupted=true
		return
	if _saved.is_empty():
		_saved=rig.presentation_pose()
		_revision=rig.manual_revision
	var area:=rig.get_viewport().get_visible_rect()
	if framing_area.is_valid():
		area=framing_area.call()
	rig.present_pose(rig.subject_pose(points,area))


func finish() -> void:
	if rig!=null and not _saved.is_empty() and rig.manual_revision==_revision:
		rig.present_pose(_saved)
	_saved.clear()
	_interrupted=false
