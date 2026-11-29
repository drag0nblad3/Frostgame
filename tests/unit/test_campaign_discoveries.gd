extends TestCase


func test_owned_items_and_known_spells_are_read_only_discoveries() -> void:
	var data: Dictionary={"games":2,"spells":{"heal":10},"loot":[{"kind":"gear","gear":"gear_ring_protection","owner":-1},{"kind":"scroll","scroll":"glow","owner":-1}]}
	var old:=data.duplicate(true)
	var journal:=CampaignDiscoveries.snapshot(data)
	check(journal["items"].has("gear_ring_protection"))
	check(journal["spells"].has("heal"))
	check(journal["spells"].has("glow"))
	check_eq(data,old)
	CampaignDiscoveries.capture(data)
	data["loot"].clear()
	check(CampaignDiscoveries.snapshot(data)["items"].has("gear_ring_protection"))
	check(CampaignDiscoveries.item_counts(data).is_empty())


func test_battle_records_creatures_and_own_casts_without_random_rolls() -> void:
	var units: Array[Figure]=[fig("wizard",0,Vector2(10,10)),fig("wizard",1,Vector2(20,20)),fig("skeleton",-1,Vector2(15,15)),fig("skeleton",-1,Vector2(18,15))]
	var c:=make_game(make_board(),units,Dice.new(11))
	c.emit("cast_result",{"id":1,"spell":"heal","success":true})
	c.emit("cast_result",{"id":2,"spell":"glow","success":true})
	c.emit("out_of_action",{"id":3,"by":1})
	var rng:=c.dice._rng.state
	var data: Dictionary={"games":1}
	CampaignDiscoveries.record_battle(data,c,0)
	var journal:=CampaignDiscoveries.snapshot(data)
	check_eq(journal["creatures"]["skeleton"]["expeditions"],1)
	check_eq(journal["creatures"]["skeleton"]["figures"],2)
	check_eq(journal["creatures"]["skeleton"]["defeated"],1)
	check_eq(journal["spells"]["heal"]["successes"],1)
	check(not journal["spells"].has("glow"))
	check_eq(c.dice._rng.state,rng)


func test_journal_survives_campaign_save_and_consumed_loot() -> void:
	var p:=CampaignProgress.new()
	p.start({"name":"Test","figures":[{"type":"wizard"}]})
	p.data["loot"].append({"kind":"potion","potion":"healing","owner":-1})
	var path:="user://frostgame_discovery_test.json"
	check(p.save(path))
	p.data["loot"].clear()
	check(p.save(path))
	var restored:=CampaignProgress.new()
	check(restored.load_save(path))
	check(CampaignDiscoveries.snapshot(restored.data)["items"].has("healing"))
	check(restored.data["loot"].is_empty())
	DirAccess.remove_absolute(path)
