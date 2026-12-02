class_name PersistencePotion
extends RefCounted
## Development policy: automatically drink on lethal damage.
const ITEM := "gear_pd_persistence"
const UNTIL := "pd_persistence_until"
const SOURCE := "pd_persistence_source"


static func active(f: Figure) -> bool:
	return f.used_gear.has(UNTIL)


static func defer(c: GameController,f: Figure,by: Figure) -> bool:
	if active(f) or not ActiveGear.ready(f,ITEM):
		return false
	var item:=PerilousGear.item(f,ITEM)
	if item.is_empty():
		return false
	f.items.erase(item)
	f.used_gear[UNTIL]=c.state.turn+3
	f.used_gear[SOURCE]=by.id
	f.out_of_action=false
	f.health=0
	c.emit("gear_used",{"id":f.id,"gear":ITEM})
	return true


static func end_turn(c: GameController) -> void:
	for f in c.state.figures:
		if active(f) and int(f.used_gear[UNTIL])<=c.state.turn:
			_finish(c,f)
			c.state.scenario_data["pd_persistence_expired_turn"]=c.state.turn


static func victory_after_turn(s: GameState) -> bool:
	return int(s.scenario_data.get("pd_persistence_expired_turn",-1))==s.turn


static func finish_battle(c: GameController) -> void:
	for f in c.state.figures:
		if active(f):
			_finish(c,f)


static func _finish(c: GameController,f: Figure) -> void:
	var by:=c.state.figure(int(f.used_gear.get(SOURCE,f.id)))
	clear(f)
	if f.out_of_action:
		return
	f.health=0
	f.out_of_action=true
	f.actions_left=0
	ControllerCombat.record_defeat(c,f,by if by!=null else f)


static func clear(f: Figure) -> void:
	f.used_gear.erase(UNTIL)
	f.used_gear.erase(SOURCE)
