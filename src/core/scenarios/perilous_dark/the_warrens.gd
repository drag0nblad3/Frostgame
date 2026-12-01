class_name TheWarrens
extends RefCounted
const ID:="pd_warrens"
const WORM:="pd_manaworm"


static func active(s: GameState) -> bool:
	return PerilousDarkHooks.active(s) and s.scenario_special==ID


static func setup(s: GameState) -> void:
	if active(s):
		s.random_encounters=false
		s.scenario_data["pd_casts_this_turn"]=0


static func cast(c: GameController,success: bool) -> void:
	if active(c.state) and success:
		c.state.scenario_data["pd_casts_this_turn"]=int(c.state.scenario_data.get("pd_casts_this_turn",0))+1


static func in_quarter(s: GameState,f: Figure,q: int) -> bool:
	var mid:=s.board.size*0.5
	var right:=q%2==1
	var far:=q>=2
	var radius:=Figure.BASE_RADIUS
	return (f.pos.x+radius>=mid.x if right else f.pos.x-radius<=mid.x) and (f.pos.y+radius>=mid.y if far else f.pos.y-radius<=mid.y)


static func end_turn(c: GameController) -> void:
	var s:=c.state
	if not active(s) or s.over or s.side_figures(0).is_empty():
		return
	var q:=c.dice.pick(4)
	c.emit("expedition_debris",{"quarter":q})
	for f in s.figures.duplicate():
		if f.in_play() and in_quarter(s,f,q):
			ExpeditionHazards.attack(c,f,0,"falling_debris")
	var count:=1+int(s.scenario_data.get("pd_casts_this_turn",0))
	s.scenario_data["pd_casts_this_turn"]=0
	for i in count:
		ExpeditionHazards.spawn_corner(c,WORM)


static func exit_allowed(s: GameState,at: Vector2) -> bool:
	return minf(at.y,s.board.size.y-at.y)<=Figure.BASE_RADIUS+0.01


static func xp(c: GameController,side: int) -> int:
	var result:=20*(c.state.secured_count(side)+ExpeditionHazards.count(c.state,"white_gorilla",false))
	for f in c.state.figures:
		if f.original_side==side and f.campaign_id>=0 and f.exited and f.pos.y>=c.state.board.size.y-Figure.BASE_RADIUS-0.01:
			result+=15
	return mini(300,result+PerilousDarkHooks.casting_xp(c,side))
