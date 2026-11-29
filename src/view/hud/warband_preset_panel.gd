class_name WarbandPresetPanel
extends VBoxContainer
## Explicit load/save controls. Loading changes only the unsaved draft.
signal changed
var draft: WarbandDraft
var _slots: OptionButton
var _name: LineEdit
var _detail: Label
var _load: Button
var _save: Button
var _presets: Dictionary={}


func setup(value: WarbandDraft) -> void:
	draft=value
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	var col:=WorkshopUI.scroll(self)
	WorkshopUI.label(col,"ROSTER PRESETS",30,WorkshopUI.GOLD)
	WorkshopUI.label(col,"Save a starting roster for reuse in this warband slot. Loading replaces the workshop draft only. Your campaign and saved battles are not changed.",22)
	_slots=OptionButton.new()
	_slots.custom_minimum_size.y=60
	col.add_child(_slots)
	_slots.item_selected.connect(func(_i: int) -> void: _inspect())
	_name=LineEdit.new()
	_name.max_length=32
	_name.placeholder_text="Preset name"
	_name.custom_minimum_size.y=60
	col.add_child(_name)
	_name.text_changed.connect(func(_v: String) -> void: _buttons())
	_detail=WorkshopUI.label(self,"",22,WorkshopUI.MUTED)
	_load=WorkshopUI.button(col,"Load into draft",_apply)
	_load.custom_minimum_size.y=60
	_save=WorkshopUI.button(self,"Save current draft",_store,true)
	_save.custom_minimum_size.y=60


func refresh() -> void:
	var selected:=maxi(0,_slots.selected)
	_presets=WarbandPresets.read()
	_slots.clear()
	for i in WarbandPresets.COUNT:
		var row: Dictionary=_presets.get(str(i),{})
		_slots.add_item("%d · %s"%[i+1,str(row.get("name","Empty preset"))])
	_slots.select(selected)
	_inspect()


func _inspect() -> void:
	var row: Dictionary=_presets.get(str(_slots.selected),{})
	_name.text=str(row.get("name",draft.wizard_name))
	_detail.text="Empty preset" if row.is_empty() else WarbandPresets.description(row)
	_buttons()


func _buttons() -> void:
	if _load==null or _save==null:
		return
	var exists:=_presets.has(str(_slots.selected))
	_load.disabled=not exists
	_save.disabled=_name.text.strip_edges().is_empty() or not draft.errors().is_empty()
	_save.text="Replace selected preset" if exists else "Save current draft"


func _apply() -> void:
	if WarbandPresets.apply(_slots.selected,draft):
		_detail.text="Loaded into unsaved draft. Review and save the warband when ready."
		changed.emit()
	else:
		_detail.text="Cannot load: preset is invalid or requires disabled content."


func _store() -> void:
	if WarbandPresets.store(_slots.selected,_name.text,draft):
		refresh()
	else:
		_detail.text="Could not save preset."
