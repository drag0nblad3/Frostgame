class_name FloorViewFilter
extends RefCounted
## A view category is not a surface identity. Hundreds of derived climbing
## nodes share one filter while ordinary named floors remain selectable.
const CLIMBING := "climb:*"

static func matches(selected: String,id: String) -> bool:
	return selected.is_empty() or selected==id or (selected==CLIMBING and id.begins_with("climb:"))

## Only follow a changed active figure/support. A deliberate manual choice
## while reviewing the same activation is preserved.
static func follow_active(selected: String,previous_id: int,previous_surface: String,id: int,surface: String) -> String:
	if id>=0 and (id!=previous_id or surface!=previous_surface) and not matches(selected,surface):
		return ""
	return selected


static func has_climbing(layout: FloorLayout) -> bool:
	for s in layout.surfaces:
		if s.id.begins_with("climb:"):
			return true
	return false

static func valid(layout: FloorLayout,selected: String) -> bool:
	return selected.is_empty() or (selected==CLIMBING and has_climbing(layout)) or layout.index_of(selected)>=0
