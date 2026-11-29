class_name CampaignOrders
extends RefCounted
## Stable roster preferences. Automation permission is never persisted.
const ORDERS: Array[String]=["manual","retrieve","extract","engage","escort","guard","cover"]


static func normalize(value: String) -> String:
	return value if ORDERS.has(value) else "manual"


static func record(data: Dictionary,s: GameState,side: int) -> void:
	var units: Dictionary={}
	for unit: Dictionary in data.get("units",[]):
		units[int(unit["id"])]=unit
	for f in s.figures:
		if f.original_side!=side or f.def.role!="soldier" or not units.has(f.campaign_id):
			continue
		units[f.campaign_id]["standing_order"]=normalize(f.standing_order)
