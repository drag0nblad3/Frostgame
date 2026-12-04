class_name ExpeditionHazards
extends RefCounted
## Environmental attacks have no attacker figure, no cover or movement
## modifier, and use the ordinary opposed roll and damage formula.
static func attack(c: GameController,t: Figure,power: int,reason: String) -> void:
	if not t.in_play():
		return
	var a:=c.dice.d20()
	var d:=c.dice.d20()
	var total:=a+power
	var defence:=d+mini(10,t.effective_fight())+t.roll_penalty()+t.shooting_defence_penalty()
	var won:=total>defence
	if c.state.critical_hits:
		won=d!=20 and (a==20 or won)
	var damage:=Damage.amount(total,0,t.effective_armour(),a,c.state.critical_hits and not t.def.traits.has("immune_critical")) if won else 0
	c.emit("expedition_hazard",{"id":t.id,"reason":reason,"attack":total,"defence":defence,"damage":damage})
	c._hurt(t,damage,t)


static func corners(s: GameState) -> Array[Vector2]:
	return [Vector2.ONE,Vector2(s.board.size.x-1,1),Vector2(1,s.board.size.y-1),s.board.size-Vector2.ONE]


static func spawn_corner(c: GameController,id: String) -> Figure:
	var markers:=corners(c.state)
	return ExpeditionSpawn.near(c,id,markers[c.dice.pick(markers.size())])


static func count(s: GameState,id: String,alive: bool=true) -> int:
	var result:=0
	for f in s.figures:
		if f.def.id==id and (f.in_play() if alive else f.out_of_action):
			result+=1
	return result


static func reserve_rewards(s: GameState,key: String,count_tokens: int) -> void:
	var ids: Array[int]=[]
	for i in count_tokens:
		var token:=TreasureToken.new(s.treasures.size(),s.board.size*0.5)
		token.central=false
		token.lost=true
		ScenarioLoader.assign_token_support(s,token)
		s.treasures.append(token)
		ids.append(token.id)
	s.scenario_data[key]=ids


static func secure_rewards(c: GameController,key: String,side: int=0) -> void:
	for id: int in c.state.scenario_data.get(key,[]):
		var token:=c.state.treasure(id)
		if token.secured_by<0:
			token.lost=false
			c._loot.secure(token,side)
