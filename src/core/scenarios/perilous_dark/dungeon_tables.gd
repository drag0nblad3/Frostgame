class_name DungeonTables
extends RefCounted
## Perilous Dark pp. 69–75. Room dimensions for the random dungeon use
## the suggested 2-inch corridors and 6/9/12-inch rooms.
const F:=Vector2i(0,1)
const R:=Vector2i(1,0)
const L:=Vector2i(-1,0)


static func straight(depth: int,exit: bool=true,width: int=2) -> Dictionary:
	return {"rects":[DungeonGeometry.local_rect(width,depth)],"exits":[[Vector2i(0,depth),F]] if exit else []}


static func turn(right: bool) -> Dictionary:
	var d:=1 if right else -1
	return {"rects":[Rect2i(-1,0,2,4),Rect2i(0 if right else -4,2,4,2)],"exits":[[Vector2i(4*d,3),R if right else L]]}


static func junction(left: bool,right: bool,forward: bool,wide: bool=false) -> Dictionary:
	var span:=6 if wide else 3
	var rects: Array[Rect2i]=[Rect2i(-1,0,2,6)]
	var exits: Array=[]
	if forward:
		exits.append([Vector2i(0,6),F])
	if left:
		rects.append(Rect2i(-span,4,span+1,2))
		exits.append([Vector2i(-span,5),L])
	if right:
		rects.append(Rect2i(0,4,span,2))
		exits.append([Vector2i(span,5),R])
	return {"rects":rects,"exits":exits}


static func chamber(size: int,direction: int) -> Dictionary:
	var spec:=straight(size,false,size)
	var rect: Rect2i=spec["rects"][0]
	if direction==0:
		spec["exits"]=[[Vector2i(0,size),F]]
	elif direction==1:
		spec["exits"]=[[Vector2i(rect.end.x,floori(size*0.5)),R]]
	elif direction==2:
		spec["exits"]=[[Vector2i(rect.position.x,floori(size*0.5)),L]]
	return spec


static func vault(card: int) -> Dictionary:
	match card:
		1: return junction(true,true,false)
		2: return junction(false,true,true,true)
		3,7: return chamber(6,0)
		4: return chamber(6,2)
		5: return chamber(6,1)
		6: return straight(8)
		8: return straight(8,false)
		9,10: return chamber(6,-1)
	return {}


static func deep(roll: int,random_direction: int=0) -> Dictionary:
	match roll:
		1,2,3,4: return straight(6)
		5: return turn(true)
		6: return turn(false)
		7: return junction(true,true,false)
		8: return junction(false,true,true)
		9: return junction(true,false,true)
		10: return junction(true,true,true)
		11,12: return straight(6,false)
		13: return chamber(6,1)
		14: return chamber(6,2)
		15: return chamber(6,0)
		16: return chamber(6,-1)
		17: return chamber(9,-1)
		18: return chamber(9,random_direction)
		19,20: return chamber(12,-1)
	return {}


static func vault_contents(card: int) -> Array:
	match card:
		1: return [["armoured_skeleton",4]]
		2: return [["ice_toad",2]]
		3: return [["snow_troll",1],["pd_gnoll_thug",4]]
		4: return [["pd_gnoll_man_at_arms",2]]
		5: return [[WrithingFumes.BALLISTA,2]]
		6: return [[HuntingGround.MATRIARCH,1]]
		7: return [["armoured_skeleton",2],[ReaversCrypt.WIGHT,2]]
		8: return [["snow_troll",1]]
		9: return [[ReaversCrypt.WIGHT,4]]
		10: return [[HuntingGround.MATRIARCH,1],["ice_spider",3]]
	return []


static func vault_encounter(roll: int) -> Array:
	match roll:
		1,2: return [[FireAndAsh.MAGMITE,2]]
		3,4: return [[TheWarrens.WORM,2]]
		5,6: return [[FireAndAsh.HELLCROW,2]]
		7,8: return [["pd_gnoll_man_at_arms",2]]
		9,10: return [["armoured_skeleton",3]]
		11,12: return [["ice_toad",1]]
		13,14: return [[WrithingFumes.BALLISTA,1]]
		15,16: return [["pd_gnoll_knight",1],["pd_gnoll_thug",1]]
		17: return [[ReaversCrypt.WIGHT,1]]
		18: return [[HuntingGround.MATRIARCH,1]]
		19: return [["snow_troll",1]]
		20: return [["pd_planar_lurker",1]]
	return []


static func deep_encounter(roll: int) -> Array:
	match roll:
		5: return [["zombie",4]]
		6: return [["ghoul",4]]
		7: return [["giant_rat",6]]
		8: return [[FireAndAsh.MAGMITE,4]]
		9: return [[TheWarrens.WORM,5]]
		10: return [["wraith",1]]
		11: return [[HuntingGround.MATRIARCH,1]]
		12: return [["werewolf",2]]
		13: return [["vampire",2],["zombie",3]]
		14: return [["ice_spider",5]]
		15: return [["snow_troll",2]]
		16: return [["white_gorilla",2]]
		17: return [["giant_worm",1]]
		18: return [[WrithingFumes.LARGE,4]]
		19: return [[WrithingFumes.BALLISTA,2]]
		20: return [["pd_planar_lurker",1]]
	return []


static func shuffle(dice: Dice,values: Array) -> Array:
	var result:=values.duplicate()
	for i in range(result.size()-1,0,-1):
		var j:=dice.pick(i+1)
		var prior: Variant=result[i]
		result[i]=result[j]
		result[j]=prior
	return result


static func vault_deck(dice: Dice) -> Array:
	var deck:=shuffle(dice,[1,2,3,4,5,6])
	deck.append_array(shuffle(dice,[7,8,9,10]))
	return deck
