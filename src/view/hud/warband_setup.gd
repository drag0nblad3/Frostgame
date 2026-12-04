class_name WarbandSetup
extends Window
## Full safe-area warband workshop. The draft remains the sole rules authority.
signal drafted(roster: Dictionary)

var draft: WarbandDraft
var _overview: WarbandOverview
var _inspector: WarbandInspector
var _spellbook: WarbandSpellbook
var _presets: WarbandPresetPanel
var _page: Control
var _heading: Label
var _summary: Label
var _status: Label
var _back: Button
var _save: Button
var _body: VBoxContainer
var _return_to_inspector := false
var _layout_orientation := -1


func _init() -> void:
	visible=false
	borderless=true
	unresizable=true
	transient=true
	exclusive=true
	wrap_controls=false


func setup(db: FigureDb,saved: Dictionary={}) -> void:
	draft=WarbandDraft.new(db)
	draft.choose_defaults()
	if not saved.is_empty():
		draft.restore_roster(saved)
	theme=BattleTheme.create()
	# Isolate the embedded Window from the changing minimum sizes of its pages.
	# Otherwise a container sort can resize the window and immediately queue
	# another sort (especially with wrapped text and stretched SubViewports).
	var host:=Control.new()
	host.clip_contents=true
	add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := PanelContainer.new()
	root.add_theme_stylebox_override("panel",BattleTheme.panel(Color("101d29"),Color("51636d"),0))
	host.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation",8)
	root.add_child(frame)
	var header := HBoxContainer.new()
	frame.add_child(header)
	_back=WorkshopUI.button(header,"Home",navigate_back)
	MenuSymbols.apply(_back,"back","Return to home")
	_heading=WorkshopUI.label(header,"YOUR EXPEDITION",30,WorkshopUI.GOLD)
	_heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	WorkshopUI.button(header,"Presets",_open_presets)
	_save=WorkshopUI.button(header,"Save warband",_confirm,true)
	MenuSymbols.apply(_save,"save","Confirm warband")
	_summary=WorkshopUI.label(frame,"",22,WorkshopUI.GOLD)
	_body=VBoxContainer.new()
	_body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	frame.add_child(_body)
	_status=WorkshopUI.label(frame,"",19,Color("edaa91"))
	_status.visible=false
	_overview=WarbandOverview.new()
	_body.add_child(_overview)
	_overview.setup(draft)
	_overview.inspect.connect(inspect)
	_overview.spells.connect(open_spells)
	_overview.changed.connect(_update)
	_inspector=WarbandInspector.new()
	_body.add_child(_inspector)
	_inspector.setup(draft)
	_inspector.changed.connect(_update_summary)
	_inspector.back.connect(show_overview)
	_inspector.spells.connect(open_spells)
	_spellbook=WarbandSpellbook.new()
	_body.add_child(_spellbook)
	_spellbook.setup(draft)
	_spellbook.changed.connect(_update_summary)
	_presets=WarbandPresetPanel.new()
	_body.add_child(_presets)
	_presets.setup(draft)
	_presets.changed.connect(_update_summary)
	close_requested.connect(navigate_back)
	get_parent().get_viewport().size_changed.connect(_fit)
	show_overview()


func open(action: String) -> void:
	_save.text=action
	show_overview()
	ModalInput.register(self)
	var bounds := PhoneSafeArea.safe_rect(get_parent().get_viewport(),4)
	_reflow()
	popup(Rect2i(Vector2i(bounds.position),Vector2i(bounds.size)))


func _fit() -> void:
	if not visible:
		return
	var bounds := PhoneSafeArea.safe_rect(get_parent().get_viewport(),4)
	_reflow()
	var target:=Vector2i(bounds.size)
	if position!=Vector2i(bounds.position):
		position=Vector2i(bounds.position)
	if size!=target:
		size=target


func _reflow() -> void:
	if _overview==null:
		return
	# Use the host safe area rather than the window's content-driven minimum.
	# Otherwise a resize can switch layout, grow its minimum and switch back.
	var bounds:=PhoneSafeArea.safe_rect(get_parent().get_viewport(),4)
	var narrow:=bounds.size.x<bounds.size.y
	var orientation:=int(narrow)
	if _layout_orientation==orientation:
		return
	_layout_orientation=orientation
	_overview.reflow(narrow)
	_inspector.reflow(narrow)
	_spellbook.reflow(narrow)


func _show(page: Control,heading: String) -> void:
	for child in _body.get_children():
		child.visible=child==page
	_page=page
	_heading.text=heading
	_back.text="Home" if page==_overview else "Warband"
	_back.tooltip_text="Return to home" if page==_overview else "Return to previous warband page"
	_update_summary()


func show_overview() -> void:
	_show(_overview,"YOUR EXPEDITION")
	_overview.refresh()


func inspect(slot: int) -> void:
	_show(_inspector,"RECRUITMENT" if slot>=draft.soldiers.size()+2 else "CHARACTER DOSSIER")
	_inspector.inspect(slot)


func _open_presets() -> void:
	_show(_presets,"ROSTER PRESETS")
	_presets.refresh()


func open_spells() -> void:
	_return_to_inspector=_page==_inspector
	_show(_spellbook,"SPELLBOOK")
	_spellbook.refresh()


func navigate_back() -> void:
	if _page==_spellbook and _return_to_inspector:
		_show(_inspector,"CHARACTER DOSSIER")
		_inspector.inspect(_inspector.slot)
	elif _page!=_overview:
		show_overview()
	else:
		hide()


func _update_summary() -> void:
	var problems := draft.errors()
	_summary.text="%d / %d gc remaining   •   %d/8 soldiers   •   %d/4 specialists"%[WarbandDraft.BUDGET-draft.cost(),WarbandDraft.BUDGET,draft.soldiers.size(),draft.specialists()]
	_status.text=" · ".join(problems)
	_status.visible=not problems.is_empty()
	_save.disabled=not problems.is_empty()


func _update() -> void:
	_update_summary()
	if _page==_overview:
		_overview.refresh()


func _confirm() -> void:
	if draft.errors().is_empty():
		drafted.emit(draft.as_warband())
		hide()
