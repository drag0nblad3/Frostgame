class_name ExpeditionClues
extends RefCounted
## Weighted sampling without replacement is equivalent to rerolling used
## table entries, without unbounded repeated rolls. State is checkpoint data.
static func draw(c: GameController,key: String,weights: Array) -> int:
	var used: Array=c.state.scenario_data.get(key,[])
	var total:=0
	for i in weights.size():
		if not used.has(i):
			total+=int(weights[i])
	if total<=0:
		return -1
	var roll:=c.dice.pick(total)
	for i in weights.size():
		if used.has(i):
			continue
		roll-=int(weights[i])
		if roll<0:
			used.append(i)
			c.state.scenario_data[key]=used
			return i
	return -1


static func active(s: GameState) -> bool:
	return Doorway.active(s) or FireAndAsh.active(s) or DungeonExpedition.active(s)


static func can_investigate(c: GameController,t: TreasureToken) -> bool:
	var f:=c.state.active()
	return active(c.state) and f!=null and f.side==0 and t!=null and t.investigation and t.on_ground() and not ExpeditionPotions.known(c.state,t) and c.can_act() and not Contact.in_combat(c.state.figures,f) and not IllusionRules.phantom(f) and TreasureRules.in_reach(c.state,f,t,Figure.BASE_RADIUS+TreasureRules.TOKEN_RADIUS+0.01)


static func choices(c: GameController) -> Array[String]:
	var out: Array[String]=[]
	if not active(c.state):
		return out
	for token in c.state.treasures:
		if can_investigate(c,token):
			out.append("pd_clue_"+str(token.id))
	return out


static func create(c: GameController,at: Vector2) -> TreasureToken:
	var token:=TreasureToken.new(c.state.treasures.size(),at)
	token.central=false
	token.investigation=true
	ScenarioLoader.assign_token_support(c.state,token)
	c.state.treasures.append(token)
	c.emit("expedition_new_treasure",{"treasure":token.id})
	return token


static func reveal(c: GameController,f: Figure,t: TreasureToken,loot: bool,result: String) -> void:
	t.investigation=false
	t.lost=not loot
	c.emit("expedition_clue",{"id":f.id,"treasure":t.id,"loot":loot,"result":result})
	if loot:
		c._loot.claim_free(f,t)


static func command(c: GameController,key: String,_args: Dictionary) -> Variant:
	if not key.begins_with("pd_clue_"):
		return null
	var t:=c.state.treasure(int(key.trim_prefix("pd_clue_")))
	if not can_investigate(c,t):
		return false
	var f:=c.state.active()
	c._spend(f)
	if Doorway.active(c.state):
		Doorway.investigate(c,f,t)
	elif FireAndAsh.active(c.state):
		FireAndAsh.investigate(c,f,t)
	else:
		ExpeditionPotions.reveal(c,f,t,ExpeditionPotions.roll(c.dice))
	return true
