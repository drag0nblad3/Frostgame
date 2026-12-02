class_name WhitestarDiamond
extends RefCounted
## Replace a declared Will roll, never an already rolled failure.
const ITEM := "gear_pd_whitestar"


static func ready(f: Figure) -> bool:
	return ActiveGear.ready(f,ITEM)


static func use(c: GameController,f: Figure,tn: int,modifier: int) -> Variant:
	if not ready(f):
		return null
	var item:=PerilousGear.item(f,ITEM)
	if item.is_empty():
		return null
	f.items.erase(item)
	var raw:=16 if tn<0 else clampi(tn-mini(modifier,10),2,20)
	c.emit("gear_used",{"id":f.id,"gear":ITEM})
	return raw
