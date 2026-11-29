class_name MiniatureFactory
extends RefCounted
## Original low-poly tabletop miniatures. Purely visual, no collision bodies.

const IRON := Color(0.38, 0.44, 0.50)
const LEATHER := Color(0.30, 0.21, 0.17)
const BONE := Color(0.85, 0.82, 0.69)
const SKIN := Color(0.78, 0.61, 0.46)


## Match every input that can change the sculpture; custom loadouts safely miss.
static func baked_path(f: Figure,faction: Color,school_override: String="",detail_override: int=-1) -> String:
	var detail := GraphicsQuality.mode() if detail_override<0 else clampi(detail_override,0,2)
	var caster := f.def.role in ["wizard","apprentice"]
	var humanoid := caster or f.def.role=="soldier" or f.def.id=="vampire"
	var school := (school_override if not school_override.is_empty() else SchoolArt.of_figure(f)) if caster else ""
	var identity := WizardSculpt.identity(f) if humanoid else 0
	var signature := str([f.def.id,f.def.role,f.def.armour,f.def.shield,f.def.traits,
		f.melee.id if f.melee!=null else "",f.ranged.id if f.ranged!=null else "",
		faction,school,identity,detail])
	return BakedVisuals.DIR+"miniatures/%s_%d_%s.scn"%[f.def.id,detail,signature.sha256_text()]


static func create(f: Figure, faction: Color, school_override: String = "", detail_override: int = -1) -> Node3D:
	var baked := BakedVisuals.load_scene(baked_path(f,faction,school_override,detail_override))
	var model:=baked if baked!=null else create_procedural(f,faction,school_override,detail_override)
	VeteranDetails.decorate(model,f)
	return model


static func create_procedural(f: Figure, faction: Color, school_override: String = "", detail_override: int = -1) -> Node3D:
	var model := Node3D.new()
	model.set_meta("painted_miniature",true)
	model.set_meta("sculpt_detail",GraphicsQuality.mode() if detail_override<0 else clampi(detail_override,0,2))
	var color := faction
	if RedKingSculpt.create(model, f) or CreatureSculpt.create(model, f, faction) or MonsterSculpt.create(model, f):
		MiniatureDetails.decorate(model,f)
		MiniatureBatch.bake(model)
		return model
	if f.def.role in ["wizard", "apprentice"]:
		var school := school_override if not school_override.is_empty() else SchoolArt.of_figure(f)
		WizardSculpt.create(model,f,school,faction)
		weapon(model,f,school)
		MiniatureDetails.decorate(model,f)
		MiniatureBatch.bake(model)
		return model
	if f.def.role=="soldier" or f.def.id=="vampire":
		SoldierSculpt.create(model,f,faction)
		weapon(model,f)
		MiniatureDetails.decorate(model,f)
		MiniatureBatch.bake(model)
		return model
	if f.def.traits.has("construct"):
		GolemSculpt.create(model, f.def.id, faction)
	elif f.def.traits.has("animal"):
		animal(model, f.def.id)
	else:
		var cloth_color := faction
		var undead := f.def.traits.has("undead")
		var demon := f.def.traits.has("demon")
		var large := f.def.traits.has("large")
		var skin := BONE if undead else (Color(0.62, 0.24, 0.26) if demon else SKIN)
		var coat := Color(0.29, 0.38, 0.45) if undead else cloth_color.darkened(0.20)
		var metal := f.def.armour >= 11
		for x: float in [-0.13, 0.13]:
			CreatureSculpt.limb(model, Vector3(x * 0.86, 0.58, 0), Vector3(x * 1.14, 0.17, 0.035), 0.105, LEATHER, 0.81)
			sphere(model, Vector3(x * 1.14, 0.10, -0.06), Vector3(0.21, 0.19, 0.33), LEATHER.darkened(0.25))
		cylinder(model, Vector3(0, 0.57, 0), 0.22, 0.25, 0.55, coat).scale.z = 0.78
		sphere(model, Vector3(0, 0.93, 0), Vector3(0.53, 0.54, 0.37), IRON if metal else coat)
		box(model, Vector3(0, 0.72, -0.18), Vector3(0.50, 0.085, 0.09), LEATHER)
		for x: float in [-0.30, 0.30]:
			var pivot := MiniaturePose.arm(model, x > 0)
			var first := model.get_child_count()
			CreatureSculpt.limb(model, Vector3(x * 0.86, 1.12, 0), Vector3(x * 1.14, 0.94, 0.015), 0.105, IRON if metal else coat)
			CreatureSculpt.limb(model, Vector3(x * 1.14, 0.94, 0.015), Vector3(x * 1.20, 0.77, -0.09), 0.09, IRON if metal else coat)
			sphere(model, Vector3(x * 1.20, 0.75, -0.09), Vector3.ONE * 0.15, skin)
			MiniaturePose.attach(model, pivot, first)
		sphere(model, Vector3(0, 1.30, -0.015), Vector3(0.32, 0.38, 0.31), skin)
		if metal:
			sphere(model, Vector3(0, 1.36, 0.015), Vector3(0.38, 0.34, 0.35), IRON)
			box(model, Vector3(0, 1.31, -0.18), Vector3(0.28, 0.075, 0.07), Color(0.08, 0.12, 0.16))
		elif undead:
			for x: float in [-0.08, 0.08]:
				sphere(model, Vector3(x, 1.33, -0.16), Vector3.ONE * 0.07, Color(0.06, 0.10, 0.15))
		if demon:
			for x: float in [-0.14, 0.14]:
				cylinder(model, Vector3(x, 1.53, 0), 0.015, 0.08, 0.28, BONE.darkened(0.35))
		if not metal and not undead:
			for x: float in [-0.07, 0.07]:
				sphere(model, Vector3(x, 1.33, -0.155), Vector3(0.041, 0.037, 0.026), Color(0.13, 0.12, 0.12))
			sphere(model, Vector3(0, 1.28, -0.174), Vector3(0.066, 0.083, 0.081), skin.lightened(0.1))
		WarbandSculpt.decorate(model, f, faction)
		weapon(model, f)
		if large:
			model.scale = Vector3(1.23, 1.35, 1.23)
		if f.def.traits.has("ethereal"):
			model.position.y += 0.15
	MiniatureDetails.decorate(model,f)
	MiniatureBatch.bake(model)
	return model


static func weapon(model: Node3D, f: Figure, school: String = "") -> void:
	var id := f.melee.id if f.melee != null else ""
	var right := model.get_node_or_null("RightArm") as Node3D
	var left := model.get_node_or_null("LeftArm") as Node3D
	var first := model.get_child_count()
	match id:
		"staff":
			if f.def.role in ["wizard","apprentice"]:
				WizardFocus.staff(model,school)
			else:
				WeaponSculpt.staff(model)
		"hand_weapon", "two_handed", "dagger":
			var length := 1.1 if id == "two_handed" else (0.35 if id == "dagger" else 0.76)
			WeaponSculpt.sword(model, length, id == "two_handed")
	if right != null:
		MiniaturePose.attach(model, MiniaturePose.hand_parent(right), first)
	first = model.get_child_count()
	if f.ranged != null:
		if f.ranged.id == "bow":
			RangedSculpt.bow(model)
		elif f.ranged.id=="crossbow":
			RangedSculpt.crossbow(model)
	if f.def.shield:
		WeaponSculpt.shield(model, f.def.id in ["knight", "templar"])
	if left != null:
		MiniaturePose.attach(model, MiniaturePose.hand_parent(left), first)


static func construct(model: Node3D, faction: Color, size: float) -> void:
	for x: float in [-0.19, 0.19]:
		box(model, Vector3(x, 0.32, 0), Vector3(0.28, 0.60, 0.29), IRON.darkened(0.15))
		box(model, Vector3(x * 1.95, 0.85, 0), Vector3(0.27, 0.62, 0.33), IRON)
	box(model, Vector3(0, 0.89, 0), Vector3(0.61, 0.66, 0.39), IRON)
	box(model, Vector3(0, 1.40, 0), Vector3(0.36, 0.34, 0.32), IRON.lightened(0.15))
	box(model, Vector3(0, 1.41, -0.17), Vector3(0.26, 0.065, 0.035), faction.lightened(0.45))
	model.scale = Vector3.ONE * size


static func animal(model: Node3D, id: String) -> void:
	var fur := Color(0.55, 0.60, 0.65) if id in ["wolf", "snow_leopard", "ice_spider"] else LEATHER.lightened(0.20)
	var legs := 8 if id == "ice_spider" else 4
	sphere(model, Vector3(0, 0.49, 0.04), Vector3(0.55, 0.58, 0.79), fur)
	sphere(model, Vector3(0, 0.57, -0.40), Vector3(0.36, 0.38, 0.40), fur.lightened(0.1))
	for i in legs:
		var x := -0.23 if i % 2 == 0 else 0.23
		var z := -0.23 + floori(i / 2.0) * (0.15 if legs == 8 else 0.46)
		box(model, Vector3(x, 0.20, z), Vector3(0.13, 0.38, 0.16), fur.darkened(0.12))
	if id not in ["ice_spider", "ice_toad"]:
		for x: float in [-0.11, 0.11]:
			cylinder(model, Vector3(x, 0.80, -0.38), 0.015, 0.09, 0.24, fur)
	if id == "bear":
		model.scale = Vector3.ONE * 1.25


static func worm(model: Node3D) -> void:
	for i in 6:
		var p := Vector3(sin(i * 0.4) * 0.24, 0.24 + i * 0.20, cos(i * 0.4) * 0.24)
		sphere(model, p, Vector3.ONE * (0.62 - i * 0.035), Color(0.59, 0.39, 0.30).lightened(i * 0.025))
	sphere(model, Vector3(0.24, 1.38, -0.1), Vector3(0.32, 0.32, 0.32), Color(0.11, 0.09, 0.12))


static func mesh(model: Node3D, shape: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.position = pos
	node.material_override = BoardView._mat(color, 0.78)
	model.add_child(node)
	return node


static func box(model: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return mesh(model, shape, pos, color)


static func detail(model: Node3D) -> int:
	var at: Node=model
	while at!=null:
		if at.has_meta("sculpt_detail"):
			return int(at.get_meta("sculpt_detail"))
		at=at.get_parent()
	return 0


static func sphere(model: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = 0.5
	shape.height = 1.0
	var quality := detail(model) if maxf(size.x,maxf(size.y,size.z))>=0.13 else 0
	shape.radial_segments = [8,14,20][quality]
	shape.rings = [5,9,13][quality]
	var node := mesh(model, shape, pos, color)
	node.scale = size
	return node


static func cylinder(model: Node3D, pos: Vector3, top: float, bottom: float, height: float, color: Color) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	var quality := detail(model) if maxf(top,bottom)>=0.065 else 0
	shape.radial_segments = [10,16,22][quality]
	shape.rings=0
	return mesh(model, shape, pos, color)
