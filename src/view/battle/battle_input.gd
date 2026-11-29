class_name BattleInput
extends RefCounted
## Player intents and legal-target previews. All mutations go through GameController.

signal move_preview_changed(id: int,at: Vector3,active: bool)

var movement: BattleMovementOptions
var floor_layout: FloorLayout
var floor_id := ""
var floor_points := {}
var bridge_start: Variant=null

var move_plan := BattleMovePlan.new()
var followup := BattleFollowup.new()
var group_draft := BattleGroupDraft.new()
var orders := SoldierOrders.new()
var delegation := SoldierDelegation.new()
var opportunities := BattleOpportunities.new()
var ruler := BattleRuler.new()
var attack_target := -1
var context_target := -1
var context_treasure := -1

var c: GameController
var hud: BattleHud
var camera: Camera3D
var markers: BattleMarkers
var mode := ""
var available: Array[String] = []
var reach: MoveReach
var targets: Array[Figure] = []
var tokens: Array[TreasureToken] = []
var nodes: Array[Vector2i] = []
var drops: Array[Vector2] = []
var group_selection: Array[int] = []
var cast_options: Array[String] = []
var item_options: Array[String] = []
var selected_spell := ""
var spell_ammo := false
var selected_potion := ""
var selected_drop := -1
var spell_rotated := false
var spell_extended := false
var spell_first := -1
var leap_air_offset:=0.0
var counter_index := 0
var counter_choices: Array[Dictionary] = []
var empower := 0
var transfer_target := -1
var transfer_amount := 1


func _init(controller: GameController, command_bar: BattleHud, cam: Camera3D, overlay: BattleMarkers) -> void:
	c = controller
	hud = command_bar
	camera = cam
	markers = overlay


func is_layered() -> bool:
	return not c.state.board.floor_layout.is_empty()


func select_floor(id: String) -> void:
	floor_id=id
	if mode=="opportunities":
		opportunities.show(self)
		return
	if mode=="ruler":
		ruler.show(self)
		return
	if mode=="group_draft":
		group_draft.show(self)
		return
	if move_plan.destination!=null:
		# Floor selection is a view change only; preserve the draft.
		BattleFloorInput.draw_points(self)
		move_plan.choose_node(self,move_plan.destination)
		move_plan.draw(self)
	elif attack_target>=0:
		preview()
		plan_attack(attack_target)
	else:
		preview()


func floor_target_at(screen: Vector2) -> Variant:
	return BattleFloorInput.pick(self,screen)


func lock(hint: String) -> void:
	ruler.reset()
	followup.clear_draft()
	move_plan.clear(self)
	attack_target=-1
	context_target=-1
	context_treasure=-1
	hud.set_actions([], "", hint)
	markers.clear()
	floor_points.clear()
	movement=null


func refresh() -> void:
	opportunities.entries.clear()
	ruler.reset()
	group_draft.sync(c.state)
	followup.clear_draft()
	move_plan.clear(self)
	attack_target=-1
	context_target=-1
	context_treasure=-1
	movement=null
	floor_points.clear()
	if is_layered():
		floor_layout=c.state.board.floor_geometry()
		if not FloorViewFilter.valid(floor_layout,floor_id):
			floor_id=""
	BattleInputMenu.refresh(self)
	if c.state.group.movement_pass() and not c.awaiting_reaction():
		group_draft.apply(self)


func preview() -> void:
	BattleInputPreview.preview(self)


func action(key: String) -> bool:
	if key.begins_with("opportunities_") and available.has(key):
		match key:
			"opportunities_open": opportunities.open(self)
			"opportunities_back": refresh()
			"opportunities_review": opportunities.review(self)
			"opportunities_previous","opportunities_next":
				if not opportunities.entries.is_empty():
					opportunities.index=posmod(opportunities.index+(1 if key=="opportunities_next" else -1),opportunities.entries.size())
					opportunities.show(self)
		return false
	if key=="ruler_open" and available.has(key):
		ruler.reset()
		mode="ruler"
		ruler.show(self)
		return false
	if key=="ruler_reset" and mode=="ruler" and available.has(key):
		ruler.reset()
		ruler.show(self)
		return false
	if key=="ruler_done" and mode=="ruler" and available.has(key):
		refresh()
		return false
	if key=="check_threats" and available.has(key):
		var f:=c.state.active()
		if f==null:
			return false
		var at:=BattleSpace.center(f)
		var surface:=f.surface_id
		if move_plan.destination!=null and movement!=null:
			at=movement.world(move_plan.destination)
			if move_plan.destination is Vector3i:
				surface=movement.layout.surface_id(move_plan.destination)
		var entries: Array[Dictionary]=[]
		for p in TacticalThreats.inspect(c.state,f,at,surface):
			if FloorViewFilter.matches(floor_id,str(p["surface"])):
				entries.append(p)
		markers.show_threats(at,entries,floor_id)
		hud.set_hint((move_plan.draft_hint+"\n" if move_plan.destination!=null else "")+BattleThreatOverlay.summary(entries))
		return false
	if key=="orders_open" and available.has(key) and SoldierOrders.allowed(self):
		orders.open(self)
		return false
	if key=="orders_back" and available.has(key):
		refresh()
		return false
	if key.begins_with("order_") and available.has(key) and SoldierOrders.allowed(self):
		c.set_standing_order(c.state.active_id,key.trim_prefix("order_"))
		refresh()
		return false
	if key=="orders_delegate" and available.has(key):
		return delegation.start(self)
	if key=="orders_follow" and available.has(key):
		orders.suggest(self)
		return false
	if key.begins_with("group_draft_") and available.has(key):
		match key:
			"group_draft_open": group_draft.open(self)
			"group_draft_next": group_draft.cycle(self)
			"group_draft_clear":
				group_draft.destinations.erase(group_draft.member)
				group_draft.show(self)
			"group_draft_done": refresh()
			"group_draft_activate":
				var id:=group_draft.next_member(self)
				return id>=0 and c.activate(id)
		return false
	if key=="move_shortcuts" and available.has(key):
		if mode!="move" or movement==null:
			mode="move"
			preview()
		available.assign(["approach_enemy","approach_exit","seek_cover","shortcut_back"])
		hud.set_actions(available,mode,"Choose a suggested movement destination. Nothing is committed.")
		return false
	if key=="shortcut_back" and available.has(key):
		refresh()
		return false
	if key in ["approach_enemy","approach_exit","seek_cover"] and available.has(key):
		var n: Variant=null
		match key:
			"approach_enemy": n=BattleMoveShortcuts.engagement(self)
			"approach_exit":
				var target: Variant=BattleMoveShortcuts.extraction_target(self)
				if target!=null:
					n=BattleMoveShortcuts.toward(self,target)
			"seek_cover": n=BattleMoveShortcuts.cover(self)
		if n==null or not move_plan.choose_node(self,n):
			hud.set_hint("No suggested destination found. Try another shortcut or choose a marked point.")
		elif key=="seek_cover":
			hud.set_hint(move_plan.draft_hint+"\nNear cover terrain; actual protection depends on the direction of attack.")
		return false
	if key.begins_with("followup_") and available.has(key):
		match key:
			"followup_menu":
				followup.build(self)
				followup.review(self)
			"followup_spells":
				followup.build(self,true)
				followup.review(self)
			"followup_next","followup_previous":
				if not followup.options.is_empty():
					followup.index=posmod(followup.index+(1 if key=="followup_next" else -1),followup.options.size())
					followup.review(self)
			"followup_spell_next":
				followup.next_spell()
				followup.review(self)
			"followup_back":
				followup.clear_draft()
				move_plan.show_draft_buttons(self)
			"followup_confirm":
				return followup.commit(self)
		return false
	if key=="move_sight" and available.has(key):
		hud.set_hint(move_plan.sight_hint(self))
		return false
	if key=="approach_treasure" and available.has(key):
		if mode!="move" or movement==null:
			mode="move"
			preview()
		if not move_plan.approach_treasure(self):
			hud.set_hint("No reachable position closer to treasure on this view. Choose a position manually.")
		return false
	if key=="collect_confirm" and mode=="context_collect" and available.has(key):
		var id:=context_treasure
		context_treasure=-1
		var ok:=BattleAction.execute(c,"collect",id)
		if not ok:
			refresh()
		return ok
	if mode=="context_attack" and key in ["fight","shoot"] and available.has(key):
		var target := context_target
		context_target=-1
		context_treasure=-1
		if not BattleAction.legal(c,key,target):
			refresh()
			return false
		mode=key
		preview()
		plan_attack(target)
		return false
	if key.begins_with("combat_weapon_"):
		return available.has(key) and BattleEquipmentAction.execute(c,"melee_choice",{"weapon":key.trim_prefix("combat_weapon_")})
	if key in ["core_collect","core_leave"]:
		return available.has(key) and BattleScenarioAction.execute(c,"core_choice",{"index":0 if key=="core_collect" else 1})
	if key=="move_confirm":
		return available.has(key) and move_plan.confirm(self)
	if key=="move_undo" and available.has(key):
		refresh()
		return false
	if key=="attack_cancel" and available.has(key):
		refresh()
		return false
	if key=="attack_confirm" and available.has(key):
		var target := attack_target
		attack_target=-1
		var ok := BattleAction.execute(c,mode,target)
		if not ok:
			refresh()
		return ok
	if is_layered() and BattleFloorInput.handles_action(self,key):
		return BattleFloorInput.action(self,key)
	return BattleInputActions.action(self, key)


func plan_attack(id: int) -> void:
	var f := c.state.active()
	var t := c.state.figure(id)
	if f==null or t==null:
		return
	var details := BattleAction.attack_preview(c,mode,id)
	if details.is_empty():
		return
	attack_target=id
	available.assign(["attack_confirm","attack_cancel"])
	var info := "%s · HP %d/%d · Fight %+d · Armour %d"%[t.label(),details["health"],details["max_health"],details["fight"],details["armour"]]
	if details.has("range"):
		info+="\nRange %.1f″ / %.0f″ · %s"%[details["range"],details["maximum_range"],details["weapon"]]
		info+=" · situational defence %+d"%details["defence_modifier"]
		if details["random_target"]:
			info+="\nShot into combat: the actual target is determined by a roll."
	else:
		info+="\nOpposed Fight rolls · weapon %s"%details["weapon"]
	var forecast:=CombatPrediction.describe(details.get("prediction",{}),mode=="fight",bool(details.get("random_target",false)))
	if not forecast.is_empty():
		info+="\n"+forecast
	info+="\nCosts %d action."%details["cost"]
	markers.show_world_plan(PackedVector3Array([TableSpace.to_world(t.pos,t.elevation)]))
	hud.set_actions(available,mode,info+"\nConfirm attack to roll, or tap another legal target.")


func plan_drag(screen: Vector2) -> void:
	if mode not in BattleMovePlan.MODES:
		return
	if is_layered():
		var node: Variant=floor_target_at(screen)
		if node!=null:
			move_plan.choose_node(self,node)
		return
	var hit: Variant=_surface_at(screen)
	if hit!=null:
		move_plan.choose(self,hit)


func tap(screen: Vector2) -> bool:
	return BattleInputTap.tap(self, screen)


func _figure_at(screen: Vector2) -> int:
	return BattleInputTap._figure_at(self, screen)


func _group_buttons() -> void:
	BattleInputMenu._group_buttons(self)


func _empower_buttons() -> void:
	BattleInputMenu._empower_buttons(self)


## Pick the nearest visible exposed surface rather than always intersecting ground.
func _surface_at(screen: Vector2) -> Variant:
	return BattleInputTap._surface_at(self, screen)

func _resist_buttons() -> void:
	BattleInputMenu._resist_buttons(self)


func _declared(ok: bool) -> bool:
	return BattleInputTap._declared(self, ok)


func _transfer_buttons() -> void:
	BattleInputMenu._transfer_buttons(self)


func _vampire_buttons(p: Dictionary,cast: bool,f: Figure) -> void:
	BattleInputMenu._vampire_buttons(self, p, cast, f)


func _vampire_hint(p: Dictionary,cast: bool) -> String:
	return BattleInputMenu._vampire_hint(self, p, cast)
