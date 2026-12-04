class_name ExpeditionGate
extends RefCounted
## Scenario-owned gate with plain-data state; both flat and layered exits
## consult the same authority. Position is the interior contact anchor.
static func configured(s: GameState) -> bool:
	return s.scenario_data.has("expedition_gate")


static func gate(s: GameState) -> Dictionary:
	return s.scenario_data.get("expedition_gate",{})


static func anchor(s: GameState) -> Vector2:
	var at: Array=gate(s).get("at",[0,0])
	return Vector2(float(at[0]),float(at[1]))


static func adjacent(s: GameState,f: Figure) -> bool:
	return f!=null and f.in_play() and absf(f.elevation-s.board.height_at(anchor(s)))<0.5 and f.pos.distance_to(anchor(s))<=float(gate(s).get("contact",1.5))


static func can_open(c: GameController) -> bool:
	var s:=c.state
	var f:=s.active()
	return configured(s) and not bool(gate(s).get("opened",false)) and f!=null and f.side>=0 and c.can_act() and not Contact.in_combat(s.figures,f) and not IllusionRules.phantom(f) and not f.spell_effects.has("plane_walk") and adjacent(s,f)


static func open(c: GameController) -> bool:
	if not can_open(c):
		return false
	var s:=c.state
	var f:=s.active()
	var bonus:=0
	for ally in s.figures:
		if ally!=f and ally.side==f.side and adjacent(s,ally) and not IllusionRules.phantom(ally) and not ally.spell_effects.has("plane_walk"):
			bonus+=2
	var raw:=c.dice.d20()
	var success:=StatRoll.succeeds(raw,f.effective_fight()+f.roll_penalty()+bonus,int(gate(s).get("tn",14)))
	c._spend(f)
	if success:
		s.scenario_data["expedition_gate"]["opened"]=true
	c.emit("expedition_gate_test",{"id":f.id,"side":f.side,"roll":raw,"bonus":bonus,"success":success})
	return true


static func exit_allowed(s: GameState,at: Vector2) -> Variant:
	if not configured(s):
		return null
	return bool(gate(s).get("opened",false)) and at.distance_to(anchor(s))<=float(gate(s).get("exit_radius",2.5)) and TreasureRules.edge_distance(s.board,at)<=Figure.BASE_RADIUS+0.01


static func command(c: GameController,key: String,_args: Dictionary) -> Variant:
	return open(c) if key=="expedition_open_gate" else null
