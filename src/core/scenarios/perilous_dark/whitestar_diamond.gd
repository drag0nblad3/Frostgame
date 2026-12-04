class_name WhitestarDiamond
extends RefCounted
## Replace a declared Will roll, never an already rolled failure.
const ITEM := "gear_pd_whitestar"
const ARMED := "pd_whitestar_armed"


static func ready(f: Figure) -> bool:
	return ActiveGear.ready(f,ITEM)


static func use(c: GameController,f: Figure,tn: int,modifier: int) -> Variant:
	if not ready(f):
		return null
	var item:=PerilousGear.item(f,ITEM)
	if item.is_empty():
		return null
	f.items.erase(item)
	f.used_gear.erase(ARMED)
	var raw:=16 if tn<0 else clampi(tn-mini(modifier,10),2,20)
	c.emit("gear_used",{"id":f.id,"gear":ITEM})
	return raw


## Synchronous hazards cannot suspend their callers. An explicit standing
## declaration may authorize the next Will roll; ordinary resistance still
## offers a reaction if the player has not armed the diamond.
static func preauthorized(c: GameController,f: Figure,tn: int,modifier: int) -> Variant:
	if not ready(f):
		return null
	if c.state.human_controls(f.side):
		if not f.used_gear.get(ARMED,false):
			return null
	elif tn<18 or tn-mini(modifier,10)<14:
		return null
	return use(c,f,tn,modifier)


static func choice(c: GameController) -> String:
	var f:=c.state.active()
	if f==null or not f.in_play() or not c.state.human_controls(f.side) or not ready(f) or c.awaiting_reaction() or not c.state.pending_cast.is_empty():
		return ""
	return "pd_whitestar_disarm" if f.used_gear.get(ARMED,false) else "pd_whitestar_arm"


static func command(c: GameController,key: String,_args: Dictionary) -> Variant:
	if key not in ["pd_whitestar_arm","pd_whitestar_disarm"]:
		return null
	if key!=choice(c):
		return false
	var f:=c.state.active()
	if key=="pd_whitestar_arm":
		f.used_gear[ARMED]=true
	else:
		f.used_gear.erase(ARMED)
	c.emit("gear_policy",{"id":f.id,"gear":ITEM,"armed":f.used_gear.get(ARMED,false)})
	return true
