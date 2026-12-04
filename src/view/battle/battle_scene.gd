class_name BattleScene
extends Node3D
## Composition root for human-vs-bot play or optional bot-vs-bot observation.

const SCENARIO := "treasure_skirmish"
var _scenario_id := SCENARIO
var _active_scenario_id := SCENARIO
var _briefing: ScenarioDialog
var _inspector: FigureInspector
var _guide: FieldGuideDialog
var _training := -1
var _training_complete := false
var _training_failed := false
var _training_prompt: AcceptDialog
## Pause between bot activations in Auto mode (seconds).
const AUTO_DELAY := 0.8

var controller: GameController
var player: EventPlayer
var hud: BattleHud
var auto_play := false
var watch_mode := false
var player_side := 0
var _hotseat_ack := -1
var _hotseat_prompt: AcceptDialog
var _hotseat_start: ConfirmationDialog
var player_input: BattleInput
var _markers: BattleMarkers
var _sites: ScenarioMarkers
var _dirty := true
var _terrain_pending := false
var _graphics: GraphicsDialog
var _roster: Dictionary = {}
var _setup: WarbandSetup
var _campaign := CampaignProgress.new()
var _campaign_battle := false
var _expedition_autosave:=ExpeditionAutosave.new()
var _expedition_hash:=""
var _focus_candidate := -1
var _tactical_labels:=true
var _dramatic_headlines:=true
var _campaign_dialog: CampaignPanel
var _plant_dialog: ConfirmationDialog
var _survival_dialog: ConfirmationDialog
var _figures: FigureDb
var _terrain: TerrainDb
var _board_view: BoardView
var _atmosphere: BattleAtmosphere
var _rig: CameraRig
var _wait := 0.0
var _bots := BotRunner.new()
var _launch_intent := ""
var _title_prompt: AcceptDialog
var _picker: SkirmishPicker
var _move_preview_tween: Tween
var _visible_floor := ""
var _floor_actor:=-1
var _floor_actor_surface:=""
var _figure_locators:=true
var _floor_revision := 0
var _deployment_panel: BattleDeploymentPanel
var _frame_sample_time:=0.0
var _last_frame_tick:=0
var _frame_peak:=0.0
var _frame_count:=0
var _map_ms:=0.0
var _terrain_ms:=0.0
var _last_bot_ms:=0.0


func _ready() -> void:
	GraphicsQuality.apply(get_viewport())
	var profile := WarbandSlots.content_profile()
	_figures = FigureDb.load_files(FigureDb.FIGURES,FigureDb.WEAPONS,profile)
	_terrain = TerrainDb.load_file()
	_atmosphere = BattleAtmosphere.new()
	add_child(_atmosphere)
	_board_view = BoardView.new()
	add_child(_board_view)
	_rig = CameraRig.new()
	add_child(_rig)
	var governor := FrameGovernor.new()
	governor.busy = func() -> bool: return _rig.presenting() or (player!=null and player.animating())
	add_child(governor)
	hud = BattleHud.new()
	add_child(hud)
	hud.step_pressed.connect(func() -> void:
		if watch_mode:
			step())
	hud.auto_toggled.connect(func(on: bool) -> void: auto_play = on)
	hud.watch_toggled.connect(set_watch_mode)
	hud.action_pressed.connect(_on_action)
	hud.floor_selected.connect(_select_floor)
	_briefing = ScenarioDialog.new()
	add_child(_briefing)
	_briefing.start_requested.connect(func() -> void:
		_campaign_battle = false
		new_game(0,null,true))
	hud.new_game_pressed.connect(_open_map_picker)
	hud.hotseat_requested.connect(_confirm_hotseat)
	hud.hotseat_resume_requested.connect(func() -> void: BattleCampaignFlow._resume_battle(self,false,true))
	hud.briefing_pressed.connect(func() -> void: _open_briefing(false))
	_inspector = FigureInspector.new()
	add_child(_inspector)
	hud.inspect_pressed.connect(_open_inspector)
	hud.guide_pressed.connect(_open_guide)
	hud.journal_requested.connect(_open_journal)
	hud.latest_action_requested.connect(_open_journal.bind(true))
	hud.graphics_requested.connect(_open_graphics)
	hud.atmosphere_toggled.connect(func() -> void:
		_atmosphere.set_effects(not _atmosphere.enabled)
		hud.notify("Atmospheric effects %s." % ("on" if _atmosphere.enabled else "off")))
	hud.camera_requested.connect(_camera_preset)
	hud.tactical_labels_toggled.connect(_toggle_tactical_labels)
	hud.headlines_toggled.connect(_toggle_headlines)
	hud.presentation_changed.connect(_presentation_changed)
	hud.title_requested.connect(_confirm_title)
	hud.training_requested.connect(_confirm_training)
	hud.training_next.connect(_next_training)
	hud.training_retry.connect(func() -> void:
		if _training >= 0 and player.idle():
			_start_training(_training))
	hud.training_leave.connect(_leave_training)
	hud.roster_pressed.connect(_open_roster)
	hud.campaign_pressed.connect(_open_campaign)
	hud.save_battle_pressed.connect(_save_battle)
	hud.resume_battle_pressed.connect(_resume_battle)
	hud.resume_expedition_pressed.connect(func() -> void: BattleCampaignFlow._resume_battle(self,true))
	hud.scenario_selected.connect(func(id: String) -> void:
		if not _figures.content_profile.allows("scenarios",id):
			return
		_scenario_id = id
		hud.notify("Next battle: " + ScenarioBriefing.title(id)))
	_campaign.load_save()
	if not _campaign.data.is_empty():
		_campaign.data["expansions"]=profile.enabled.duplicate()
	_roster=WarbandSlots.roster()
	if get_tree().root.has_meta("frostgame_scenario"):
		_scenario_id=str(get_tree().root.get_meta("frostgame_scenario"))
		get_tree().root.remove_meta("frostgame_scenario")
		if not ScenarioBriefing.available_entries(profile).has(_scenario_id):
			_scenario_id=SCENARIO
		hud.select_scenario(_scenario_id)
	_rig.tapped.connect(_on_tap)
	_rig.plan_drag.connect(_on_plan_drag)
	_rig.can_plan_drag=_can_plan_drag
	_markers = BattleMarkers.new()
	add_child(_markers)
	_sites = ScenarioMarkers.new()
	add_child(_sites)
	if get_tree().root.has_meta("frostgame_launch"):
		_launch_intent = str(get_tree().root.get_meta("frostgame_launch"))
		get_tree().root.remove_meta("frostgame_launch")
	if get_tree().root.has_meta("layered_board"):
		var id:=str(get_tree().root.get_meta("layered_board"))
		get_tree().root.remove_meta("layered_board")
		var layered:=LayeredCheckpoint.load_battle(_figures) if bool(get_tree().root.get_meta("layered_resume",false)) else null
		get_tree().root.remove_meta("layered_resume")
		if layered==null:
			layered=LayeredBattle.create(_figures,_terrain,17,id)
		layered.state.reaction_side=player_side
		_active_scenario_id="silent_tower" if layered.state.board.id=="layered_silent_tower" else "treasure_skirmish"
		_attach_battle(layered,false)
	elif _launch_intent=="training":
		_launch_intent=""
		_start_training(0)
	elif _launch_intent=="resume":
		_launch_intent=""
		_resume_battle()
		if controller==null:
			new_game(0)
	else:
		new_game(0,null,_launch_intent=="selected_skirmish")


func _open_launch_intent() -> void:
	var intent := _launch_intent
	_launch_intent = ""
	match intent:
		"resume": _resume_battle()
		"warband": _open_roster()
		"campaign": _open_campaign()
		"training": _start_training(0)
		"guide": _open_guide()
		"skirmish": _open_map_picker()
		"selected_skirmish": pass # Confirmed in the full-screen battlefield catalogue.


func _confirm_title() -> void:
	if not player.idle():
		hud.notify("Finish the current animation before leaving.")
		return
	if _title_prompt == null:
		_title_prompt = AcceptDialog.new()
		_title_prompt.title = "Return home?"
		_title_prompt.dialog_text = "Save this battle in the active warband slot before leaving, or leave without saving."
		_title_prompt.exclusive = true
		_title_prompt.get_ok_button().text = "Leave without saving"
		_title_prompt.add_cancel_button("Stay here")
		_title_prompt.add_button("Save & Home",true,"save_home")
		_title_prompt.custom_action.connect(func(action: StringName) -> void:
			if action=="save_home" and _save_battle():
				_title_prompt.hide()
				get_tree().change_scene_to_file("res://scenes/title.tscn"))
		_title_prompt.confirmed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/title.tscn"))
		add_child(_title_prompt)
	PhoneSafeArea.popup_dialog(_title_prompt,Vector2(500,220))


func _confirm_training() -> void:
	BattleTraining._confirm_training(self)


func _start_training(index: int) -> void:
	BattleTraining._start_training(self, index)


func _next_training() -> void:
	BattleTraining._next_training(self)


func _leave_training() -> void:
	BattleTraining._leave_training(self)


func _presentation_changed(speed: float,cinematic: bool) -> void:
	if player!=null:
		player.speed=speed
		player.adaptive_pacing=BattleHud.PACE_NAMES[hud._pace]=="Adaptive"
		player.dramatic_headlines=_dramatic_headlines
		player.camera_director.enabled=cinematic
		if not cinematic:
			player.camera_director.finish()


func _camera_preset(mode: int) -> void:
	if controller == null:
		return
	var s := controller.state
	if _bots.busy() or player==null:
		return
	if mode in [4,5]:
		_rig.quarter_turn(-1 if mode==4 else 1)
		return
	if mode==6:
		if not player.idle():
			return
		_figure_locators=not _figure_locators
		_update_tactical_labels()
		hud.notify("Figure locators: "+("On" if _figure_locators else "Off"))
		return
	if mode==3:
		_board_view.toggle_cutaway()
		hud.notify("Interior cutaway: "+("On" if _board_view.cutaway_enabled else "Off"))
		return
	if mode == 2:
		var f := s.active()
		if f != null:
			if player.idle() and not FloorViewFilter.matches(_visible_floor,f.surface_id):
				_visible_floor=""
				player_input.select_floor("")
				hud.select_floor_value("")
				_update_floor_view()
			_rig.focus_in_area(TableSpace.to_world(f.pos,f.elevation),hud.battlefield_rect())
			return
	_rig.frame_board_in_area(s.board.size,hud.battlefield_rect(),mode==1)


func _open_inspector() -> void:
	if controller == null or not player.idle():
		return
	_inspector.open(controller.state, controller.state.active_id)


func _open_journal(latest_action: bool=false) -> void:
	if controller==null or player==null or _bots.busy() or not player.idle():
		hud._open_journal()
		return
	hud._open_journal(BattleTimeline.build(controller.state,controller.history),controller.replay_frames.duplicate(true),latest_action)


func _open_guide() -> void:
	if _guide==null:
		_guide=FieldGuideDialog.new()
		add_child(_guide)
	var topic:=""
	if player_input!=null and not _bots.busy() and player!=null and player.idle():
		topic=GuideNavigation.topic_for_mode(player_input.mode)
	_guide.open("Return to battle",topic)


func _info_open() -> bool:
	return (is_instance_valid(_hotseat_prompt) and _hotseat_prompt.visible) or (is_instance_valid(_hotseat_start) and _hotseat_start.visible) or ModalInput.blocked() or (_graphics!=null and _graphics.visible) or (_picker != null and _picker.visible) or (_title_prompt != null and _title_prompt.visible) or (_training_prompt != null and _training_prompt.visible) or (_briefing != null and _briefing.visible) or (_inspector != null and _inspector.visible) or (_guide != null and _guide.visible)


func _open_briefing(start: bool) -> void:
	if _training >= 0 and not start:
		hud.notify(TrainingLesson.HINTS[_training])
		return
	_briefing.show_briefing(_scenario_id if start else _active_scenario_id, controller.state if controller != null else null, start)


func new_game(seed_value: int,prepared: GameState=null,deploy: bool=false,hotseat: bool=false) -> void:
	player_side=0
	if hotseat:
		watch_mode=false
		_campaign_battle=false
	if not ScenarioBriefing.available_entries(_figures.content_profile).has(_scenario_id):
		_scenario_id=SCENARIO
	if _training >= 0:
		_rig.distance = 34.0
	_training = -1
	_training_complete = false
	_training_failed = false
	hud.set_training(-1, false)
	_active_scenario_id = _scenario_id
	var began := Time.get_ticks_usec()
	var state := prepared
	if state==null:
		var data: Dictionary = JsonFile.read(ScenarioLoader.DIR + _scenario_id + ".json")
		if _campaign_battle:
			data["warbands"][0] = _campaign.deployment()
			data["reality_cracks"]=_campaign.data.get("reality_cracks",false)
		elif not hotseat and not _roster.is_empty():
			data["warbands"][0] = _roster.duplicate(true)
			if data.get("pd_solo",false):
				data["warbands"][0]["pd_custom_roster"]=true
		state=ScenarioLoader.from_dict(data,_figures,_terrain)
	print("Map load: rules state %.1f ms (reused=%s)"%[float(Time.get_ticks_usec()-began)/1000.0,prepared!=null])
	state.local_hotseat=hotseat
	state.reaction_side = -2 if watch_mode else player_side
	var game:=GameController.new(state,Dice.new(seed_value))
	if deploy:
		# Headless smoke runs use the same automatic placement, never a blocking UI.
		var interactive:=not hotseat and not watch_mode and DisplayServer.get_name()!="headless"
		var setup:=game.begin_deployment(player_side if interactive else -1,interactive)
		_attach_battle(game,setup.done)
		if not setup.done:
			_rig.frame_board(state.board.size)
			_deployment_panel=BattleDeploymentPanel.new()
			add_child(_deployment_panel)
			_deployment_panel.open(self)
			player_input.lock("Deploy your warband before Turn 1.")
		return
	_attach_battle(game,true)


## Join the worker before removing the old player or replacing its controller.
func _detach_controller() -> void:
	_bots.finish()
	_expedition_autosave.finish()
	if controller!=null:
		if controller.event_emitted.is_connected(_relay):
			controller.event_emitted.disconnect(_relay)
		controller.abandon_pending_callbacks()


func _exit_tree() -> void:
	_detach_controller()


func _attach_battle(c: GameController, start: bool) -> void:
	_detach_controller()
	if is_instance_valid(_deployment_panel):
		_deployment_panel.queue_free()
		_deployment_panel=null
	if _move_preview_tween!=null and _move_preview_tween.is_valid():
		_move_preview_tween.kill()
	if player != null:
		_rig.manual_camera()
		remove_child(player)
		player.queue_free()
	_markers.clear()
	auto_play = false
	hud.set_auto(false)
	_wait = 0.0
	controller = c
	_hotseat_ack=-1
	if is_instance_valid(_hotseat_prompt):
		_hotseat_prompt.hide()
	player_side=0
	controller.capture_frames=true
	if controller.deployment==null or controller.deployment.done:
		BattleFrame.record(controller)
	_expedition_autosave.reset()
	_expedition_hash=_campaign_fingerprint() if _campaign_battle else ""
	_focus_candidate=-1
	var state := c.state
	var began := Time.get_ticks_usec()
	_board_view.scenario_id = _active_scenario_id
	_board_view.build(state.board)
	print("Map load: %s terrain %.1f ms"%[_active_scenario_id,float(Time.get_ticks_usec()-began)/1000.0])
	_atmosphere.configure(state.board, _active_scenario_id)
	_sites.reset()
	_sites.update_sites(state)
	_markers.board = state.board
	_rig.look_at_table(TableSpace.to_world(state.board.size * 0.5))
	player = EventPlayer.new()
	player.state = state
	player.camera_director.rig=_rig
	player.camera_director.framing_area=hud.battlefield_rect
	player.speed=BattleHud.PACE_SPEEDS[hud._pace]
	player.adaptive_pacing=BattleHud.PACE_NAMES[hud._pace]=="Adaptive"
	player.dramatic_headlines=_dramatic_headlines
	player.camera_director.enabled=hud._cinematic
	add_child(player)
	var figures_started:=Time.get_ticks_usec()
	for f in state.figures:
		var v := FigureView.new()
		player.add_child(v)
		v.setup(f, "Creature" if f.side < 0 else state.side_names[f.side])
		v.face_toward(TableSpace.to_world(state.board.size * 0.5, f.elevation))
		player.views[f.id] = v
		v.set_active(f.id == state.active_id)
		if f.out_of_action:
			v.take_out()
		if f.exited:
			v.visible = false
	print("Map load: %d miniatures %.1f ms"%[state.figures.size(),float(Time.get_ticks_usec()-figures_started)/1000.0])
	player.build_treasures()
	hud.clear_log()
	player.line_logged.connect(hud.add_line)
	player.notice.connect(hud.notify)
	player.outcome.connect(hud.show_outcome)
	player.roll_resolved.connect(hud.show_roll)
	controller.event_emitted.connect(_relay)
	player_input = BattleInput.new(controller, hud, _rig.camera, _markers)
	player_input.move_preview_changed.connect(_move_preview)
	_visible_floor=""
	_floor_actor=-1
	_floor_actor_surface=""
	_floor_revision=state.board.floor_layout.hash()
	hud.set_floors(state.board.floor_geometry() if not state.board.floor_layout.is_empty() else null)
	if not state.board.floor_layout.is_empty():
		_rig.frame_board(state.board.size)
	if start:
		controller.start_game()
	else:
		for event in controller.history.slice(-BattleJournal.LIMIT):
			var line := Explainer.text(state,event)
			if not line.is_empty():
				hud.add_line(line)
			var roll := RollSummary.describe(state,event)
			BattleJournal.record(hud._history,roll)
	_update_status()
	_dirty = true
	_map_ms=float(Time.get_ticks_usec()-began)/1000.0
	_terrain_ms=0.0
	_last_bot_ms=0.0
	print("Map load: %s playable scene attached %.1f ms"%[_active_scenario_id,_map_ms])


func _deployment_complete() -> void:
	if controller.deployment==null or not controller.deployment.done:
		return
	if is_instance_valid(_deployment_panel):
		_deployment_panel.hide()
		_deployment_panel.queue_free()
		_deployment_panel=null
	_markers.clear()
	for f in controller.state.figures:
		var v: FigureView=player.views.get(f.id)
		if v!=null:
			v.visible=f.in_play()
			v.position=TableSpace.to_world(f.pos,f.elevation)
			v.set_active(false)
	BattleFrame.record(controller)
	controller.start_game()
	_dirty=true


## Plays one bot activation for whichever side is to move.
func step() -> void:
	if _terrain_pending or _bots.busy():
		return
	if is_instance_valid(_deployment_panel) or ModalInput.blocked():
		return
	if controller.state.over or not player.idle() or controller.awaiting_reaction():
		return
	if controller.state.local_hotseat and HotseatOwnership.owner(controller)>=0:
		return
	_bots.start(controller)
	if _bots.busy():
		player.thinking = true
		player_input.lock("Rival warband is thinking…")
	else:
		_last_bot_ms=_bots.last_ms
		_update_status()


## Bot events arrive on a worker thread; hold them until it finishes.
func _relay(event: GameEvent) -> void:
	if _bots.capture(event):
		return
	player.push(event)
	_on_event(event)


func _collect_bot_turn() -> void:
	_last_bot_ms=_bots.last_ms
	player.thinking = false
	for event in _bots.take_events():
		player.push(event)
		_on_event(event)
	if _terrain_pending:
		call_deferred("_sync_terrain")
	_update_status()


func _process(delta: float) -> void:
	_expedition_autosave.poll()
	_sample_performance(delta)
	if _bots.busy():
		if not _bots.done():
			return
		_collect_bot_turn()
	if ModalInput.blocked():
		_rig.cancel_gesture()
	if is_instance_valid(_deployment_panel):
		return
	if not _launch_intent.is_empty() and controller!=null and not ModalInput.blocked():
		_open_launch_intent()
		return
	# Start planning before the animation/turn gate. The planner owns an
	# isolated snapshot and never reads the controller while its executor runs.
	if controller!=null and not controller.state.local_hotseat and _training<0 and not controller.state.over and not ModalInput.blocked() and not _info_open() and (_campaign_dialog==null or not _campaign_dialog.visible) and (_setup==null or not _setup.visible):
		_bots.prefetch(controller,-2 if watch_mode else player_side)
	if _info_open() or (_campaign_dialog != null and _campaign_dialog.visible) or (_setup != null and _setup.visible) or controller == null or not player.idle():
		_wait = 0.0
		return
	if _training >= 0:
		_training_complete = TrainingLesson.completed(_training, controller)
		_training_failed = not _training_complete and (controller.state.over or not controller.state.figure(1).in_play() or controller.state.figure(1).activated)
		hud.set_training(_training, _training_complete, _training_failed)
	if controller.state.local_hotseat and not _hotseat_ready():
		_wait=0.0
		return
	if _dirty:
		_refresh()
	# Retry a throttled checkpoint once the settled position has been idle.
	if not _dirty and player.idle():
		_checkpoint_expedition()
	if _training >= 0 and (_training_complete or _training_failed):
		_wait = 0.0
		return
	var s := controller.state
	if s.over and _campaign_battle:
		if is_instance_valid(_survival_dialog):
			return
		var candidates := RedKingCampaignGear.plant_choices(_campaign.data,controller,0)
		if candidates.is_empty():
			_finish_campaign_battle(-1)
		else:
			_choose_plant(candidates)
		return
	if s.over or controller.awaiting_reaction() or (watch_mode and not auto_play) or (s.local_hotseat and HotseatOwnership.owner(controller)>=0) or (not s.local_hotseat and not watch_mode and s.current_side() == player_side and (s.active() == null or s.active().side >= 0)):
		_wait = 0.0
		return
	_wait += delta
	if _wait >= AUTO_DELAY:
		_wait = 0.0
		step()


func set_watch_mode(on: bool) -> void:
	if controller==null or controller.state.local_hotseat:
		hud.set_watch(false,false,false)
		return
	if is_instance_valid(_deployment_panel):
		hud.set_watch(watch_mode,false,false)
		return
	if _training >= 0 or controller.state.active() != null or controller.state.group.in_progress() or controller.awaiting_reaction() or not player.idle():
		hud.set_watch(watch_mode, false, false)
		return
	watch_mode = on
	controller.state.reaction_side = -2 if on else player_side
	auto_play = false
	hud.set_auto(false)
	_dirty = true


func _human_turn() -> bool:
	if controller==null or _bots.busy():
		return false
	if controller.state.local_hotseat:
		var owner:=HotseatOwnership.owner(controller)
		return not _info_open() and not controller.state.over and owner>=0 and owner==_hotseat_ack and owner==player_side
	return not is_instance_valid(_deployment_panel) and not (_training >= 0 and (_training_complete or _training_failed)) and not _info_open() and (_setup == null or not _setup.visible) and not watch_mode and not controller.state.over and ((controller.state.current_side() == player_side and (controller.state.active() == null or controller.state.active().side >= 0)) or controller.awaiting_reaction())


func _on_event(event: GameEvent) -> void:
	if event.type in ["terrain_changed","boundary_changed","floor_layout_changed"] and not _terrain_pending:
		_terrain_pending=true
		call_deferred("_sync_terrain")
	_dirty = true


func _refresh() -> void:
	BattleFrame.record(controller)
	_dirty = false
	_sites.update_sites(controller.state)
	_update_status()
	_update_tactical_labels()
	hud.set_watch(watch_mode, not controller.state.local_hotseat and controller.state.active() == null and not controller.state.group.in_progress() and not controller.awaiting_reaction(), not controller.state.local_hotseat)
	if _human_turn():
		_follow_active_floor()
		if player_input.followup.finish(player_input):
			_lock_after_action()
			return
		player_input.refresh()
		if player_input.delegation.resume(player_input):
			_lock_after_action()
			return
	else:
		player_input.delegation.cancel()
		player_input.followup.pending.clear()
		player_input.lock("Battle complete." if controller.state.over else ("Watch mode · Step or Auto." if watch_mode else "Rival warband is acting."))
	_update_floor_view()
	_checkpoint_expedition()


func _toggle_headlines() -> void:
	_dramatic_headlines=not _dramatic_headlines
	if player!=null:
		player.dramatic_headlines=_dramatic_headlines
	hud.notify("Battle headlines: "+("On" if _dramatic_headlines else "Off"))


func _toggle_tactical_labels() -> void:
	if controller==null or player==null or _bots.busy() or not player.idle():
		return
	_tactical_labels=not _tactical_labels
	_update_tactical_labels()
	hud.notify("Tactical labels: "+("On" if _tactical_labels else "Off"))


func _update_tactical_labels() -> void:
	var s:=controller.state
	var waiting: Array[Figure]=[]
	if not watch_mode and s.current_side()==player_side and not s.over and not controller.awaiting_reaction():
		waiting=s.waiting(player_side)
	for f in s.figures:
		if player.views.has(f.id):
			var info:=TacticalStatus.describe(s,f,player_side,waiting) if _tactical_labels and not watch_mode and not s.over else {}
			var v: FigureView=player.views[f.id]
			v.set_tactical_status(info)
			var locator:=0
			if _figure_locators and not watch_mode and not s.over and f.in_play() and f.side==player_side:
				locator=2 if s.active_id==f.id else (1 if waiting.has(f) else 0)
			v.set_locator(locator)


func _checkpoint_expedition(force: bool=false) -> void:
	if not _campaign_battle or controller==null or _bots.busy() or player==null or not player.idle() or not BattleSnapshot.can_save(controller):
		return
	if _expedition_hash.is_empty():
		_expedition_hash=_campaign_fingerprint()
	_expedition_autosave.request(controller,_active_scenario_id,_expedition_hash,watch_mode,force)


func _lock_after_action() -> void:
	player_input.lock("Resolving action…")
	if not player_input.delegation.pending.is_empty():
		hud.set_actions(["orders_stop"],"","Delegated move in progress · Stop to retain manual control.")
	hud.set_watch(watch_mode, false, false)
	_update_status()
	_dirty = true


func _on_action(key: String) -> void:
	if key=="orders_stop" and player_input!=null and not player_input.delegation.pending.is_empty() and not _bots.busy():
		player_input.delegation.cancel()
		hud.set_actions([],"","Delegation stopped. Finish the current movement.")
		return
	if _human_turn() and player.idle() and not _dirty:
		if key=="focus_next" and player_input.mode=="select" and player_input.available.has(key):
			_focus_next_eligible()
			return
		if player_input.action(key):
			_lock_after_action()


## Camera-only browsing, not an activation. Include hidden floors by
## clearing the presentation filter before framing the chosen figure.
func _focus_next_eligible() -> void:
	var candidates:=controller.activatable()
	if candidates.is_empty():
		return
	var index:=0
	for i in candidates.size():
		if candidates[i].id==_focus_candidate:
			index=(i+1)%candidates.size()
			break
	var f: Figure=candidates[index]
	_focus_candidate=f.id
	if not FloorViewFilter.matches(_visible_floor,f.surface_id):
		_visible_floor=""
		player_input.select_floor("")
		hud.set_floors(controller.state.board.floor_geometry(),"")
		_update_floor_view()
	_rig.focus_in_area(TableSpace.to_world(f.pos,f.elevation),hud.battlefield_rect())
	hud.notify("Ready: "+f.label()+" · tap to activate")


func _on_tap(at: Vector2) -> void:
	if is_instance_valid(_deployment_panel):
		if not _info_open() and not hud.blocks_tap(at):
			_deployment_panel.tap(at)
		return
	if _human_turn() and player.idle() and not _dirty and not hud.blocks_tap(at):
		if player_input.tap(at):
			_lock_after_action()


func _can_plan_drag(at: Vector2) -> bool:
	return controller!=null and player_input!=null and player.idle() and not _dirty and _human_turn() and not hud.blocks_tap(at) and player_input.move_plan.can_begin_drag(player_input,at)


func _on_plan_drag(at: Vector2) -> void:
	if controller!=null and player_input!=null and player.idle() and not _dirty and _human_turn() and not hud.blocks_tap(at):
		player_input.plan_drag(at)


func _select_floor(id: String) -> void:
	if controller==null or _bots.busy() or not player.idle() or controller.state.board.floor_layout.is_empty():
		hud.select_floor_value(_visible_floor)
		return
	_visible_floor=id
	var layout:=controller.state.board.floor_geometry()
	var index:=layout.index_of(id)
	if index>=0 and id!="street" and not id.begins_with("climb:"):
		_rig.frame_surface_in_area(layout.surfaces[index],hud.battlefield_rect())
	if _human_turn() and not _dirty:
		player_input.select_floor(id)
	else:
		player_input.floor_id=id
	_update_floor_view()


## Before rebuilding input, restore a hidden newly active ally. Do not
## fight deliberate floor changes while the same figure is being reviewed.
func _follow_active_floor() -> void:
	var f:=controller.state.active()
	if f==null or f.side!=player_side:
		_floor_actor=-1
		_floor_actor_surface=""
		return
	var next:=FloorViewFilter.follow_active(_visible_floor,_floor_actor,_floor_actor_surface,f.id,f.surface_id)
	if ExpeditionRooms.in_room(f) and (_floor_actor!=f.id or _floor_actor_surface!=f.surface_id):
		next=f.surface_id
	_floor_actor=f.id
	_floor_actor_surface=f.surface_id
	if next!=_visible_floor:
		_visible_floor=next
		player_input.floor_id=next
		hud.select_floor_value(next)


func _update_floor_view() -> void:
	if not player.idle():
		return
	var active:=controller.state.active()
	var focus: Variant=null
	if active!=null and active.in_play() and player.views.has(active.id):
		var v: FigureView=player.views[active.id]
		if FloorViewFilter.matches(_visible_floor,active.surface_id):
			focus=v.global_position+Vector3.UP*0.75
	_board_view.set_cutaway_focus(focus)
	if controller.state.board.floor_layout.is_empty():
		return
	var layout:=controller.state.board.floor_geometry()
	var revision:=controller.state.board.floor_layout.hash()
	if revision!=_floor_revision:
		_floor_revision=revision
		if not FloorViewFilter.valid(layout,_visible_floor):
			_visible_floor=""
			player_input.floor_id=""
		hud.set_floors(layout,_visible_floor)
	_board_view.show_floor(layout,_visible_floor)
	for f in controller.state.figures:
		if not player.views.has(f.id):
			continue
		var surface:=f.surface_id
		if player_input.move_plan.actor==f.id and player_input.move_plan.destination is Vector3i and layout.contains(player_input.move_plan.destination,0.0):
			surface=layout.surface_id(player_input.move_plan.destination)
		player.views[f.id].visible=f.in_play() and FloorViewFilter.matches(_visible_floor,surface)
	for t in controller.state.treasures:
		if not player.treasure_views.has(t.id):
			continue
		var carrier:=controller.state.figure(t.carrier_id)
		var surface:=carrier.surface_id if carrier!=null else t.surface_id
		player.treasure_views[t.id].visible=t.unresolved() and FloorViewFilter.matches(_visible_floor,surface)


func _move_preview(id: int,at: Vector3,active: bool) -> void:
	if not player.views.has(id):
		return
	var f := controller.state.figure(id)
	if f==null:
		return
	var view: FigureView=player.views[id]
	# Only presentation moves. Interpolate nearby drag updates; snap on a
	# distant tap rather than animating through walls. Undo always restores
	# the exact authoritative position before event animations begin.
	if _move_preview_tween!=null and _move_preview_tween.is_valid():
		_move_preview_tween.kill()
	var point := at if active else TableSpace.to_world(f.pos,f.elevation)
	if active and view.position.distance_to(point)<=1.25:
		_move_preview_tween=create_tween()
		_move_preview_tween.tween_property(view,"position",point,0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		view.position=point
	_update_floor_view()


func _update_status() -> void:
	var s := controller.state
	if controller.deployment!=null and not controller.deployment.done:
		hud.set_status("Deployment · before Turn 1")
		return
	hud.set_objective(("Training Yard" if _training >= 0 else ScenarioBriefing.title(_active_scenario_id)) + " | " + ScenarioBriefing.progress(s))
	hud.set_training(_training, _training_complete, _training_failed)
	var score := ""
	for side in s.side_count():
		score += "  |  "+BattleObjectiveSummary.side_score(s,side)
	if s.pending_initiative:
		hud.set_status("Turn %d · Initiative choice%s" % [s.turn, score])
		return
	if s.over:
		var result := "Draw" if s.winner < 0 else "%s win" % s.side_names[s.winner]
		hud.set_status("Turn %d — %s%s" % [s.turn, result, score])
		return
	hud.set_status("Turn %d · %s · %s%s" % [s.turn, Phase.name_of(s.phase), ("Creatures" if s.current_side() < 0 else s.side_names[s.current_side()]), score])


func _open_roster() -> void:
	if _setup == null:
		_setup = WarbandSetup.new()
		add_child(_setup)
		_setup.setup(_figures,_roster)
		_setup.drafted.connect(func(roster: Dictionary) -> void:
			if not WarbandSlots.save_roster(roster):
				hud.notify("Could not save warband.")
				return
			_roster = roster
			_campaign_battle = false
			watch_mode = false
			new_game(0,null,true))
	_setup.open("Save & deploy")


func _open_campaign() -> void:
	BattleCampaignFlow._open_campaign(self)


func _create_campaign() -> void:
	BattleCampaignFlow._create_campaign(self)


func _create_story_campaign(include_veil: bool,strict_pursuit: bool) -> void:
	BattleCampaignFlow._create_story_campaign(self, include_veil, strict_pursuit)


func _restart_campaign() -> void:
	BattleCampaignFlow._restart_campaign(self)


func _begin_campaign_battle() -> void:
	BattleCampaignFlow._begin_campaign_battle(self)


func _campaign_fingerprint() -> String:
	var path := WarbandSlots.path_for(CampaignProgress.PATH)
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""


func _save_battle() -> bool:
	return BattleCampaignFlow._save_battle(self)


func _resume_battle() -> void:
	BattleCampaignFlow._resume_battle(self)


func _confirm_hotseat() -> void:
	if controller==null or not player.idle() or _bots.busy():
		hud.notify("Finish the current action first.")
		return
	if not _figures.content_profile.enabled.is_empty():
		hud.notify("Local multiplayer currently supports core content only. Disable expansions in Home first.")
		return
	if _hotseat_start==null:
		_hotseat_start=ConfirmationDialog.new()
		_hotseat_start.title="Local two-player skirmish"
		_hotseat_start.dialog_text="Two players share this device. Use authored warbands and automatic deployment. Campaign saves are unaffected. Save this battle first if needed."
		var choices:=OptionButton.new()
		choices.custom_minimum_size.y=56
		choices.fit_to_longest_item=false
		for id: String in ScenarioBriefing.available_entries(_figures.content_profile):
			choices.add_item(ScenarioBriefing.title(id))
			choices.set_item_metadata(choices.item_count-1,id)
			if id==_scenario_id:
				choices.select(choices.item_count-1)
		_hotseat_start.add_child(choices)
		_hotseat_start.ok_button_text="Start local game"
		_hotseat_start.confirmed.connect(func() -> void:
			_scenario_id=str(choices.get_selected_metadata())
			hud.select_scenario(_scenario_id)
			new_game(0,null,true,true))
		add_child(_hotseat_start)
	PhoneSafeArea.popup_dialog(_hotseat_start,Vector2(500,330))


func _hotseat_ready() -> bool:
	var owner:=HotseatOwnership.owner(controller)
	if owner<0 or owner>=controller.state.side_count():
		_hotseat_ack=-1
		return true
	if owner==_hotseat_ack:
		return true
	player_input.followup.pending.clear()
	player_input.lock("Pass the device to "+controller.state.side_names[owner]+".")
	if _hotseat_prompt==null:
		_hotseat_prompt=AcceptDialog.new()
		_hotseat_prompt.exclusive=true
		_hotseat_prompt.get_ok_button().text="Ready"
		_hotseat_prompt.confirmed.connect(func() -> void:
			var next:=HotseatOwnership.owner(controller)
			if next>=0 and next<controller.state.side_count():
				_hotseat_ack=next
				player_side=next
				# Handoff changes UI ownership only; both sides already have human reactions.
			_dirty=true)
		add_child(_hotseat_prompt)
	_hotseat_prompt.title="Pass the device"
	_hotseat_prompt.dialog_text=controller.state.side_names[owner]+" — your "+("reaction" if controller.awaiting_reaction() else "decision")+". Confirm when ready."
	PhoneSafeArea.popup_dialog(_hotseat_prompt,Vector2(420,190))
	return false


func _open_map_picker() -> void:
	if not player.idle():
		hud.notify("Finish the current action before choosing a scenario.")
		return
	if _picker==null:
		_picker=SkirmishPicker.new()
		add_child(_picker)
		_picker.selected.connect(func(id: String) -> void:
			_scenario_id=id
			hud.select_scenario(id)
			_campaign_battle=false
			watch_mode=false
			new_game(0,null,true))
	_picker.open(false)


func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_PAUSED and is_inside_tree() and controller!=null and not _bots.busy() and player!=null and player.idle():
		_expedition_autosave.finish()
		_checkpoint_expedition(true)
		_expedition_autosave.finish()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		if ModalInput.close_top(get_tree().root):
			return
		if is_instance_valid(player):
			_confirm_title()


func _sync_terrain() -> void:
	if not _terrain_pending or _bots.busy():
		return
	_terrain_pending=false
	if is_inside_tree() and controller!=null:
		var started:=Time.get_ticks_usec()
		_board_view.sync_terrain(controller.state.board)
		_terrain_ms=float(Time.get_ticks_usec()-started)/1000.0


func _open_graphics() -> void:
	if _bots.busy():
		hud.notify("Finish the current AI activation before changing graphics.")
		return
	if _graphics==null:
		_graphics=GraphicsDialog.new()
		add_child(_graphics)
		_graphics.quality_changed.connect(func() -> void:
			GraphicsQuality.apply(get_viewport())
			_atmosphere.configure(controller.state.board,_active_scenario_id))
	_graphics.open()


func _choose_plant(candidates: Array[int]) -> void:
	BattleCampaignFlow._choose_plant(self, candidates)


func _finish_campaign_battle(plant_target: int,survival_choice: int=-1) -> void:
	BattleCampaignFlow._finish_campaign_battle(self, plant_target, survival_choice)


func _choose_survival(plant_target: int,offer: Dictionary,rolled: bool) -> void:
	BattleCampaignFlow._choose_survival(self, plant_target, offer, rolled)


func _commit_survival(plant_target: int,choice: int) -> void:
	BattleCampaignFlow._commit_survival(self, plant_target, choice)


## Main-thread monitors only. Never inspect the controller or worker-owned
## objects while a bot activation is running.
func _sample_performance(delta: float) -> void:
	var tick:=Time.get_ticks_usec()
	var wall_delta:=float(tick-_last_frame_tick)/1000000.0 if _last_frame_tick>0 else delta
	_last_frame_tick=tick
	if not GraphicsQuality.diagnostics():
		if hud._performance.visible:
			hud.set_performance("")
		_frame_sample_time=0.0
		_frame_peak=0.0
		_frame_count=0
		return
	_frame_sample_time+=wall_delta
	_frame_peak=maxf(_frame_peak,wall_delta*1000.0)
	_frame_count+=1
	if _frame_sample_time<0.5:
		return
	var mean:=_frame_sample_time*1000.0/maxi(1,_frame_count)
	var draw_calls:=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var triangles:=int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var memory:=Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0
	hud.set_performance("%d FPS · frame %.1f / peak %.1f ms · %d draws · %dk primitives · %.0f MB\nScene %.0f ms · terrain refresh %.0f ms · %s"%[Engine.get_frames_per_second(),mean,_frame_peak,draw_calls,roundi(triangles/1000.0),memory,_map_ms,_terrain_ms,"AI thinking" if _bots.busy() else "AI %.0f ms"%_last_bot_ms])
	_frame_sample_time=0.0
	_frame_peak=0.0
	_frame_count=0
