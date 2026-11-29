class_name FigureView
extends Node3D
## Procedural miniature, side-colored base, compact status label and active ring.

const SIDE_COLORS := [Color(0.25, 0.5, 0.95), Color(0.9, 0.3, 0.25), Color(0.3, 0.8, 0.4), Color(0.9, 0.8, 0.3)]
var figure_id := 0
var _plate: Label3D
var _tactical: Label3D
var _locator: MeshInstance3D
static var _locator_mesh: TorusMesh
static var _locator_materials: Dictionary={}
var _model: Node3D
var _static: Node3D
var _jointed: Array[MeshInstance3D] = []
var _model_key := ""
var _base: MeshInstance3D
var _ring: MeshInstance3D
var _height := 1.6
var _facing := 0.0
var _health_track: MeshInstance3D
var _health_fill: MeshInstance3D
var _shield_ring: MeshInstance3D
var _model_rest_y := 0.12
var _moving := false
var _stride := 0.0
var _profile := "walk"
var _weapon := ""
var _ranged := ""
var _running := false
var _active := false
var _posing := false
var _last_move_pos := Vector3.ZERO
var _idle_phase := 0.0
var _idle_elapsed := 0.0


func setup(f: Figure, _side_name: String) -> void:
	figure_id = f.id
	set_process(false)
	_base = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = Figure.BASE_RADIUS
	cyl.bottom_radius = Figure.BASE_RADIUS
	cyl.height = 0.12
	cyl.radial_segments=24
	cyl.rings=0
	_base.mesh = cyl
	_base.position.y = 0.06
	add_child(_base)
	MiniaturePlinth.create(self,f.id)
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.7
	torus.rings=24
	torus.ring_segments=6
	_ring.mesh = torus
	_ring.material_override = BoardView.shared_mat(Color(1, 0.95, 0.4), 0.3)
	_ring.position.y = 0.08
	_ring.visible = false
	add_child(_ring)
	var health_bar := BoxMesh.new()
	health_bar.size = Vector3(0.82, 0.045, 0.095)
	_health_track = MeshInstance3D.new()
	_health_track.mesh = health_bar
	_health_track.material_override = BoardView.shared_mat(Color(0.09, 0.12, 0.16), 0.8)
	_health_track.position = Vector3(0, 0.10, 0.46)
	_health_track.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_base.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_health_track)
	_health_fill = MeshInstance3D.new()
	_health_fill.mesh = health_bar
	_health_fill.position = Vector3(0, 0.133, 0.46)
	_health_fill.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_health_fill)
	_shield_ring = MeshInstance3D.new()
	var ward := TorusMesh.new()
	ward.inner_radius = 0.46
	ward.outer_radius = 0.51
	ward.rings=24
	ward.ring_segments=6
	_shield_ring.mesh = ward
	_shield_ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield_ring.material_override = _ward_material()
	_shield_ring.position.y = 0.16
	add_child(_shield_ring)
	_plate = Label3D.new()
	_plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_plate.no_depth_test = true
	_plate.font_size = 44
	_plate.outline_size = 9
	_plate.visibility_range_end_margin = LABEL_FADE
	_plate.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_style_plate(false)
	add_child(_plate)
	position = TableSpace.to_world(f.pos, f.elevation)
	refresh(f)


static var _ward: StandardMaterial3D
## Name plates fade out when the camera is too far to read them; the active
## figure's plate instead keeps a constant on-screen size.
const LABEL_RANGE := 26.0
const LABEL_FADE := 6.0
const LABEL_WORLD_PIXEL := 0.0105
const LABEL_SCREEN_PIXEL := 0.00065


func _style_plate(active: bool) -> void:
	_plate.fixed_size = active
	_plate.pixel_size = LABEL_SCREEN_PIXEL if active else LABEL_WORLD_PIXEL
	_plate.visibility_range_end = 0.0 if active else LABEL_RANGE


static func _ward_material() -> StandardMaterial3D:
	if _ward == null:
		_ward = BoardView._mat(Color(0.23, 0.72, 0.98), 0.35)
		_ward.emission_enabled = true
		_ward.emission = Color(0.15, 0.52, 0.86)
	return _ward


func refresh(f: Figure,health_override: Variant=null) -> void:
	var health := f.health if health_override==null else int(health_override)
	var color: Color = Color(0.65, 0.45, 0.75) if f.side < 0 else SIDE_COLORS[f.side % SIDE_COLORS.size()]
	var base_color := color.darkened(0.12)
	if f.ring_side==1:
		base_color=base_color.lerp(Color(0.31,0.85,0.76),0.65)
	if _base.material_override==null or _base.material_override.albedo_color!=base_color:
		_base.material_override = BoardView.shared_mat(base_color,0.62)
	_profile=MiniatureMotion.profile(f)
	_weapon=f.melee.id if f.melee!=null else ""
	_ranged=f.ranged.id if f.ranged!=null else ""
	var phantom := IllusionRules.phantom(f)
	var transparent := f.spell_effects.has("invisibility") or phantom
	var key := "%s:%d:%s:%s:%s:%s" % [f.def.id, f.side, f.melee.id if f.melee != null else "", f.ranged.id if f.ranged != null else "", transparent,SchoolArt.of_figure(f)]
	key+=":%d:%s"%[f.appearance,VeteranDetails.signature(f)]
	if key != _model_key or _model == null:
		if _model != null:
			remove_child(_model)
			_model.queue_free()
		_model = TetherView.build() if RedKingTethers.pylon(f) else MiniatureFactory.create(f, color)
		_model.position.y += 0.12
		_model_rest_y = _model.position.y
		_model.rotation.y = _facing
		add_child(_model)
		_model_key = key
		if transparent:
			MiniatureBatch.fade(_model)
		_static = MiniatureStatic.ensure(_model)
		_jointed = MiniatureStatic.parts(_model)
		_sync_static()
	_height = 2.0 if f.def.traits.has("large") else (1.8 if f.def.role in ["wizard", "apprentice"] else 1.5)
	if f.def.traits.has("animal") and f.def.id != "white_gorilla":
		_height = 0.95 if not f.def.traits.has("large") else 1.3
	if f.def.id in ["imp", "small_construct", "animated_skull"]:
		_height = 1.15
	elif f.def.id in ["giant_worm", "major_demon", "large_construct"]:
		_height = 2.35
	elif f.def.id == "genie":
		_height = 1.85
	if RedKingTethers.pylon(f):
		_height=2.8
	_plate.position.y = _height + 0.42
	var ratio := clampf(float(health) / maxf(1.0, float(f.def.health)), 0.0, 1.0)
	_health_fill.scale.x = maxf(0.01, ratio)
	_health_fill.position.x = -0.41 * (1.0 - ratio)
	var health_color := Color(0.31,0.75,0.47) if ratio>0.5 else Color(0.95,0.49,0.23)
	if _health_fill.material_override==null or _health_fill.material_override.albedo_color!=health_color:
		_health_fill.material_override=BoardView.shared_mat(health_color,0.7)
	_shield_ring.visible = f.elemental_shield > 0 or f.spell_effects.has("shield")
	var suffix := " · Illusion" if phantom else (" · Invisible" if transparent else "")
	var status := " · Loot" if f.treasure_id >= 0 else ""
	if RedKingRingworld.active(RedKingVeil.of(f)):
		status+=" · INSIDE" if f.ring_side==1 else " · OUTSIDE"
	if f.poisoned:
		status += " · Poison"
	if ScenarioNull.muted(f):
		status += " · Null"
	if f.def.traits.has("immune_normal"):
		status += " · Magic only"
	_plate.text = "%s%s%s\n%d/%d" % [f.label(), suffix, status, health, f.def.health]
	_plate.modulate = Color(1, 1, 1) if health * 2 > f.def.health else Color(1, 0.6, 0.4)


## Updated only at settled action boundaries, never during a bot worker.
func set_tactical_status(info: Dictionary) -> void:
	if info.is_empty():
		if is_instance_valid(_tactical):
			_tactical.hide()
		return
	if not is_instance_valid(_tactical):
		_tactical=Label3D.new()
		_tactical.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		_tactical.font_size=38
		_tactical.pixel_size=0.008
		_tactical.outline_size=9
		add_child(_tactical)
	_tactical.position.y=_height+0.96
	_tactical.text=str(info["text"])
	_tactical.modulate=info["color"]
	_tactical.show()


## Standing figures draw the merged copy; moving, posing or active ones the joints.
func _sync_static() -> void:
	MiniatureStatic.show_static(_static,_jointed,not _moving and not _active and not _posing)


func face_toward(at: Vector3) -> void:
	var dir := at - position
	if Vector2(dir.x, dir.z).length_squared() < 0.0001:
		return
	_facing = atan2(-dir.x, -dir.z)
	if _model != null:
		if not _moving:
			_model.rotation.y = _facing


func begin_move(distance: float=0.0) -> void:
	_running=distance>=4.0
	_moving = true
	_stride = 0.0
	_last_move_pos=position
	set_process(true)
	_sync_static()


func end_move() -> void:
	_moving = false
	set_process(_active and GraphicsQuality.mode()>0)
	if _model != null:
		_model.position.y = _model_rest_y
		_model.rotation.x = 0.0
		_model.rotation.z = 0.0
		MiniatureMotion.reset(_model)
		_model.rotation.y=_facing
	_sync_static()


func _process(delta: float) -> void:
	if _model==null:
		return
	if _moving:
		_model.rotation.y=lerp_angle(_model.rotation.y,_facing,1.0-exp(-24.0*delta))
		var distance := position.distance_to(_last_move_pos)
		_last_move_pos=position
		_stride+=minf(distance,1.5)*TAU/(2.0 if _running else 1.60)
		MiniatureMotion.travel(_model,_profile,_stride,_model_rest_y,_running)
	elif _active and not _posing:
		_idle_elapsed+=delta
		if _idle_elapsed<0.05:
			return
		_idle_phase+=_idle_elapsed*2.4
		_idle_elapsed=0.0
		SecondaryMotion.idle(_model,_profile,_idle_phase,_model_rest_y)


func attack_pose(amount: float) -> void:
	_set_posing(amount)
	if _model != null:
		MiniatureMotion.action(_model,_profile,"attack",amount,_model_rest_y,_weapon)


func cast_pose(amount: float) -> void:
	_set_posing(amount)
	if _model != null:
		MiniatureMotion.action(_model,_profile,"cast",amount,_model_rest_y,_weapon)


func shot_pose(amount: float) -> void:
	_set_posing(amount)
	if _model != null:
		MiniatureMotion.action(_model,_profile,"shot",amount,_model_rest_y,_ranged)


func guard_pose(amount: float) -> void:
	_set_posing(amount)
	if _model != null:
		MiniatureMotion.action(_model,_profile,"guard",amount,_model_rest_y,_weapon)


func recoil_pose(amount: float) -> void:
	_set_posing(amount)
	if _model != null:
		MiniatureMotion.action(_model,_profile,"recoil",amount,_model_rest_y,_weapon)


func _set_posing(amount: float) -> void:
	var posing:=not is_zero_approx(amount)
	if posing!=_posing:
		_posing=posing
		_sync_static()


func set_active(on: bool) -> void:
	_ring.visible = on
	_style_plate(on)
	_active=on
	set_process(_moving or (on and GraphicsQuality.mode()>0))
	if not on and not _moving and not _posing and _model!=null:
		MiniatureMotion.reset(_model)
		_model.position.y=_model_rest_y
		_model.rotation.x=0.0
		_model.rotation.z=0.0
	_sync_static()


func take_out() -> Tween:
	set_process(false)
	_active=false
	_moving=false
	_plate.visible = false
	if is_instance_valid(_tactical):
		_tactical.hide()
	_ring.visible = false
	set_locator(0)
	_health_fill.hide()
	_health_track.hide()
	_shield_ring.hide()
	var t := create_tween()
	t.tween_property(self, "rotation:z", PI * 0.5, 0.4)
	t.tween_property(self, "scale", Vector3(0.6, 0.6, 0.6), 0.3)
	t.tween_callback(func() -> void: visible = false)
	return t


func body_height() -> float:
	return _height * 0.65


## Low-cost through-terrain position cue, not a second miniature or a
## claim of rules visibility. 0=off, 1=ready ally, 2=active ally.
func set_locator(kind: int) -> void:
	if kind==0:
		if is_instance_valid(_locator):
			_locator.hide()
		return
	if not is_instance_valid(_locator):
		if _locator_mesh==null:
			_locator_mesh=TorusMesh.new()
			_locator_mesh.inner_radius=0.72
			_locator_mesh.outer_radius=0.79
			_locator_mesh.rings=24
			_locator_mesh.ring_segments=5
		_locator=MeshInstance3D.new()
		_locator.mesh=_locator_mesh
		_locator.position.y=0.18
		_locator.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_locator)
	if not _locator_materials.has(kind):
		var m:=StandardMaterial3D.new()
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test=true
		m.albedo_color=Color(1.0,0.84,0.38,0.92) if kind==2 else Color(0.36,0.85,0.95,0.64)
		m.render_priority=2
		_locator_materials[kind]=m
	_locator.material_override=_locator_materials[kind]
	_locator.show()
