class_name SpellSynergy
extends RefCounted
## Tactical suggestions, never automatic actions or guarantees of stacking.
## Each pair is grounded in implemented spell effects.
const PAIRS: Array[Array]=[
	["glow","elemental_bolt","Mark a visible target with Glow before attempting the opposed spell shot."],
	["glow","bone_dart","Glow improves the opposed shooting roll of Bone Dart."],
	["glow","poison_dart","Glow helps the attack connect; poison still requires Health damage."],
	["glow","elemental_ball","Mark a priority target before an area attack; friendly fire remains possible."],
	["fleet_feet","telekinesis","Bring treasure toward a faster collector and plan the return route."],
	["telekinesis","leap","Move eligible loot closer, then use Leap for positioning or extraction. Leap ends the target's activation."],
	["fleet_feet","shield","Give a treasure runner mobility and protection."],
	["invisibility","telekinesis","Conceal a collector while another caster moves loot closer. Casting or fighting may reveal the concealed figure."],
	["fog","fleet_feet","Screen an escape route with fog and move the carrier quickly."],
	["wall","mud","Block a direct route and make an alternative route expensive."],
	["slow","mud","Restrict actions and make crossing rough ground cost more movement."],
	["bones_of_the_earth","elemental_bolt","Pin an enemy while setting up a later shot. Sight and targeting restrictions still apply."],
	["curse","elemental_bolt","Lower the target's combat roll before an opposed shot."],
	["strength","heal","Support a frontline fighter with increased Fight and restore lost Health later."],
	["shield","heal","Protect an injured living ally and recover Health when eligible."],
	["enchant_weapon","elemental_hammer","Improve the same weapon's attack and potential damage; both effects must be active."],
	["wizard_eye","elemental_bolt","An eligible remote viewpoint can open new firing angles."],
	["write_scroll","heal","Prepare a Heal scroll in campaign aftermath for an emergency later."],
	["reveal_secret","telekinesis","Improve a future treasure reward choice and help retrieve eligible loot."]
]


static func suggestions(id: String,known: Array, catalog: Dictionary) -> Array[String]:
	var result: Array[String]=[]
	for pair in PAIRS:
		if id not in [pair[0],pair[1]]:
			continue
		var other: String=pair[1] if id==pair[0] else pair[0]
		if not known.has(other) or not catalog.has(other):
			continue
		var info: Dictionary=catalog[other]
		result.append("%s — %s"%[str(info.get("name",other.capitalize())),pair[2]])
	return result


static func append(parent: Node,id: String,known: Array,catalog: Dictionary) -> void:
	var hints:=suggestions(id,known,catalog)
	if hints.is_empty():
		return
	WorkshopUI.label(parent,"COMBINES WITH YOUR SPELLBOOK",18,WorkshopUI.GOLD)
	for hint in hints:
		WorkshopUI.label(parent,hint,22,WorkshopUI.MUTED)
