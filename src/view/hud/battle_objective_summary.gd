class_name BattleObjectiveSummary
extends RefCounted
## Show secured and carried loot separately: only secured loot is banked.


static func side_score(s: GameState,side: int) -> String:
	var carried:=0
	for t in s.treasures:
		if t.carrier_id<0 or not t.unresolved():
			continue
		var carrier:=s.figure(t.carrier_id)
		if carrier!=null and carrier.in_play() and carrier.side==side:
			carried+=1
	return "%s: %d secured"%[s.side_names[side],s.secured_count(side)]+(" +%d carried"%carried if carried>0 else "")
