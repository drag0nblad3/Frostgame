class_name MiniatureStatic
extends RefCounted
## A standing miniature drawn as one mesh per material instead of one per joint.
## Articulated parts cost ~20 draw calls (plus shadow draws) per figure; most
## figures stand still most of the time, so FigureView shows this merged copy
## and switches back to the jointed parts only while moving, posing or active.

const NAME := "StaticPose"
const ATTRIBUTES := Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT \
	| Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2 | Mesh.ARRAY_FORMAT_INDEX


## Returns the merged rest-pose copy (hidden), building it once. Build-time bakes pass
## lods=true so phones also get simplified meshes for distant figures.
static func ensure(model: Node3D, lods: bool = false) -> Node3D:
	var existing := model.get_node_or_null(NAME) as Node3D
	if existing != null:
		return existing
	var groups := {}
	var mats := {}
	for mi: MeshInstance3D in parts(model):
		var xf := local_transform(model, mi)
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i)
			var key := "%d:%d" % [mat.get_instance_id() if mat != null else 0, _format(mi.mesh, i)]
			if not groups.has(key):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[key] = st
				mats[key] = mat
			(groups[key] as SurfaceTool).append_from(mi.mesh, i, xf)
	var root := Node3D.new()
	root.name = NAME
	root.visible = false # Shown by FigureView; portraits keep the jointed parts.
	for key: String in groups:
		var mesh := (groups[key] as SurfaceTool).commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var node := MeshInstance3D.new()
		node.mesh = _with_lods(mesh) if lods else mesh
		node.material_override = mats[key]
		root.add_child(node)
	model.add_child(root)
	return root


## Visible mesh parts outside the merged copy, in rest pose.
static func parts(model: Node3D) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	_collect(model, found)
	return found


static func _collect(node: Node, found: Array[MeshInstance3D]) -> void:
	for child in node.get_children():
		if child.name == NAME or (child is Node3D and not (child as Node3D).visible):
			continue
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null and (child as MeshInstance3D).mesh.get_surface_count() > 0:
			found.append(child)
		_collect(child, found)


static func local_transform(model: Node3D, node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var at: Node = node
	while at != null and at != model:
		if at is Node3D:
			xf = (at as Node3D).transform * xf
		at = at.get_parent()
	return xf


## Shows the merged copy (still) or the jointed parts (animating).
static func show_static(merged: Node3D, jointed: Array[MeshInstance3D], still: bool) -> void:
	if merged == null:
		return
	merged.visible = still
	for mi in jointed:
		if is_instance_valid(mi):
			mi.visible = not still


## Attribute layout of a surface; PrimitiveMesh has no surface_get_format().
static func _format(mesh: Mesh, surface: int) -> int:
	if mesh is ArrayMesh:
		return (mesh as ArrayMesh).surface_get_format(surface) & ATTRIBUTES
	var arrays := mesh.surface_get_arrays(surface)
	var bits := [Mesh.ARRAY_FORMAT_VERTEX, Mesh.ARRAY_FORMAT_NORMAL, Mesh.ARRAY_FORMAT_TANGENT, Mesh.ARRAY_FORMAT_COLOR,
		Mesh.ARRAY_FORMAT_TEX_UV, Mesh.ARRAY_FORMAT_TEX_UV2]
	var format := 0
	for slot in bits.size():
		if arrays[slot] != null and not (arrays[slot] as Variant).is_empty():
			format |= bits[slot]
	if arrays[Mesh.ARRAY_INDEX] != null and not (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		format |= Mesh.ARRAY_FORMAT_INDEX
	return format


static func _with_lods(mesh: ArrayMesh) -> ArrayMesh:
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(0))
	importer.generate_lods(60.0, 60.0, [])
	return importer.get_mesh()
