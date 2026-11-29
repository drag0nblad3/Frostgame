class_name WarbandPresets
extends RefCounted
## Draft templates only. Never writes an active roster, campaign or battle.
const PATH:="user://frostgame_presets_v1.json"
const COUNT:=6


static func path() -> String:
	return WarbandSlots.path_for(PATH)


static func read(location: String="") -> Dictionary:
	if location.is_empty():
		location=path()
	if not FileAccess.file_exists(location):
		return {}
	var value: Variant=JSON.parse_string(FileAccess.get_file_as_string(location))
	if not value is Dictionary or int(value.get("version",0))!=1 or not value.get("presets") is Dictionary:
		return {}
	return value["presets"]


static func store(slot: int,name: String,draft: WarbandDraft,location: String="") -> bool:
	if slot<0 or slot>=COUNT or not draft.errors().is_empty():
		return false
	var label:=name.strip_edges()
	if label.is_empty() or label.length()>32 or label.contains("\n") or label.contains("\r"):
		return false
	if location.is_empty():
		location=path()
	var values:=read(location)
	values[str(slot)]={"name":label,"roster":draft.as_warband()}
	return WarbandSlots._write(location,{"version":1,"presets":values})


static func apply(slot: int,draft: WarbandDraft,location: String="") -> bool:
	var values:=read(location)
	var row: Dictionary=values.get(str(slot),{})
	var roster: Variant=row.get("roster",{})
	return roster is Dictionary and not roster.is_empty() and draft.restore_roster(roster)


static func description(row: Dictionary) -> String:
	var roster: Dictionary=row.get("roster",{})
	return "%s · %s · %d members · %d gc remaining"%[str(row.get("name","Preset")),str(roster.get("school","")).capitalize(),roster.get("figures",[]).size(),int(roster.get("gold",0))]
