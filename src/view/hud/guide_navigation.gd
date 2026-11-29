class_name GuideNavigation
extends RefCounted
## Pure reference navigation; exact topics and filtered text search.
static func topic_for_mode(mode: String) -> String:
	if mode in ["select","group_select","group_draft"]:
		return "Turns"
	if mode in ["move","jump","drop_down","ruler","move_shortcuts","followup_menu","orders_menu"]:
		return "Tactical controls"
	if mode in ["fight","fight_hand","shoot","context_attack","push","push_self","push_enemy","ammo_shot","wraith_shot"]:
		return "Combat"
	if mode in ["collect","exit","context_collect","drop"]:
		return "Treasure"
	if mode in ["spell_menu","empower","resist"] or mode.begins_with("spell_"):
		return "Casting and resistance"
	return ""


static func matches(page: Dictionary,query: String) -> bool:
	var haystack:=(str(page.get("title",""))+" "+str(page.get("text",""))).to_lower()
	for word in query.to_lower().strip_edges().split(" ",false):
		if not haystack.contains(word):
			return false
	return true


static func find_title(pages: Array[Dictionary],title: String) -> int:
	for i in pages.size():
		if str(pages[i].get("title","")).nocasecmp_to(title)==0:
			return i
	return -1
