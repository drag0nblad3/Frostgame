class_name BattleInputActions
extends RefCounted
## Button presses for scenario prompts, reactions, equipment and potions.


static func action(bi: BattleInput, key: String) -> bool:
	if not bi.available.has(key):
		return false
	if key=="ruins_back":
		bi.mode="ruins_piece"
		bi.available.clear()
		bi.preview()
		return false
	if key=="exchange_join":
		return BattleScenarioAction.execute(bi.c,"exchange",{"target":int(bi.c.state.scenario_data["rk_end_choice"]["options"][0])})
	if key=="exchange_decline":
		return BattleScenarioAction.execute(bi.c,"exchange",{"target":-1})
	if key=="worm_keep":
		return BattleEquipmentAction.execute(bi.c,"worm_relocation",{"at":bi.c.state.scenario_data["rk_worm_relocation"]["at"]})
	if key in ["sinkhole_accept","sinkhole_fight","sinkhole_will","sinkhole_all"]:
		return BattleScenarioAction.execute(bi.c,"sinkhole",{"choice":key.trim_prefix("sinkhole_")})
	if key=="veil_keep":
		return BattleScenarioAction.execute(bi.c,"veil",{"target":int(bi.c.state.scenario_data["rk_end_choice"]["target"])})
	if key=="mind_skip":
		return BattleScenarioAction.execute(bi.c,"memory",{"target":-1})
	if key=="mind_back":
		bi.mode="mind_token"
		bi.available.assign(["mind_skip"])
		bi.preview()
		return false
	if key == "items":
		bi.available.assign(["items_back"])
		bi.available.append_array(bi.item_options)
		bi.mode = "items_menu"
		bi.preview()
		return false
	if key == "items_back":
		bi.mode = ""
		bi.refresh()
		return false
	if key=="reality_exit":
		return BattleScenarioAction.execute(bi.c,"reality_exit")
	if key=="ring_switch":
		return BattleScenarioAction.execute(bi.c,"ring_switch")
	if key=="ring_escape":
		return BattleScenarioAction.execute(bi.c,"ring_escape")
	if key.begins_with("pd_command_soldier_") or key.begins_with("pd_helmet_fight_") or key.begins_with("pd_vampire_shot_") or key.begins_with("pd_tyco_wall_"):
		return BattleScenarioAction.execute(bi.c,key)
	if key in ["pd_sword_heal","pd_manaworm_teeth","pd_rat_flute","pd_catch_yes","pd_catch_no","pd_persistence_arm","pd_persistence_save","pd_whitestar_arm","pd_whitestar_disarm"] or key.begins_with("pd_glow_"):
		return BattleScenarioAction.execute(bi.c,key)
	if key.begins_with("pd_clue_") or key.begins_with("pd_take_potion_") or key.begins_with("pd_drink_potion_") or key.begins_with("pd_dungeon_") or key in ["pd_open_room","pd_exit_stair"]:
		return BattleScenarioAction.execute(bi.c,key)
	if key=="pd_climb_hole" or key.begins_with("pd_enter_hole_"):
		return BattleScenarioAction.execute(bi.c,key)
	if key.begins_with("pd_smash_crystal_"):
		return BattleScenarioAction.execute(bi.c,key)
	if key=="expedition_open_gate":
		return BattleScenarioAction.execute(bi.c,key)
	if key == "drink_well":
		return BattleAction.execute(bi.c,"drink_well")
	if key == "break_ice":
		return BattleAction.execute(bi.c,"break_ice")
	if key.begins_with("weapon_"):
		return bi.c.select_melee(key.trim_prefix("weapon_"))
	if key in ["direction_keep","direction_teetotum","direction_gem"]:
		return BattleEquipmentAction.execute(bi.c,"direction_answer",{"method":key.trim_prefix("direction_")})
	if key in ["elemental_absorb","elemental_pass"]:
		return bi.c.answer_elemental_combat(key=="elemental_absorb")
	if key in ["fate_combat_yes", "fate_combat_no"]:
		return bi.c.answer_fate_combat(key == "fate_combat_yes")
	if key in ["telescope_use", "telescope_save"]:
		return bi.c.answer_initiative(key == "telescope_use")
	if key == "potion_cancel":
		bi.mode = ""
		bi.refresh()
		return false
	if key in ["coat_melee", "coat_ranged"]:
		return BattleEquipmentAction.execute(bi.c,"coat",{"id":bi.selected_potion,"ranged":key=="coat_ranged"})
	if key in ["gear_gloves_casting", "gear_wand_light"]:
		BattleEquipmentAction.execute(bi.c,"arm",{"id":key})
		bi.preview()
		return false
	if key == "gear_ring_transference":
		bi.mode = "gear_transfer_target"
		bi.available.assign(["potion_cancel"])
		bi.preview()
		return false
	if key=="gear_tiger_eye_move":
		bi.mode="gear_tiger_point"
		bi.available.assign(["potion_cancel"])
		bi.preview()
		return false
	if key=="gear_lantern_toggle":
		return BattleEquipmentAction.execute(bi.c,"lantern_toggle")
	if key=="gear_worm_summon":
		bi.mode="gear_worm_point"
		bi.available.assign(["potion_cancel"])
		bi.preview()
		return false
	if key=="gear_death_mask_toggle":
		return BattleEquipmentAction.execute(bi.c,"death_mask_toggle")
	if key=="gear_teetotum_arm":
		BattleEquipmentAction.execute(bi.c,"direction_arm")
		bi.refresh()
		return false
	if key=="gear_absorb_arm":
		BattleEquipmentAction.execute(bi.c,"absorb_arm")
		bi.refresh()
		return false
	if key==GearActions.CAPE:
		bi.mode="gear_cape_move"
		bi.available.assign(["potion_cancel"])
		bi.preview()
		return false
	if key=="gear_rk_bottle_imp":
		bi.mode="gear_bottle_imp"
		bi.available.assign(["potion_cancel"])
		bi.preview()
		return false
	if key == "gear_ring_teleportation":
		bi.mode = "gear_teleport"
		bi.available.assign(["potion_cancel"])
		bi.preview()
		return false
	if key == "gear_horn_destruction":
		bi.counter_choices = bi.c._magic.crumble.options(bi.c.state.active())
		if bi.counter_choices.is_empty():
			return false
		bi.selected_spell = "horn"
		bi.counter_index = 0
		bi.mode = "counter_select"
		bi.available.assign(["spell_cancel", "counter_confirm"])
		if bi.counter_choices.size() > 1:
			bi.available.append("counter_previous")
			bi.available.append("counter_next")
		bi.preview()
		return false
	if key.begins_with("potion_"):
		bi.selected_potion = key.trim_prefix("potion_")
		if bi.selected_potion in PotionActions.POINTS:
			bi.mode = "potion_point"
			bi.available.assign(["potion_cancel"])
			bi.preview()
			return false
		if bi.selected_potion in PotionActions.COATINGS:
			bi.mode = "potion_coat"
			bi.available.assign(["potion_cancel"])
			var f := bi.c.state.active()
			if PotionActions.can_coat(f, bi.selected_potion, f.melee):
				bi.available.append("coat_melee")
			if PotionActions.can_coat(f, bi.selected_potion, f.ranged):
				bi.available.append("coat_ranged")
			bi.preview()
			return false
		if bi.c.state.active().def.id == "apothecary":
			bi.mode = "potion_target"
			bi.available.assign(["potion_cancel"])
			bi.preview()
			return false
		return BattleEquipmentAction.execute(bi.c,"drink",{"id":bi.selected_potion})
	if key == "shatter_single":
		return BattleSpellAction.execute(bi.c,"single_shatter")
	return BattleInputSpellActions.action_rest(bi, key)
