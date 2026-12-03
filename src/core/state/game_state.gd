class_name GameState
extends RefCounted
## Everything about a game in progress. Only GameController changes it.

const MAX_TURNS := 12

var board: Board
var figures: Array[Figure] = []
var side_names: Array[String] = []
## Optional declared school for presentation; empty for old checkpoints or generic warbands.
var side_schools := {}
var wounded_rules := false
var turn := 0
var phase := Phase.WIZARD
var early := EarlyPhase.new()
var group := GroupActivation.new()
var pending_gutter := -1
var push_winner := -1
var push_loser := -1
var push_tie := false
var push_tie_second := false
var forced_combat := false
# -2 means no human reaction owner (headless / watch).
var reaction_side := -2
## Opt-in local multiplayer ownership; disabled by default and in old saves.
var local_hotseat := false
var pending_intercept := {}
var random_encounters := false
var museum := false
var scenario_special := ""
var worm_spawned := false
var well_drinkers := {}
var discovered_huts := {}
var disc_travellers := {}
var lamp_token := -1
var genie_id := -1
var genie_kills := 0
var tower_visitors := {}
var column_fighters := {}
var reinforcement_points: Array[Vector2] = []
var creature_db: FigureDb
var spellbooks := {}
var spell_catalog := {}
var content_profile := ContentProfile.new()
## Scenario-specific plain data (including shuffled decks and ongoing events).
var scenario_data: Dictionary = {}
var pending_cast := {}
var pending_resistance := {}
var pending_combat := {}
var storm_penalty := 0
var words: Array[Dictionary] = []
var fast_acts := {}
var pack_queue: Array[int] = []
var pack_leader := -1
var pack_target := -1
var pack_heading := Vector2.ZERO
## Sides in initiative order this turn, and whose go it is within the phase.
var telescope_ready := {}
var pending_initiative := false
var order: Array[int] = []
var order_index := 0
var active_id := -1
var winner := -1
var over := false
## Optional rule, disabled by default (Second Edition p. 55).
var critical_hits := false
var treasures: Array[TreasureToken] = []


func treasure(id: int) -> TreasureToken:
	for token in treasures:
		if token.id == id:
			return token
	return null


func secured_count(side: int) -> int:
	var count := 0
	for token in treasures:
		if token.secured_by == side:
			count += 1
	return count


func side_count() -> int:
	return side_names.size()


func current_side() -> int:
	if RatFlute.interrupting(self):
		return -1
	if phase == Phase.CREATURE:
		return -1
	if order.is_empty():
		return -1
	return order[order_index]


func figure(id: int) -> Figure:
	# Remembered slots are checked against the live array, so adds and removals stay safe.
	var slot: int = _figure_slots.get(id, -1)
	if slot >= 0 and slot < figures.size() and figures[slot].id == id:
		return figures[slot]
	for i in figures.size():
		if figures[i].id == id:
			_figure_slots[id] = i
			return figures[i]
	return null


var _figure_slots := {}


func active() -> Figure:
	return figure(active_id)


func side_figures(side: int) -> Array[Figure]:
	var out: Array[Figure] = []
	for f in figures:
		if f.side == side and f.in_play():
			out.append(f)
	return out


## Figures of `side` still waiting to activate in the current phase.
func waiting(side: int) -> Array[Figure]:
	if phase == Phase.CREATURE:
		var creatures: Array[Figure] = []
		for id in pack_queue:
			var member := figure(id)
			if member != null and member.in_play() and member.side < 0 and not member.activated and not RuleHooks.any("creature_phase_excluded",[self,member]):
				creatures.append(member)
				return creatures
		for f in side_figures(-1):
			if not f.activated and not RedKingMadMan.is_ryce(f) and not RedKingTethers.pylon(f) and not RuleHooks.any("creature_phase_excluded",[self,f]):
				creatures.append(f)
		if RedKingMind.active(self):
			var wizard := RedKingMind.wizard(self)
			if wizard!=null:
				creatures.sort_custom(func(a: Figure,b: Figure) -> bool:
					var da := a.pos.distance_squared_to(wizard.pos)
					var db := b.pos.distance_squared_to(wizard.pos)
					return da<db or (is_equal_approx(da,db) and a.id<b.id))
		else:
			creatures.sort_custom(func(a: Figure, b: Figure) -> bool: return a.health > b.health or (a.health == b.health and a.id < b.id))
		if creatures.size() > 1:
			creatures.resize(1)
		return creatures
	if RedKingVeil.active(self) and side==1:
		return RedKingVeil.waiting(self)
	if group.in_progress() and group.side == side:
		return group.waiting(self)
	var out: Array[Figure] = []
	if phase in [Phase.WIZARD, Phase.APPRENTICE]:
		out.assign(early.waiting(self, side))
	else:
		for f in side_figures(side):
			if not f.activated and Phase.of_figure(f) == phase and not is_fast(f):
				out.append(f)
	for f in side_figures(side):
		if f.spell_effects.has("time_walk") and f.walk_phases.has(phase):
			out.append(f)
	if out.is_empty():
		for id: int in fast_acts.get(side, []):
			var f := figure(id)
			if f != null and f.in_play() and not f.activated:
				out.append(f)
	return out


func is_fast(f: Figure) -> bool:
	for ids: Array in fast_acts.values():
		if ids.has(f.id):
			return true
	return false


func queue_fast(f: Figure, side: int) -> void:
	if not fast_acts.has(side):
		fast_acts[side] = []
	fast_acts[side].append(f.id)


## A side can own a human decision even when it is not the active side.
func human_controls(side: int) -> bool:
	return side>=0 and (side==reaction_side or (local_hotseat and side<side_count()))
