class_name Doorway
extends RefCounted
const ID:="pd_doorway"
const WEIGHTS:=[3,2,3,2,3,2,3,2]


static func active(s: GameState) -> bool:
	return PerilousDarkHooks.active(s) and s.scenario_special==ID


static func setup(s: GameState) -> void:
	if active(s):
		s.random_encounters=false
		s.scenario_data["pd_gems"]=0
		s.scenario_data["pd_portal_open"]=false


static func points(s: GameState) -> Array[Vector2]:
	var out:=ExpeditionHazards.corners(s)
	out.append_array([Vector2(7,15),Vector2(23,15)])
	return out


static func start_turn(c: GameController) -> void:
	if not active(c.state) or c.state.scenario_data.get("pd_initial_wolves",false):
		return
	c.state.scenario_data["pd_initial_wolves"]=true
	var p:=points(c.state)
	for i in 2:
		ExpeditionSpawn.near(c,"wolf",p[c.dice.pick(p.size())])


static func investigate(c: GameController,f: Figure,t: TreasureToken) -> void:
	var s:=c.state
	var card:=ExpeditionClues.draw(c,"pd_doorway_clues",WEIGHTS)
	var result:="Treasure"
	if card>=0 and card<4:
		s.scenario_data["pd_gems"]=int(s.scenario_data["pd_gems"])+1
		result="Gemstone "+str(card+1)
		if int(s.scenario_data["pd_gems"])==4:
			s.scenario_data["pd_portal_open"]=true
			c.emit("expedition_portal_open",{"at":Vector2(15,0)})
	elif card==6:
		s.scenario_data["pd_catacomb_map"]=true
		result="Partial catacomb map"
	elif card==7:
		result="Werewolf ambush"
	ExpeditionClues.reveal(c,f,t,card in [4,5],result)
	if card==7:
		ExpeditionSpawn.near(c,"werewolf",f.pos,Contact.CONTACT)


static func encounter(roll: int) -> Array:
	if roll<=4:
		return [["wolf",roll-1]]
	if roll<=10:
		return [["werewolf",roll-5]]
	if roll<=16:
		return [["werewolf",roll-11],["wolf",roll-11]]
	if roll<=19:
		return [["werewolf",roll-17],["werewolf",22-roll]]
	return [["wolf",0],["wolf",1],["wolf",2],["wolf",3]]


static func end_turn(c: GameController) -> void:
	if not active(c.state) or c.state.over or c.state.side_figures(0).is_empty():
		return
	var p:=points(c.state)
	for entry: Array in encounter(c.dice.d20()):
		ExpeditionSpawn.near(c,str(entry[0]),p[int(entry[1])])


static func through_portal(s: GameState,at: Vector2) -> bool:
	return bool(s.scenario_data.get("pd_portal_open",false)) and at.y<=Figure.BASE_RADIUS+0.01 and absf(at.x-15.0)<=1.5


static func exit_allowed(s: GameState,at: Vector2) -> bool:
	if at.y<=Figure.BASE_RADIUS+0.01:
		return through_portal(s,at)
	return TreasureRules.edge_distance(s.board,at)<=Figure.BASE_RADIUS+0.01


static func no_slowdown(f: Figure) -> bool:
	return f.battle_ref!=null and active(f.battle_ref.get_ref() as GameState)


static func xp(c: GameController,side: int) -> int:
	var s:=c.state
	var result:=25*int(s.scenario_data.get("pd_gems",0))+(25 if s.scenario_data.get("pd_portal_open",false) else 0)
	for f in s.figures:
		if f.original_side==side and f.campaign_id>=0 and f.exited and through_portal(s,f.pos):
			result+=20
	return mini(300,result+PerilousDarkHooks.casting_xp(c,side))
