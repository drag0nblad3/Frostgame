class_name LayeredGatehouseArt
extends Node3D
## Visualize the authored volumes and floor surfaces without modifying rules.
var upper_nodes: Array[Node3D] = []
var _cut_height:=INF
var _bridges: Dictionary={}


func build(layout: FloorLayout,include_ground: bool=true,scenario: String="") -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	upper_nodes.clear()
	_bridges.clear()
	for s in layout.surfaces:
		if s.id.begins_with("bridge:"):
			continue
		elif s.id=="stairs" or s.id.begins_with("stair_") and not is_equal_approx(s.level,s.end_level):
			_stairs(s)
		elif s.id=="street" and include_ground:
			var ground := _box(Vector3(s.rect.get_center().x,-0.16,s.rect.get_center().y),Vector3(s.rect.size.x,0.3,s.rect.size.y),Color(0.63,0.74,0.81),false)
			var mat := StoneFinish.material(Color(0.48,0.59,0.66),true)
			mat.set_shader_parameter("footprint_size",s.rect.size)
			mat.set_shader_parameter("city_paving",true)
			mat.set_shader_parameter("snow_amount",0.8)
			ground.material_override=mat
		elif s.id=="landing" or s.id.ends_with("_landing"):
			_box(Vector3(s.rect.get_center().x,s.level-0.09,s.rect.get_center().y),Vector3(s.rect.size.x,0.18,s.rect.size.y),Color(0.51,0.60,0.67),true)
	for solid in layout.solids:
		if layout.magic_solids.has(solid):
			continue
		var start:=get_child_count()
		var roof := solid.position.y>=2.5
		var color := Color(0.43,0.54,0.62) if roof else Color(0.35,0.43,0.49)
		var slab := _box(solid.get_center(),solid.size,color,roof)
		var stone:=StoneFinish.material(color,false,solid.size.y>2.0,Vector2(solid.position.x,solid.position.z))
		stone.set_shader_parameter("footprint_size",Vector2(solid.size.x,solid.size.z))
		stone.set_shader_parameter("building_height",solid.end.y)
		stone.set_shader_parameter("walkable_roof",solid.size.y<=0.5)
		slab.material_override=stone
		slab.set_meta("cut_height",solid.end.y if _is_deck(layout,solid) else solid.position.y)
		if _is_deck(layout,solid):
			_deck_edge(solid)
		elif solid.size.y>=1.7:
			var relief:=Node3D.new()
			add_child(relief)
			relief.position.y=solid.position.y
			relief.set_meta("cut_height",solid.position.y)
			BattlefieldDetail.wall_relief(relief,Rect2(solid.position.x,solid.position.z,solid.size.x,solid.size.z),solid.size.y,scenario)
			if roof:
				upper_nodes.append(relief)
		_mark_group(start,solid,slab.get_meta("cut_height"))
	for prism in layout.convex_solids:
		var node:=MeshInstance3D.new()
		node.mesh=prism.mesh()
		var stone:=StoneFinish.material(Color("75858d"),false,false,Vector2(prism.bounds.position.x,prism.bounds.position.z))
		stone.set_shader_parameter("building_height",prism.bounds.end.y)
		stone.set_shader_parameter("footprint_size",Vector2(prism.bounds.size.x,prism.bounds.size.z))
		stone.set_shader_parameter("frost_detail",GraphicsQuality.mode()>0)
		node.material_override=stone
		add_child(node)
		var cut:=prism.bounds.position.y
		for s in layout.surfaces:
			if not s.polygon.is_empty() and is_equal_approx(s.level,prism.bounds.end.y) and s.rect.is_equal_approx(Rect2(prism.bounds.position.x,prism.bounds.position.z,prism.bounds.size.x,prism.bounds.size.z)):
				cut=s.level
				stone.set_shader_parameter("walkable_roof",true)
				break
		node.set_meta("cut_height",cut)
		node.set_meta("occlusion_bounds",prism.bounds)
		node.set_meta("occlusion_prism",prism)
		if prism.bounds.position.y>=2.5:
			upper_nodes.append(node)
	# Wall volumes get narrow masonry courses (visual only).
	for solid in layout.solids:
		if layout.magic_solids.has(solid):
			continue
		if solid.position.y>0.1:
			continue
		var courses:=2 if GraphicsQuality.mode()==0 else (3 if GraphicsQuality.mode()==1 else 5)
		var strips: Array[Transform3D]=[]
		var size:=Vector3(solid.size.x+0.035,0.035,solid.size.z+0.035)
		for i in range(1,courses):
			var p := solid.get_center()
			p.y=solid.position.y+solid.size.y*float(i)/float(courses)
			strips.append(Transform3D(Basis.IDENTITY.scaled(size),p))
		var course:=_box_batch(strips,Color(0.23,0.32,0.39))
		course.set_meta("cut_height",solid.position.y)
		course.set_meta("occlusion_bounds",solid)

	sync_bridges(layout)


## The bridge is independent of static masonry. Keep its node until its
## authored footprint or heights actually change.
func sync_bridges(layout: FloorLayout) -> void:
	var wanted: Dictionary={}
	for s in layout.surfaces:
		if s.id.begins_with("bridge:"):
			wanted[s.id]=s
	for id in _bridges.keys():
		var entry: Dictionary=_bridges[id]
		if not wanted.has(id) or entry["key"]!=_bridge_key(wanted[id]):
			var node: Node3D=entry["node"]
			upper_nodes.erase(node)
			remove_child(node)
			node.queue_free()
			_bridges.erase(id)
	for id in wanted:
		if not _bridges.has(id):
			var s: FloorSurface=wanted[id]
			_bridges[id]={"key":_bridge_key(s),"node":_bridge(s)}


static func _bridge_key(s: FloorSurface) -> Array:
	return [s.rect,s.level,s.end_level,s.axis_y]


func _bridge(s: FloorSurface) -> MeshInstance3D:
	var a := Vector3(s.rect.get_center().x,s.level,s.rect.get_center().y)
	var b := Vector3(s.rect.get_center().x,s.end_level,s.rect.get_center().y)
	if s.axis_y:
		a.z=s.rect.position.y
		b.z=s.rect.end.y
	else:
		a.x=s.rect.position.x
		b.x=s.rect.end.x
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size=Vector3(2.0,0.065,a.distance_to(b))
	node.mesh=mesh
	var mat := BoardView._mat(Color(0.42,0.85,0.95),0.4)
	mat.emission_enabled=true
	mat.emission=Color(0.18,0.42,0.60)
	node.material_override=mat
	add_child(node)
	node.position=(a+b)*0.5-Vector3.UP*0.035
	node.basis=Basis.looking_at(b-Vector3.UP*0.035-node.position,Vector3.UP)
	upper_nodes.append(node)
	return node


func _stairs(s: FloorSurface) -> void:
	var count := 12
	var w := (s.rect.size.y if s.axis_y else s.rect.size.x)/float(count)
	for i in count:
		var at:=s.rect.get_center()
		if s.axis_y:
			at.y=s.rect.position.y+w*(i+0.5)
		else:
			at.x=s.rect.position.x+w*(i+0.5)
		var h:=s.height_at(at)
		_box(Vector3(at.x,h-0.08,at.y),Vector3(s.rect.size.x,0.16,w+0.012) if s.axis_y else Vector3(w+0.012,0.16,s.rect.size.y),Color(0.55,0.65,0.72),h>=2.5 and s.id!="stairs")


func _is_deck(layout: FloorLayout,solid: AABB) -> bool:
	if solid.size.y>0.5 or minf(solid.size.x,solid.size.z)<0.5:
		return false
	var r:=Rect2(solid.position.x,solid.position.z,solid.size.x,solid.size.z)
	for s in layout.surfaces:
		if is_equal_approx(s.level,s.end_level) and is_equal_approx(s.level,solid.end.y) and s.rect.grow(0.001).encloses(r):
			return true
	return false


func _deck_edge(solid: AABB) -> void:
	# Inlaid perimeter stones, flush with the deck; no collision changes.
	var y := solid.end.y-0.015
	var center := solid.get_center()
	var color := Color(0.74,0.82,0.86)
	var strips: Array[Transform3D]=[]
	for z: float in [solid.position.z+0.09,solid.end.z-0.09]:
		strips.append(Transform3D(Basis.IDENTITY.scaled(Vector3(solid.size.x,0.03,0.18)),Vector3(center.x,y,z)))
	for x: float in [solid.position.x+0.09,solid.end.x-0.09]:
		strips.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.18,0.03,solid.size.z)),Vector3(x,y,center.z)))
	upper_nodes.append(_box_batch(strips,color))


func _box(at: Vector3,size: Vector3,color: Color,upper: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size=size
	node.mesh=mesh
	node.material_override=BoardView._mat(color,0.92)
	node.position=at
	add_child(node)
	if upper:
		upper_nodes.append(node)
	return node


func _mark_group(start: int,bounds: AABB,cut: float) -> void:
	for i in range(start,get_child_count()):
		var child:=get_child(i)
		child.set_meta("cut_height",cut)
		child.set_meta("occlusion_bounds",bounds)


func cut_at(height: float) -> void:
	_cut_height=height
	apply_camera(Vector3.ZERO,null)


func apply_camera(camera_at: Vector3,focus: Variant) -> void:
	var hidden: Dictionary={}
	for child in get_children():
		if not child is Node3D:
			continue
		var shown:=float(child.get_meta("cut_height",child.position.y))<=_cut_height+0.1
		if shown and focus!=null and child.has_meta("occlusion_bounds"):
			var bounds: AABB=child.get_meta("occlusion_bounds")
			var prism: ArchitecturePrism=child.get_meta("occlusion_prism") if child.has_meta("occlusion_prism") else null
			var key: Variant=prism if prism!=null else bounds
			if not hidden.has(key):
				hidden[key]=ArchitectureCutaway.blocks(camera_at,focus,bounds,prism)
			shown=not hidden[key]
		child.visible=shown


func show_upper(on: bool) -> void:
	for n in upper_nodes:
		n.visible=on


## Keep one visibility group per wall/deck, not a global batch that would
## prevent independent architectural cutaways. No collision geometry.
func _box_batch(transforms: Array[Transform3D],color: Color) -> MultiMeshInstance3D:
	var mesh:=BoxMesh.new()
	mesh.size=Vector3.ONE
	mesh.material=BoardView.shared_mat(color,0.92)
	var instances:=MultiMesh.new()
	instances.transform_format=MultiMesh.TRANSFORM_3D
	instances.mesh=mesh
	instances.instance_count=transforms.size()
	var bounds:=AABB()
	for i in transforms.size():
		instances.set_instance_transform(i,transforms[i])
		var piece:=transforms[i]*AABB(-Vector3.ONE*0.5,Vector3.ONE)
		bounds=piece if i==0 else bounds.merge(piece)
	instances.custom_aabb=bounds
	var node:=MultiMeshInstance3D.new()
	node.multimesh=instances
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
