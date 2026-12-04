extends TestCase


func test_reward_table_and_exchanges() -> void:
	var d: Dictionary={"expansions":["perilous_dark"],"loot":[],"last_report":[],"pending_treasure":[{"pd_exchange":true,"pd_scenario":IshersWeaponShop.ID},{"pd_exchange":true,"pd_scenario":IshersWeaponShop.ID},{"pd_exchange":true,"pd_scenario":IshersWeaponShop.ID}]}
	check_eq(PerilousRewards.TABLE.size(),20)
	for info in PerilousRewards.catalog().values():
		check_eq(info["buy"],0)
	check(PerilousRewards.exchange(d,"gear_pd_wounding_healing",LoadedDice.new([])))
	check(not PerilousRewards.exchange(d,"gear_pd_wounding_healing",LoadedDice.new([])))
	check(PerilousRewards.exchange(d,"gear_pd_vampiric_crossbow",LoadedDice.new([])))
	check(PerilousRewards.exchange(d,"random",LoadedDice.new([2,15,20])))
	check_eq(d["loot"][2]["gear"],"gear_pd_bane_two_handed")
	check_eq(d["loot"][2]["bane_target"],"werewolf")
	check(d["pending_treasure"].is_empty())


func test_arms_choice_once_and_sword_refill() -> void:
	var d: Dictionary={"expansions":["perilous_dark"],"loot":[],"last_report":[],"pending_treasure":[{"pd_exchange":true,"pd_scenario":DogDays.ID},{"pd_exchange":true,"pd_scenario":DogDays.ID}]}
	check(PerilousRewards.exchange(d,MagicEquipment.ARM_TABLE[0],LoadedDice.new([])))
	check(not PerilousRewards.exchange(d,MagicEquipment.ARM_TABLE[1],LoadedDice.new([])))
	d["loot"].append({"gear":PerilousGear.SWORD,"healing_loaded":false})
	d["loot"].append({"potion":"healing"})
	check(PerilousRewards.refill_sword(d,1,2))
	check_eq(d["loot"].size(),2)
	check(d["loot"][1]["healing_loaded"])


func test_plinth_recharge_and_destroy() -> void:
	var d: Dictionary={"loot":[{"gear":PerilousRewards.PLINTH,"owner":-1},{"gear":PerilousRewards.MINDSTONE,"owner":-1,"power_left":0}]}
	var report: Array[String]=[]
	PerilousRewards.recharge(d,LoadedDice.new([11]),report)
	check_eq(d["loot"][1]["power_left"],1)
	PerilousRewards.recharge(d,LoadedDice.new([1]),report)
	check_eq(d["loot"].size(),1)


func test_bane_damage_and_serpent() -> void:
	var a:=fig("thug",0,Vector2(4,4))
	var b:=fig("werewolf",-1,Vector2(5,4))
	var c:=make_game(make_board(),[a,b],LoadedDice.new([20]))
	a.items.append({"gear":"gear_pd_bane_hand","gear_info":PerilousRewards.catalog()["gear_pd_bane_hand"],"bane_target":"werewolf"})
	check_eq(PerilousGear.bane_damage(a,b,5),10)
	a.items.append({"gear":"gear_pd_serpent_circlet","gear_info":PerilousRewards.catalog()["gear_pd_serpent_circlet"]})
	c.poison(a)
	check(not a.poisoned)


func test_disabled_pack_cannot_grant_or_exchange_rewards() -> void:
	for ids in [[],["red_king"]]:
		var d: Dictionary={"expansions":ids,"loot":[],"last_report":[],"pending_treasure":[{"pd_exchange":true,"pd_scenario":DogDays.ID}]}
		var before:=d.duplicate(true)
		check(PerilousRewards.choices(d,d["pending_treasure"][0]).is_empty())
		check(not PerilousRewards.exchange(d,"random",LoadedDice.new([])))
		check(not PerilousRewards.award(d,RatFlute.ITEM,LoadedDice.new([])))
		check(not PerilousRewards.award(d,MagicEquipment.ARM_TABLE[0],LoadedDice.new([])))
		check_eq(d,before)
