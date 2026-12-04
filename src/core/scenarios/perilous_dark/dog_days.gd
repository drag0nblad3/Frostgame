class_name DogDays
extends RefCounted
## Perilous Dark pp. 28–29. Time crystals use stable objective-token IDs,
## while reserved reward tokens are never present on the battlefield.
const ID:="pd_dog_days"
const HOUND:="pd_chronohound"
const COUNT:=5


static func active(s: GameState) -> bool:
	return PerilousDarkHooks.active(s) and s.scenario_special==ID


static func setup(s: GameState) -> void:
	if not active(s):
		return
	s.random_encounters=false
	s.scenario_data["pd_crystals"]=[]
	s.scenario_data["pd_crystals_destroyed"]=0
	s.scenario_data["pd_dog_rewarded"]=false
	for token in s.treasures:
		token.central=false
		s.scenario_data["pd_crystals"].append(token.id)
	var rewards: Array[int]=[]
	for i in 2:
		var token:=TreasureToken.new(s.treasures.size(),Vector2(15,15))
		token.central=false
		token.lost=true
		ScenarioLoader.assign_token_support(s,token)
		s.treasures.append(token)
		rewards.append(token.id)
	s.scenario_data["pd_dog_rewards"]=rewards


static func crystal(s: GameState,token: TreasureToken) -> bool:
	return active(s) and token!=null and s.scenario_data.get("pd_crystals",[]).has(token.id)


static func remaining(s: GameState) -> int:
	var count:=0
	for token in s.treasures:
		if crystal(s,token) and token.on_ground():
			count+=1
	return count


static func reachable(c: GameController) -> Array[int]:
	var ids: Array[int]=[]
	var s:=c.state
	var f:=s.active()
	if not active(s) or f==null or f.side!=0 or not c.can_act() or Contact.in_combat(s.figures,f) or IllusionRules.phantom(f):
		return ids
	for token in s.treasures:
		if crystal(s,token) and token.on_ground() and TreasureRules.in_reach(s,f,token,Figure.BASE_RADIUS+TreasureRules.TOKEN_RADIUS+0.01):
			ids.append(token.id)
	return ids


static func smash(c: GameController,id: int) -> bool:
	if not reachable(c).has(id):
		return false
	var s:=c.state
	var f:=s.active()
	var token:=s.treasure(id)
	# An opposed combat against an object, not a new hostile figure that
	# could activate, intercept, provide support or become a spell target.
	var d:=FigureDef.new()
	d.id="pd_time_crystal"
	d.name="Time crystal"
	d.role="creature"
	d.fight=1
	d.armour=16
	d.health=1
	var natural:=s.creature_db.weapons["natural"] as WeaponDef
	d.weapons.append(natural)
	var opponent:=Figure.new(-1,d,-1,token.pos,natural)
	opponent.elevation=TreasureRules.token_height(s,token)
	opponent.surface_id=token.surface_id
	opponent.ring_side=f.ring_side
	c._spend(f)
	c._magic.illusions.reveal(f)
	var result:=Melee.resolve(c.dice,s.figures,f,opponent,s.critical_hits)
	var success:=int(result["b_dmg"])>0
	c.emit("expedition_crystal_attack",{"id":f.id,"treasure":id,"success":success,"a_roll":result["a_roll"],"b_roll":result["b_roll"],"a_dmg":result["a_dmg"],"b_dmg":result["b_dmg"]})
	if success:
		c._loot.lose(token)
		s.scenario_data["pd_crystals_destroyed"]=int(s.scenario_data.get("pd_crystals_destroyed",0))+1
	# Attribute damage to the acting figure for existing damage-event consumers.
	# The preceding crystal event records the actual source.
	if int(result["a_dmg"])>0:
		c._hurt(f,int(result["a_dmg"]),f)
	return true


static func command(c: GameController,key: String,args: Dictionary) -> Variant:
	if not key.begins_with("pd_smash_crystal_"):
		return null
	return smash(c,int(key.trim_prefix("pd_smash_crystal_")))


static func hounds(s: GameState) -> int:
	var count:=0
	for f in s.figures:
		if f.def.id==HOUND and f.in_play():
			count+=1
	return count


static func spawn_points(s: GameState) -> Array[Vector2]:
	return [s.board.size*0.5,Vector2(s.board.size.x-1,1),Vector2(1,s.board.size.y-1),s.board.size-Vector2.ONE]


static func end_turn(c: GameController) -> void:
	var s:=c.state
	if not active(s) or s.over or remaining(s)==0 or s.side_figures(0).is_empty():
		return
	var missing:=maxi(0,COUNT-hounds(s))
	var points:=spawn_points(s)
	for i in missing:
		var at:=points[c.dice.pick(points.size())]
		var spawned:=ExpeditionSpawn.near(c,HOUND,at)
		c.emit("expedition_spawn",{"type":HOUND,"at":at,"success":spawned!=null})


static func victory(c: GameController,standing: Array[int]) -> Variant:
	if not active(c.state):
		return null
	if standing.is_empty():
		return {"winner":-1}
	if remaining(c.state)>0 or hounds(c.state)>0:
		return {}
	if not c.state.scenario_data.get("pd_dog_rewarded",false):
		c.state.scenario_data["pd_dog_rewarded"]=true
		for id: int in c.state.scenario_data.get("pd_dog_rewards",[]):
			var token:=c.state.treasure(id)
			token.lost=false
			c._loot.secure(token,0)
	return {"winner":0}


static func xp(c: GameController,side: int) -> int:
	var result:=50*int(c.state.scenario_data.get("pd_crystals_destroyed",0))
	for f in c.state.figures:
		if f.original_side==side and f.campaign_id>=0 and f.in_play():
			result+=15
	return mini(300,result+PerilousDarkHooks.casting_xp(c,side))
