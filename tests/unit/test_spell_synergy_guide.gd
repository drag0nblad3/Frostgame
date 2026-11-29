extends TestCase


func test_synergy_only_shows_known_available_spells() -> void:
	var catalog: Dictionary=SpellReference.catalog()
	var hints:=SpellSynergy.suggestions("glow",["glow","bone_dart","heal"],catalog)
	check_eq(hints.size(),1)
	if not hints.is_empty():
		check(hints[0].contains("Bone Dart"))
	check(SpellSynergy.suggestions("glow",["glow"],catalog).is_empty())
	check(SpellSynergy.suggestions("glow",["bone_dart"],{}).is_empty())


func test_guide_search_matches_title_and_body() -> void:
	var page: Dictionary={"title":"Tactical controls","text":"Measure elevation with a ruler."}
	check(GuideNavigation.matches(page,"RULER tactical"))
	check(GuideNavigation.matches(page,""))
	check(not GuideNavigation.matches(page,"ruler treasure"))


func test_guide_context_and_title_lookup() -> void:
	check_eq(GuideNavigation.topic_for_mode("ruler"),"Tactical controls")
	check_eq(GuideNavigation.topic_for_mode("spell_glow"),"Casting and resistance")
	check_eq(GuideNavigation.topic_for_mode("context_collect"),"Treasure")
	var pages: Array[Dictionary]=[{"title":"Combat"},{"title":"Treasure"}]
	check_eq(GuideNavigation.find_title(pages,"treasure"),1)
	check_eq(GuideNavigation.find_title(pages,"missing"),-1)


func test_creation_cast_chance_matches_demon_exception() -> void:
	check_eq(SpellReference.chance("summon_demon",1,0),95)
	check_eq(SpellReference.chance("heal",10,0),55)
	check_eq(SpellReference.chance("heal",10,-2),45)
