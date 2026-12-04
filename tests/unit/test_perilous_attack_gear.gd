extends TestCase


func test_helmet_replaces_weapon_modifiers() -> void:
	var a:=fig("knight",0,Vector2(4,4))
	var b:=fig("thug",1,Vector2(5,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([]))
	a.items.append({"gear":PerilousAttackGear.HELMET,"gear_info":PerilousRewards.catalog()[PerilousAttackGear.HELMET]})
	a.used_gear[PerilousAttackGear.HEADBUTT]=true
	check_eq(Melee.fight_mod(c.state.figures,a,b),mini(10,a.effective_fight()+2))
	check(WeaponActions.magic_attack(a,a.melee))
	check(MeleeWeaponChoice.options(a).is_empty())
	PerilousAttackGear.reset(a)
	check(not PerilousAttackGear.helmet(a))
	check(not MeleeWeaponChoice.options(a).is_empty())


func test_werewolf_upkeep_and_departure() -> void:
	var d: Dictionary={"gold":25,"units":[{"type":"werewolf","dead":false,"pd_hired_werewolf":true}]}
	var report: Array[String]=[]
	PerilousWerewolf.upkeep(d,report)
	check_eq(d["gold"],5)
	check(not d["units"][0].get("dismissed",false))
	PerilousWerewolf.upkeep(d,report)
	check(d["units"][0]["dismissed"])
	check_eq(d["gold"],5)


func test_blood_attack_is_magical_only_when_armed() -> void:
	var a:=fig("marksman",0,Vector2(4,4))
	a.items.append({"gear":PerilousAttackGear.CROSSBOW,"gear_info":PerilousRewards.catalog()[PerilousAttackGear.CROSSBOW]})
	check(not WeaponActions.magic_attack(a,a.ranged))
	a.used_gear[PerilousAttackGear.BLOOD]=true
	check(WeaponActions.magic_attack(a,a.ranged))
	PerilousAttackGear.reset(a)
	check(not WeaponActions.magic_attack(a,a.ranged))
