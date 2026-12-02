class_name RatFlute
extends RefCounted
const ITEM := "gear_pd_rat_flute"
const SKIP := "pd_rat_skip"
const CALM := "pd_rat_calm_turn"


static func can_play(c: GameController) -> bool:
	var f:=c.state.active()
	return c.can_act() and f!=null and ActiveGear.has(f,ITEM) and not MagicEquipment.suppressed(f) and not Contact.in_combat(c.state.figures,f)


static func command(c: GameController,key: String,_args: Dictionary) -> Variant:
	if key!="pd_rat_flute":
		return null
	if not can_play(c):
		return false
	var f:=c.state.active()
	c._spend(f)
	c.emit("gear_used",{"id":f.id,"gear":ITEM})
	for rat in c.state.figures:
		if rat.def.id!="giant_rat" or not rat.in_play() or rat.ring_side!=f.ring_side or not IllusionRules.visible_to(c.state.figures,f,rat) or not LineOfSight.check_figures(c.state.board,f,rat).clear:
			continue
		var raw:=c.dice.d20()
		var success:=StatRoll.succeeds(raw,rat.effective_will()+rat.roll_penalty(),16)
		c.emit("creature_test",{"id":rat.id,"trait":"rat_flute","roll":raw,"tn":16,"success":success})
		if raw==20:
			# Immediate extra activation needs a resumable interrupt, not a normal phase advance.
			c.emit("expedition_rule_pending",{"id":rat.id,"rule":"rat_flute_enrage","target":f.id})
		elif not success:
			rat.used_gear[SKIP]=true
			rat.used_gear[CALM]=c.state.turn
	return true


static func skips(f: Figure) -> bool:
	return f!=null and f.used_gear.get(SKIP,false)


static func finish_activation(f: Figure) -> void:
	f.used_gear.erase(SKIP)


static func movement_exempt(_mover: Figure,other: Figure) -> bool:
	if other==null or other.def.id!="giant_rat" or other.battle_ref==null:
		return false
	var s:=other.battle_ref.get_ref() as GameState
	return s!=null and int(other.used_gear.get(CALM,-1))==s.turn
