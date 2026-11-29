extends TestCase


func test_cast_minimum_obeys_resources_and_special_rolls() -> void:
	var p: Dictionary={"id":"heal","raw":7,"total":7,"tn":12,"scroll":false}
	check_eq(SpellChoiceAssist.cast_minimum(p,0,10),5)
	check_eq(SpellChoiceAssist.cast_minimum(p,2,10),3)
	check_eq(SpellChoiceAssist.cast_minimum(p,0,4),-1)
	p["total"]=14
	check_eq(SpellChoiceAssist.cast_minimum(p,0,10),0)
	p["id"]="summon_demon"
	p["raw"]=1
	check_eq(SpellChoiceAssist.cast_minimum(p,0,20),-1)
	p["scroll"]=true
	check_eq(SpellChoiceAssist.cast_minimum(p,0,0),0)


func test_resistance_minimum_uses_actual_stat_roll() -> void:
	var p: Dictionary={"raw":7,"mod":2,"tn":14}
	check_eq(SpellChoiceAssist.resist_minimum(p,0,7),5)
	check_eq(SpellChoiceAssist.resist_minimum(p,2,7),3)
	check_eq(SpellChoiceAssist.resist_minimum(p,0,4),-1)
	p["raw"]=1
	check_eq(SpellChoiceAssist.resist_minimum(p,0,20),-1)
	p["raw"]=20
	check_eq(SpellChoiceAssist.resist_minimum(p,0,0),0)
