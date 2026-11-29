class_name TacticalStatus
extends RefCounted
## Compact presentation-only labels for the player's own figures.
## Waiting is precomputed once per settled battle refresh.


static func describe(s: GameState,f: Figure,owner: int,waiting: Array[Figure]) -> Dictionary:
	if f==null or not f.in_play() or f.side!=owner:
		return {}
	var tags:=PackedStringArray()
	var color:=Color("a9b7c2")
	if s.active_id==f.id:
		tags.append("%d ACT"%f.actions_left)
		color=Color("ffe1a0")
	elif waiting.has(f):
		tags.append("READY")
		color=Color("a8e6b8")
	elif f.activated:
		tags.append("DONE")
	else:
		tags.append("WAIT")
	if s.group.in_progress() and s.group.members.has(f.id):
		tags.append("I" if s.group.movement_pass() else "II")
	if f.wounded():
		tags.append("WOUNDED")
	if f.spell_effects.has("slow"):
		tags.append("SLOW")
	if f.petrified_skip or f.spell_effects.has("petrify"):
		tags.append("STONE")
	if f.spell_effects.has("bones_of_the_earth"):
		tags.append("BOUND")
	if f.spell_effects.has("blinding_light"):
		tags.append("BLIND")
	if f.ranged!=null and f.ranged.needs_reload and not f.loaded:
		tags.append("RELOAD")
	if f.elemental_shield>0:
		tags.append("WARD %d"%f.elemental_shield)
	return {"text":" · ".join(tags),"color":color}
