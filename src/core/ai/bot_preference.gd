class_name BotPreference
extends RefCounted
## Imperfect warband judgment, not altered rules or combat dice. Stable for a
## figure/turn/choice, so previews and replay never consume a random roll.
const SHOT_POSITIONS:=32
## Independent enduring tendencies; no role, equipment or definition input.
static func trait_value(f: Figure,axis: String) -> float:
	if f.side<0:
		return 0.5
	var identity:=f.campaign_id if f.campaign_id>=0 else f.id
	return float(posmod(hash([identity,f.original_side,axis,"individual"]),1001))/1000.0

static func profile(f: Figure) -> Dictionary:
	return {"aggression":trait_value(f,"aggression"),"greed":trait_value(f,"greed"),"caution":trait_value(f,"caution"),"loyalty":trait_value(f,"loyalty"),"deliberation":trait_value(f,"deliberation"),"opportunism":trait_value(f,"opportunism")}

static func threat_appeal(f: Figure,t: Figure) -> float:
	if f.side<0:
		return 1.0
	return 1.0+(trait_value(f,"aggression")-0.5)*0.3*clampf(float(t.effective_fight())/5.0,0.0,1.0)+(trait_value(f,"greed")-0.5)*0.35*float(t.treasure_id>=0)

static func spell_appeal(f: Figure,id: String) -> float:
	if id in MagicTactics.ATTACKS:
		return 0.9+0.2*trait_value(f,"aggression")
	if id=="heal" or id in MagicTactics.BUFFS:
		return 0.9+0.2*trait_value(f,"loyalty")
	return 1.0

## A strongly aggressive figure may engage a visible nearby opponent instead
## of pursuing distant loot. Mandatory scenario moves and carriers exempt.
static func prefers_combat(s: GameState,f: Figure) -> bool:
	if f.side<0 or f.treasure_id>=0 or not (s.board.id in ["frozen_ruins","sunken_streets","worm_hunts","genie_in_the_bottle"]):
		return false
	if not s.treasures.any(func(t: TreasureToken) -> bool:return t.on_ground()):
		return false
	var urge:=trait_value(f,"aggression")-trait_value(f,"greed")-0.3*trait_value(f,"caution")+0.15*variation(s,f,0,"initiative")
	if urge<0.35:
		return false
	for other in s.figures:
		if other.in_play() and other.side!=f.side and other.ring_side==f.ring_side and Shooting.distance(f,other)<=5.0 and BotTargets.can_harm(f,other,f.melee) and IllusionRules.visible_to(s.figures,f,other) and LineOfSight.check_figures(s.board,f,other).clear:
			return true
	return false


static func variation(s: GameState,f: Figure,choice: int,context: String) -> float:
	if f.side<0:
		return 0.0
	return float(posmod(hash([s.turn,f.id,choice,context]),2001))/1000.0-1.0


static func appeal(s: GameState,f: Figure,choice: int,context: String) -> float:
	return 1.0+(0.12+0.2*(1.0-trait_value(f,"deliberation")))*variation(s,f,choice,context)


## Sample a finite number of reachable firing positions. The search need
## not exhaustively examine every half-inch cell to simulate a real player.
static func positions(s: GameState,f: Figure,nodes: Array) -> Array:
	var budget:=roundi(lerpf(20.0,float(SHOT_POSITIONS),trait_value(f,"deliberation")))
	if f.side<0 or nodes.size()<=budget:
		return nodes
	var selected: Array=[]
	var phase:=0.5+0.49*variation(s,f,0,"firing_positions")
	for i in budget:
		var index:=mini(nodes.size()-1,floori((i+phase)*float(nodes.size())/budget))
		selected.append(nodes[index])
	return selected


## Fixed work limits, never wall-clock cutoffs: replay and slow devices make
## the same decisions. More deliberate figures may search a little longer.
static func route_budget(f: Figure) -> int:
	return roundi(lerpf(240.0,480.0,trait_value(f,"deliberation")))

static func aerial_budget(f: Figure) -> int:
	return roundi(lerpf(2.0,4.0,trait_value(f,"deliberation")))


## Cheap ranking before the costly fine-grid search. Restrict deliberation
## to a handful of plausible objectives rather than optimizing every target.
static func objective_indices(f: Figure,scores: Array[float]) -> Array[int]:
	var indices: Array[int]=[]
	for i in scores.size():
		indices.append(i)
	var budget:=roundi(lerpf(3.0,5.0,trait_value(f,"deliberation")))
	if indices.size()<=budget:
		return indices
	indices.sort_custom(func(a: int,b: int) -> bool:return scores[a]<scores[b] or (is_equal_approx(scores[a],scores[b]) and a<b))
	return indices.slice(0,budget)


## Loyalty can draw a figure toward a threatened companion, particularly
## a vulnerable treasure carrier. This is a small preference, not a forced
## behavior or a role-based personality. Creatures retain core targeting.
static func ally_pressure(s: GameState,f: Figure,enemy: Figure) -> float:
	if f.side<0 or f.treasure_id>=0 or enemy==null or not enemy.in_play() or enemy.side==f.side or enemy.ring_side!=f.ring_side:
		return 0.0
	if not IllusionRules.visible_to(s.figures,f,enemy):
		return 0.0
	var pressure:=0.0
	for ally in s.figures:
		if ally==f or not ally.in_play() or ally.side!=f.side or ally.ring_side!=f.ring_side or Shooting.distance(f,ally)>7.0:
			continue
		if Shooting.distance(enemy,ally)>2.5:
			continue
		var value:=1.0+float(ally.treasure_id>=0)+0.5*float(ally.health*2<=ally.def.health)
		pressure=maxf(pressure,value)
	return pressure*trait_value(f,"loyalty")*(1.0-0.45*trait_value(f,"caution"))


static func charge_penalty(s: GameState,f: Figure,enemy: Figure) -> float:
	var base:=maxf(0.0,float(enemy.health)*0.25+2.0*variation(s,f,enemy.id,"charge"))
	if f.side<0:
		return base
	var rescue:=ally_pressure(s,f,enemy)
	var risk:=maxf(0.0,float(enemy.effective_fight()-f.effective_fight()))*trait_value(f,"caution")*(1.0 if f.health*2<=f.def.health else 0.35)
	return maxf(0.0,base+risk-rescue)


## Soft cooperation, not reservations: a loyal figure is less interested in
## loot a free companion is already well placed to collect. An ally on a
## different support is not assumed able to reach it. Threat estimates use
## only visible opponents and never authorize or forbid a move.
static func treasure_penalty(s: GameState,f: Figure,t: TreasureToken) -> float:
	if f.side<0:
		return 0.0
	var height:=TreasureRules.token_height(s,t)
	if is_nan(height):
		return 0.0
	var at:=Vector3(t.pos.x,height,t.pos.y)
	var distance:=BattleSpace.center(f).distance_to(at)
	var competition:=0.0
	var danger:=0.0
	for other in s.figures:
		if other==f or not other.in_play() or other.ring_side!=f.ring_side:
			continue
		var d:=BattleSpace.center(other).distance_to(at)
		if other.side==f.side:
			if other.treasure_id>=0 or other.activated or other.def.traits.has("animal") or other.magic_exhausted or Contact.in_combat(s.figures,other) or RuleHooks.any("cannot_carry_treasure",[s,other]):
				continue
			if not t.surface_id.is_empty() and other.surface_id!=t.surface_id:
				continue
			if d+2.0<distance and d<=MoveRules.allowance(other)+0.8:
				competition=maxf(competition,clampf((distance-d-2.0)*0.5,0.0,2.5))
		elif d<=2.5 and not other.spell_effects.has("plane_walk") and IllusionRules.visible_to(s.figures,f,other):
			danger=maxf(danger,2.0 if BotTargets.can_harm(f,other,f.melee) else 5.0)
	return competition*(0.35+0.65*trait_value(f,"loyalty"))+danger*trait_value(f,"caution")*(1.0-0.4*trait_value(f,"greed"))


## Activation initiative is a soft tactical preference, not a new rule.
## Keep the strong tendency to rescue carried loot and resolve contact,
## but do not give all ranged figures unconditional priority.
static func activation_score(s: GameState,f: Figure) -> float:
	var aggression:=trait_value(f,"aggression")
	var caution:=trait_value(f,"caution")
	var greed:=trait_value(f,"greed")
	var opportunism:=trait_value(f,"opportunism")
	var engaged:=Contact.in_combat(s.figures,f)
	var wounded:=f.health*2<=f.def.health
	var score:=2.0
	if f.treasure_id>=0 and not engaged:
		score+=6.0+2.0*greed+float(wounded)*caution
	elif engaged:
		score+=3.5+2.0*aggression+float(wounded)*caution
	elif f.ranged!=null and (not f.ranged.needs_reload or f.loaded):
		score+=0.9+opportunism
	# In urgent situations, an impatient individual may go first instead
	# of always waiting for the same role or roster position.
	score+=(0.5+1.4*opportunism)*variation(s,f,f.id,"activation_order")
	return score


## A caster can value their own survival differently from an equally
## equipped companion. The policy never spends the last two Health.
## Power remains preferred to Health, as in the original policy.
static func casting_health_budget(f: Figure) -> int:
	if f.side<0:
		return mini(2,maxi(0,f.health-2))
	var willingness:=roundi(lerpf(0.0,3.0,0.6*trait_value(f,"aggression")+0.4*(1.0-trait_value(f,"caution"))))
	if f.health*2<=f.def.health and trait_value(f,"caution")>=0.65:
		willingness=mini(willingness,1)
	return mini(willingness,maxi(0,f.health-2))


## Bounded multiplier for choosing recipients, not for spell effectiveness.
static func support_appeal(f: Figure,t: Figure) -> float:
	if f.side<0 or t.side!=f.side:
		return 1.0
	var loyalty:=trait_value(f,"loyalty")
	if t==f:
		return 0.85+0.35*trait_value(f,"caution")+0.20*(1.0-loyalty)
	return 0.75+0.50*loyalty+0.15*float(t.treasure_id>=0)*trait_value(f,"greed")


## Variation in potion use: a cautious model treats a substantial injury
## earlier; reckless ones may save the item for a more serious wound.
static func healing_threshold(f: Figure) -> int:
	return 3 if f.side<0 else roundi(lerpf(5.0,2.0,trait_value(f,"caution")))
