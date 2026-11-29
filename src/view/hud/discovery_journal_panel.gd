class_name DiscoveryJournalPanel
extends VBoxContainer
## Read-only reference. Only one miniature is created, on explicit request.
var _category: OptionButton
var _filter: LineEdit
var _entries: OptionButton
var _count: Label
var _detail: Label
var _art: TextureRect
var _preview_button: Button
var _portrait: MiniaturePortrait
var _db: FigureDb
var _data: Dictionary={}
var _journal: Dictionary={}
var _catalog: Dictionary={}
var _spells: Dictionary={}
var _selected: String=""
const CATEGORIES:=["creatures","items","spells"]


func _ready() -> void:
	WorkshopUI.label(self,"THE WIZARD'S JOURNAL",29,WorkshopUI.GOLD)
	WorkshopUI.label(self,"A record of the creatures, relics and magic encountered by your warband.",20,WorkshopUI.MUTED)
	_category=OptionButton.new()
	for title in ["Bestiary","Relics & supplies","Spell discoveries"]:
		_category.add_item(title)
	add_child(_category)
	_category.item_selected.connect(func(_index: int) -> void:
		_selected=""
		_rebuild())
	_filter=LineEdit.new()
	_filter.placeholder_text="Search discovered entries"
	_filter.custom_minimum_size.y=56
	add_child(_filter)
	_filter.text_changed.connect(func(_value: String) -> void: _rebuild())
	_count=WorkshopUI.label(self,"",20,WorkshopUI.MUTED)
	_entries=OptionButton.new()
	_entries.fit_to_longest_item=false
	_entries.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_entries.custom_minimum_size.y=56
	add_child(_entries)
	_entries.item_selected.connect(func(index: int) -> void:
		_selected=str(_entries.get_item_metadata(index))
		_show_entry())
	_art=TextureRect.new()
	_art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art.custom_minimum_size.y=100
	add_child(_art)
	_detail=WorkshopUI.label(self,"",23)
	_preview_button=WorkshopUI.button(self,"View creature miniature",_show_model)
	_preview_button.hide()


func refresh(data: Dictionary,db: FigureDb) -> void:
	_db=db
	_data=data
	_journal=CampaignDiscoveries.snapshot(data)
	_catalog=CampaignInventory.catalog()
	_spells=SpellReference.catalog()
	_rebuild()


func _kind() -> String:
	return str(CATEGORIES[maxi(0,_category.selected)])


func _name(id: String,kind: String) -> String:
	if kind=="creatures":
		return _db.get_def(id).name if _db.available(id) else id.replace("_"," ").capitalize()
	var catalog:=_catalog if kind=="items" else _spells
	return str(catalog.get(id,{}).get("name",id.replace("_"," ").capitalize()))


func _permitted(id: String,kind: String) -> bool:
	match kind:
		"creatures":
			return _db.available(id)
		"items":
			return _catalog.has(id) and _db.content_profile.item_allowed(id)
		"spells":
			return _spells.has(id) and _db.content_profile.allows("spells",id)
	return false


func _rebuild() -> void:
	if _db==null:
		return
	var kind:=_kind()
	var known: Dictionary=_journal.get(kind,{})
	var ids: Array[String]=[]
	var discovered:=0
	var query:=_filter.text.strip_edges().to_lower()
	for id: String in known:
		if not _permitted(id,kind):
			continue
		discovered+=1
		if query.is_empty() or _name(id,kind).to_lower().contains(query):
			ids.append(id)
	ids.sort_custom(func(a: String,b: String) -> bool: return _name(a,kind)<_name(b,kind))
	_entries.clear()
	for id in ids:
		_entries.add_item(_name(id,kind))
		_entries.set_item_metadata(_entries.item_count-1,id)
	if not ids.has(_selected):
		_selected=ids[0] if not ids.is_empty() else ""
	if not _selected.is_empty():
		_entries.select(ids.find(_selected))
	_count.text="%d discovered · %d shown"%[discovered,ids.size()]
	_entries.disabled=ids.is_empty()
	_show_entry()


func _show_entry() -> void:
	if is_instance_valid(_portrait):
		_portrait.hide()
	_art.hide()
	_preview_button.hide()
	if _selected.is_empty():
		_detail.text="No matching discoveries. Continue exploring or change the search."
		return
	var id:=_selected
	var kind:=_kind()
	var entry: Dictionary=_journal[kind][id]
	match kind:
		"creatures":
			var f:=_db.get_def(id)
			var traits: Array[String]=[]
			for trait_id in f.traits:
				traits.append(trait_id.replace("_"," ").capitalize())
			_detail.text="%s\n%d expeditions · %d figures recorded · %d defeated by your warband\n\nM %d″  F %+d  S %+d  A %d  W %+d  H %d\nTraits: %s\nBase profile; actual battle effects may differ."%[f.name,int(entry.get("expeditions",0)),int(entry.get("figures",0)),int(entry.get("defeated",0)),f.move,f.fight,f.shoot,f.armour,f.will,f.health,", ".join(traits) if not traits.is_empty() else "None"]
			_preview_button.show()
		"items":
			var info: Dictionary=_catalog[id]
			var counts:=CampaignDiscoveries.item_counts(_data)
			var held:=int(counts.get(id,0))
			_art.texture=ActionArt.ICONS["items"]
			if id.begins_with("scroll_") or id.begins_with("grimoire_"):
				var spell:=id.trim_prefix("scroll_").trim_prefix("grimoire_")
				_art.texture=ActionArt.school(str(_spells.get(spell,{}).get("school","")))
			elif str(info.get("type","")) in ["shield","light_armour","heavy_armour"]:
				_art.texture=ActionArt.ICONS["shield"]
			elif str(info.get("type","")) in ["hand_weapon","two_handed","dagger"]:
				_art.texture=ActionArt.ICONS["fight"]
			elif str(info.get("type","")) in ["bow","crossbow"]:
				_art.texture=ActionArt.ICONS["shoot"]
			_art.show()
			var bonuses: Array[String]=[]
			for key: String in info.get("bonus",{}):
				bonuses.append("%s %s"%[key.replace("_"," ").capitalize(),str(info["bonus"][key])])
			_detail.text="%s\nFirst recorded: expedition %d · %s\nPurchase: %s · Sell: %d gc"%[_name(id,kind),int(entry.get("first_game",0)),"%d in inventory"%held if held>0 else "No longer held",("%d gc"%int(info.get("buy",0))) if int(info.get("buy",0))>0 else "Not sold",int(info.get("sell",0))]
			if not bonuses.is_empty():
				_detail.text+="\nBonuses: "+", ".join(bonuses)
			var description:=str(info.get("description",info.get("effect","")))
			if not description.is_empty():
				_detail.text+="\n\n"+description
			if not info.get("live",true):
				_detail.text+="\nEffect not fully implemented."
		"spells":
			var info: Dictionary=_spells[id]
			_art.texture=ActionArt.school(str(info.get("school","")))
			_art.show()
			var known: Dictionary=_data.get("spells",{})
			_detail.text="%s\n%s\n%d successful casts / %d attempts\n\n%s"%[_name(id,kind),ActionArt.spell_details(info,int(known.get(id,info.get("number",0)))),int(entry.get("successes",0)),int(entry.get("attempts",0)),SpellReference.text(id)]


func _show_model() -> void:
	if _kind()!="creatures" or _selected.is_empty() or not _db.available(_selected):
		return
	if not is_instance_valid(_portrait):
		_portrait=MiniaturePortrait.new()
		_portrait.tight_frame=true
		_portrait.custom_minimum_size.y=240
		add_child(_portrait)
	_portrait.show()
	var f:=Figure.new(0,_db.get_def(_selected),-1,Vector2.ZERO,_db.unarmed())
	_portrait.set_figure(f,Color("9da9b5"))
