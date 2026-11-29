class_name BattlePresentation
extends RefCounted
## Presentation-only grouping and pacing policy. No rule or RNG access.
const ACTIONS := ["fight","shoot","spell_shot","cast_result"]
const CONSEQUENCES := ["damage","heal","out_of_action","spell_effect","shield_absorb","poison","magic_impact"]


static func beat(event: GameEvent) -> String:
	if event.type in ACTIONS:
		return "action"
	if event.type in CONSEQUENCES:
		return "consequence"
	if event.type in ["move","layered_move","push_back","force_combat"]:
		return "movement"
	return "context"


static func hold(event: GameEvent,next: GameEvent,notice: bool) -> float:
	if notice:
		return 1.3
	# Related aftermath stays readable without adding a full pause to every log line.
	if next!=null and beat(event)=="consequence" and beat(next)=="consequence":
		return 0.45
	return 0.8


## Only adjacent independent consequences can overlap. A second event on
## the same miniature, defeat, movement or a new roll is a strict barrier.
static func batch_size(queue: Array[GameEvent]) -> int:
	if queue.is_empty():
		return 0
	var seen := {}
	var count := 0
	for event in queue:
		var id := int(event.data.get("id",-1))
		if event.type not in ["damage","heal","magic_impact"] or id<0 or seen.has(id):
			break
		seen[id]=true
		count+=1
		if count>=4:
			break
	return maxi(1,count)


## Optional adaptive playback: emphasize consequential events, not travel or bookkeeping.
static func adaptive_speed(event: GameEvent,base: float) -> float:
	var factor:=1.0
	match event.type:
		"move","layered_move":
			factor=1.65 if not event.data.get("teleport",false) and not event.data.get("jump",false) and not event.data.get("leap",false) and str(event.data.get("visual_spell","")).is_empty() else 0.95
		"out_of_action","terrain_fall","creature_spawn","treasure_secured","genie_released","column_opened": factor=0.75
		"damage": factor=0.78 if int(event.data.get("amount",0))>=5 else 1.15
		"fight","shoot","spell_shot","cast_result","resistance_result": factor=0.9
		_: factor=1.2 if beat(event)=="context" else 1.0
	return base*factor
