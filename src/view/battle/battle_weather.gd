class_name BattleWeather
extends RefCounted
## Cosmetic emitter parameters; nothing reads them from the rules engine.
## Single bounded emitter for every atmosphere, including indoor dust and ash.
static func profile(scenario: String,flakes: int) -> Dictionary:
	var result: Dictionary={"kind":"snow","count":flakes,"color":Color("dcefff"),"direction":Vector3(0.3,-1,0.08),"gravity":Vector3(0.1,-0.08,0),"velocity":Vector2(0.7,1.4),"height":8.5,"extent":2.5,"size":0.025,"lifetime":6.0,"gust":0.18}
	match scenario:
		"underground_library","living_museum","complex_temple":
			result.merge({"kind":"dust","count":24,"color":Color("e0c9a2"),"direction":Vector3(0.7,0.12,0.3),"gravity":Vector3(0,-0.015,0),"velocity":Vector2(0.15,0.4),"height":2.2,"extent":1.8,"size":0.018,"lifetime":8.0,"gust":0.08},true)
		"red_king_back_into_fire","red_king_investigations","red_king_herded":
			result.merge({"kind":"ash","count":48,"color":Color("e6b99a"),"direction":Vector3(0.45,0.55,0.2),"gravity":Vector3(0,0.03,0),"velocity":Vector2(0.35,0.8),"height":3.0,"extent":2.5,"size":0.022,"lifetime":7.0,"gust":0.22},true)
		"worm_hunts","the_keep","silent_tower":
			result.merge({"kind":"snow","direction":Vector3(0.8,-0.8,0.25),"velocity":Vector2(1.0,1.8),"gust":0.28},true)
		"red_king_mind","red_king_bridge","red_king_ringworld":
			result.merge({"kind":"motes","count":20,"color":Color("c7b8ef"),"direction":Vector3(0.3,0.1,0.6),"gravity":Vector3.ZERO,"velocity":Vector2(0.15,0.5),"height":2.5,"extent":2.2,"size":0.022,"lifetime":8.0,"gust":0.12},true)
	return result


static func drift(base: Vector3,gust: float,elapsed: float) -> Vector3:
	return (base+Vector3(sin(elapsed*0.37)*gust,0,cos(elapsed*0.23)*gust*0.5)).normalized()
