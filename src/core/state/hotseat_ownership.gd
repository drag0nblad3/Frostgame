class_name HotseatOwnership
extends RefCounted
## Determine the player who must receive the device before input resumes.
## Does not change state, roll dice, or authorize actions.


static func figure_side(s: GameState,id: int) -> int:
	var f:=s.figure(id)
	return f.side if f!=null and s.human_controls(f.side) else -1


static func owner(c: GameController) -> int:
	var s:=c.state
	if not s.local_hotseat or s.over:
		return -1
	var core:=CoreScenarioChoice.pending(c)
	if not core.is_empty():
		return int(core["owner"])
	var weapon:=MeleeWeaponChoice.pending(c)
	if not weapon.is_empty():
		return figure_side(s,int(weapon["owner"]))
	var catch_offer:=Spellcatcher.pending(c)
	if not catch_offer.is_empty():
		return figure_side(s,int(catch_offer["owner"]))
	if s.pending_initiative:
		return int(s.scenario_data.get("hotseat_telescope_owner",-1))
	if not s.pending_combat.is_empty():
		return figure_side(s,int(s.pending_combat.get("absorb_target",s.pending_combat.get("roller",-1))))
	if not s.pending_resistance.is_empty():
		return figure_side(s,int(s.pending_resistance["id"]))
	if not s.pending_intercept.is_empty():
		var guard: Figure=s.pending_intercept["choice"]["guard"]
		return guard.side if s.human_controls(guard.side) else -1
	if not s.pending_cast.is_empty():
		return figure_side(s,int(s.pending_cast.get("caster",-1)))
	if s.push_winner>=0:
		return figure_side(s,s.push_winner)
	var active:=s.active()
	if active!=null:
		return figure_side(s,active.id)
	return s.current_side() if s.human_controls(s.current_side()) else -1
