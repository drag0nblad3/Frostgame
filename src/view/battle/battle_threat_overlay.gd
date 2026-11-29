class_name BattleThreatOverlay
extends Node3D
## Independent presentation layer; legal movement markers and route stay intact.
const MELEE:=Color("f2ac56")
const RANGED:=Color("ef7474")


func show_threats(at: Vector3,entries: Array[Dictionary],floor: String) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var lines:=ImmediateMesh.new()
	var material:=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo=true
	var started:=false
	for p in entries:
		if not FloorViewFilter.matches(floor,str(p["surface"])):
			continue
		var color:=RANGED if p["ranged"] else MELEE
		var endpoint: Vector3=p["world"]
		var label:=Label3D.new()
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size=44
		label.pixel_size=0.009
		label.outline_size=10
		label.modulate=color
		label.text=("%s%s · %.1f″"%["SHOT" if p["ranged"] else ("CONTACT" if p["contact"] else "CHARGE?")," + MELEE" if p["ranged"] and p["melee"] else "",p["distance"]])+(" · spent" if p["spent"] else "")
		label.position=endpoint+Vector3.UP*2.9
		add_child(label)
		# Dashed lines indicate proximity, not an actual walking route or ray.
		if not started:
			lines.surface_begin(Mesh.PRIMITIVE_LINES,material)
			started=true
		var a:=at+Vector3.UP*0.25
		var b:=endpoint+Vector3.UP*0.25
		var count:=clampi(ceili(a.distance_to(b)/0.8),1,60)
		for i in count:
			lines.surface_set_color(color)
			lines.surface_add_vertex(a.lerp(b,float(i)/count))
			lines.surface_set_color(color)
			lines.surface_add_vertex(a.lerp(b,(float(i)+0.55)/count))
	if started:
		lines.surface_end()
		var mesh:=MeshInstance3D.new()
		mesh.mesh=lines
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)


static func summary(entries: Array[Dictionary]) -> String:
	var melee:=0
	var ranged:=0
	for p in entries:
		melee+=1 if p["melee"] else 0
		ranged+=1 if p["ranged"] else 0
	return "Potential threats: %d melee / %d ranged. Known enemies only; charge distances and reverse sight are estimates, not legal attacks. Spells and future movement are not predicted."%[melee,ranged]
