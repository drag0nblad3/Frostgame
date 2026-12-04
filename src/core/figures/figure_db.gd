class_name FigureDb
extends RefCounted
## Weapons and figure stat lines loaded from data/.

const FIGURES := "res://data/figures.json"
const WEAPONS := "res://data/weapons.json"

var weapons := {}
var figures := {}
var content_profile := ContentProfile.new()


static func load_files(fig_path: String = FIGURES, weapon_path: String = WEAPONS,profile: ContentProfile=null) -> FigureDb:
	var db := FigureDb.new()
	if profile!=null:
		db.content_profile=profile
	var wd: Dictionary = JsonFile.read(weapon_path)
	for key: String in wd:
		if not key.begins_with("_"):
			db.weapons[key] = WeaponDef.from_dict(key, wd[key])
	var fd: Dictionary = JsonFile.read(fig_path)
	if fig_path==FIGURES:
		_add_optional_figures(fd,db.content_profile)
	for key: String in fd:
		if not key.begins_with("_"):
			db.figures[key] = FigureDef.from_dict(key, fd[key], db.weapons)
	return db


## One canonical definition can serve multiple independently enabled books.
## Only load catalogs that can supply a currently authorized missing figure.
static func _add_optional_figures(fd: Dictionary,profile: ContentProfile) -> void:
	var wanted := {}
	for pack_id: String in profile.enabled:
		var pack: Dictionary=profile.packs.get(pack_id,{})
		if not profile.packs.has(pack_id) or not ContentProfile.playable(pack):
			continue
		for id: String in pack.get("content",{}).get("figures",[]):
			if not fd.has(id):
				wanted[id]=true
	var catalog_ids := profile.packs.keys()
	catalog_ids.sort()
	for pack_id: String in catalog_ids:
		if wanted.is_empty():
			break
		var pack: Dictionary=profile.packs[pack_id]
		var path := str(pack.get("catalogs",{}).get("figures",""))
		if path.is_empty():
			continue
		var candidates: Array[String]=[]
		for id: String in pack.get("content",{}).get("figures",[]):
			if wanted.has(id):
				candidates.append(id)
		if candidates.is_empty():
			continue
		var optional: Dictionary=JsonFile.read(path)
		for id: String in candidates:
			if optional.has(id):
				fd[id]=optional[id]
				wanted.erase(id)


func get_def(id: String) -> FigureDef:
	if not figures.has(id):
		push_error("FigureDb: unknown figure " + id)
		return null
	return figures[id]


func unarmed() -> WeaponDef:
	return weapons["unarmed"]


func available(id: String) -> bool:
	if not figures.has(id) or not content_profile.allows("figures",id):
		return false
	for weapon in get_def(id).weapons:
		if not content_profile.allows("weapons",weapon.id):
			return false
	return true
