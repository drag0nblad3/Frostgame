class_name CampaignCityMap
extends VBoxContainer
## Schematic locations, not an official geographic map. Preview and plan only.
signal destination_selected(id: String)
const ART:=preload("res://assets/base-art/city-map.svg")
const XS:=[0.13,0.37,0.63,0.86]
const YS:=[0.17,0.47,0.76]
var _map: Control
var _pins: Array[Button]=[]
var _picker: OptionButton
var _detail: Label
var _status: Label
var _legend: Label
var _plan: Button
var _data: Dictionary={}
var _allowed: Array[String]=[]
var _selected: String=""
var _current: String=""
var _story:=false
var _available: Dictionary={}


func _ready() -> void:
	WorkshopUI.label(self,"THE FROZEN CITY",29,WorkshopUI.GOLD)
	_status=WorkshopUI.label(self,"",20,WorkshopUI.MUTED)
	_map=Control.new()
	_map.custom_minimum_size.y=310
	_map.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_child(_map)
	var backdrop:=TextureRect.new()
	backdrop.texture=ART
	backdrop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode=TextureRect.STRETCH_SCALE
	backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_map.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in CampaignLocations.SITES.size():
		var pin:=Button.new()
		pin.custom_minimum_size=Vector2(48,48)
		pin.add_theme_font_size_override("font_size",20)
		pin.pressed.connect(_inspect.bind(str(CampaignLocations.SITES[i])))
		_map.add_child(pin)
		var x: float=XS[i%4]
		var y: float=YS[floori(float(i)/4.0)]
		pin.anchor_left=x
		pin.anchor_right=x
		pin.anchor_top=y
		pin.anchor_bottom=y
		pin.offset_left=-24
		pin.offset_right=24
		pin.offset_top=-24
		pin.offset_bottom=24
		_pins.append(pin)
	_legend=WorkshopUI.label(self,"Gold: explored  ·  Blue: unexplored  ·  Outline: selected\nSchematic map; not to scale.",18,WorkshopUI.MUTED)
	_picker=OptionButton.new()
	_picker.fit_to_longest_item=false
	_picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_picker.custom_minimum_size.y=56
	add_child(_picker)
	_picker.item_selected.connect(func(index: int) -> void: _inspect(str(_picker.get_item_metadata(index))))
	_detail=WorkshopUI.label(self,"",22)
	_plan=WorkshopUI.button(self,"Plan expedition here",_choose,true)


func refresh(data: Dictionary,allowed: Array[String],profile: ContentProfile,current: String) -> void:
	_data=CampaignLocations.visits(data)
	_allowed.assign(allowed)
	_available=ScenarioBriefing.available_entries(profile)
	_story=RedKingCampaign.active(data)
	_current=current
	_picker.clear()
	var candidates: Array[String]=[]
	if _story:
		for stage: Dictionary in RedKingCampaign.stages():
			var id:=str(stage.get("id",""))
			if _available.has(id) and (_data.has(id) or id==current):
				candidates.append(id)
	else:
		for id: String in CampaignLocations.SITES:
			if _allowed.has(id):
				candidates.append(id)
		for id: String in _allowed:
			if not candidates.has(id):
				candidates.append(id)
	for id: String in candidates:
		var index:=CampaignLocations.SITES.find(id)
		var prefix:="%d · "%(index+1) if index>=0 else ""
		_picker.add_item(prefix+ScenarioBriefing.title(id))
		_picker.set_item_metadata(_picker.item_count-1,id)
	_status.text=("Story route · recorded chapters and next encounter" if _story else "%d/%d available sites explored"%[CampaignLocations.count(data,candidates),candidates.size()])
	_map.visible=not _story
	_legend.visible=not _story
	if not candidates.has(_selected):
		_selected=current if candidates.has(current) else (candidates[0] if not candidates.is_empty() else "")
	_inspect(_selected)


func _inspect(id: String) -> void:
	_selected=id
	for i in _picker.item_count:
		if _picker.get_item_metadata(i)==id:
			_picker.select(i)
			break
	for i in _pins.size():
		var site: String=CampaignLocations.SITES[i]
		var pin:=_pins[i]
		pin.visible=_allowed.has(site)
		var visited:=int(_data.get(site,{}).get("visits",0))>0
		var face:=Color("a67d42") if visited else Color("305664")
		var border:=Color("f8e9b9") if site==id else Color("506875")
		pin.text=str(i+1)
		pin.tooltip_text=ScenarioBriefing.title(site)
		pin.add_theme_stylebox_override("normal",BattleTheme.panel(face,border,3))
		pin.add_theme_stylebox_override("hover",BattleTheme.panel(face.lightened(0.12),border,3))
		pin.add_theme_stylebox_override("pressed",BattleTheme.panel(face.darkened(0.12),border,3))
	if id.is_empty():
		_detail.text="No available destination."
	else:
		_detail.text="%s%s\n%s\n\n%s"%[ScenarioBriefing.title(id)," · Planned" if id==_current else "",CampaignLocations.description(_data.get(id,{})),ScenarioBriefing.description(id)]
	_plan.visible=not _story
	_plan.disabled=not _allowed.has(id)


func _choose() -> void:
	if not _story and _allowed.has(_selected):
		destination_selected.emit(_selected)
