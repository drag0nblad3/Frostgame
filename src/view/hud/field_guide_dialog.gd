class_name FieldGuideDialog
extends ExpeditionScreen
## Read-only, shared reference accessible without instantiating a battle.
var _topics: ItemList
var _index := 0
var _split: BoxContainer
var _body: RichTextLabel
var _pages: Array[Dictionary]=[]
var _heading: Label
var _search: LineEdit
var _visible_indices: Array[int]=[]
var _empty: Label


func _ready() -> void:
	build("FIELD GUIDE","Return",navigate_back)
	title="Field guide"
	subtitle.text="Rules, controls and scenario reference"
	_split=BoxContainer.new()
	_split.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_split.add_theme_constant_override("separation",12)
	body.add_child(_split)
	var topic_column:=WorkshopUI.column(_split)
	topic_column.size_flags_stretch_ratio=0.9
	_search=LineEdit.new()
	_search.placeholder_text="Find rules or spells…"
	_search.custom_minimum_size.y=58
	topic_column.add_child(_search)
	_empty=WorkshopUI.label(topic_column,"No matching topics",20,WorkshopUI.MUTED)
	_empty.hide()
	_topics=ItemList.new()
	_topics.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_topics.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_topics.size_flags_stretch_ratio=0.9
	_topics.custom_minimum_size.y=135
	_topics.add_theme_font_size_override("font_size",24)
	_topics.add_theme_constant_override("v_separation",17)
	topic_column.add_child(_topics)
	var col := WorkshopUI.column(_split)
	col.size_flags_stretch_ratio=2.2
	for block in FieldGuide.OVERVIEW.split("\n\n",false):
		var lines := block.split("\n",false,1)
		if lines.size()==2:
			_pages.append({"title":lines[0].capitalize(),"text":lines[1]})
	_pages.append({"title":"Tactical controls","text":"Tap a legal movement destination to preview its path; drag or tap to adjust, Undo to cancel, Confirm to commit. Maneuvers suggest reachable positions. Check sight and Threats inspect the draft, without resolving actions. Threats are estimates, not legal attack predictions. Ruler measures straight, horizontal and vertical distance between two points; change floors to measure elevation. Group planning stores destinations without spending actions. Standing orders offer one suggested action, never compulsory. A combined move and follow-up stops if movement changes the situation or reveals a reaction."})
	_pages.append({"title":"Warbands & campaign","text":"Create and save a wizard, spellbook and recruits from the home screen. Select the warband slot before starting a battle. Each slot keeps separate campaign and battle progress. Starting rosters have a 400 gc budget, up to eight soldiers and up to four specialists. Apprentice recruitment costs 100 gc. Campaign headquarters handles recruitment, treasure, injuries, equipment, experience and improvements."})
	_pages.append({"title":"Scenarios","text":"Choose a battlefield from New Skirmish. Each scenario has its own treasure and special rules. Read its briefing before playing. The Scenarios section below describes the current digital implementation."})
	var profile := WarbandSlots.content_profile()
	if profile.enabled.has("red_king") and profile.allows("campaigns","red_king"):
		_pages.append({"title":"The Red King campaign","text":"Select the book under Rulebook content on Home. Start its ordered storyline in a fresh campaign. The Expedition page shows the next encounter and any departure blockers. Resolve treasure, prepare rituals, recruit and assign gear before leaving. The optional Veil and rescue-linked Mindscape can be skipped. In Act III, regular hiring and the base are unavailable; roll replacements and carry or discard new loot. The chronicle shows chapter progress."})
		_pages.append({"title":"Red King equipment","text":"Select an item in Equipment to read its implemented effects and available recipients. Artefacts must be studied before equipping; some items require a permanent spell or animal binding. Look for contextual battle actions and preparation options. Equipment in a sealed vault or carried by separated figures cannot be reassigned until reconciliation."})
	_pages.append({"title":"Casting and resistance","text":"Cast uses one action. Roll d20 against your known casting number; apprentices take −2. Equipment, wounds, words and scenario effects may modify the roll. After rolling, you may spend available power or Health to improve the result, normally up to 18. Successful casting results are normally at least 14. Failed casts short by 5–9 cause 1 damage, 10–19 cause 2, and 20 or more cause 5. An opposed shooting attack or a Will resistance test can still prevent the spell from affecting its target. Rituals use no Health empowerment. The spell chapters describe the current digital implementation; individual scenarios and equipment can change targeting or effects."})
	_pages.append_array(SpellReference.guide_pages(SpellReference.catalog(),profile))
	for id: String in ScenarioBriefing.available_entries(profile):
		_pages.append({"title":ScenarioBriefing.title(id),"text":ScenarioBriefing.description(id)})
	_heading=Label.new()
	_heading.add_theme_font_size_override("font_size",34)
	_heading.add_theme_color_override("font_color",WorkshopUI.GOLD)
	_heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_heading)
	_body=RichTextLabel.new()
	_body.fit_content=false
	_body.scroll_active=true
	_body.add_theme_font_size_override("normal_font_size",27)
	_body.add_theme_constant_override("line_separation",10)
	_body.add_theme_constant_override("line_separation",7)
	_body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	col.add_child(_body)
	var row := HBoxContainer.new()
	col.add_child(row)
	var prev := Button.new()
	prev.text="Previous"
	prev.custom_minimum_size.y=64
	prev.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(prev)
	prev.pressed.connect(_step.bind(-1))
	var next := Button.new()
	next.text="Next"
	next.custom_minimum_size.y=64
	next.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(next)
	next.pressed.connect(_step.bind(1))
	_topics.item_selected.connect(_select_visible)
	_search.text_changed.connect(_filter)
	_filter("")


func open(close_label: String="Close",topic: String="") -> void:
	action.text=close_label
	if not topic.is_empty():
		_search.set_text("")
		_filter("")
		var index:=GuideNavigation.find_title(_pages,topic)
		if index>=0:
			_show(index)
	show_screen()


func _reflow() -> void:
	if _split!=null:
		_split.vertical=size.x<size.y


func _show(index: int) -> void:
	if index<0 or index>=_pages.size():
		return
	_index=index
	var visible_index:=_visible_indices.find(index)
	if visible_index>=0:
		_topics.select(visible_index)
		_topics.ensure_current_is_visible()
	_heading.text=str(_pages[index]["title"])
	_body.text=str(_pages[index]["text"])
	_body.scroll_to_line(0)


func _filter(query: String) -> void:
	_topics.clear()
	_visible_indices.clear()
	for i in _pages.size():
		if GuideNavigation.matches(_pages[i],query):
			_visible_indices.append(i)
			_topics.add_item(str(_pages[i]["title"]))
	_empty.visible=_visible_indices.is_empty()
	if _visible_indices.is_empty():
		_heading.text="No matching reference"
		_body.text="Try a spell name, rule, scenario or shorter search."
		return
	_show(_index if _visible_indices.has(_index) else _visible_indices[0])


func _select_visible(index: int) -> void:
	if index>=0 and index<_visible_indices.size():
		_show(_visible_indices[index])


func _step(direction: int) -> void:
	if _visible_indices.is_empty():
		return
	var i:=_visible_indices.find(_index)
	_select_visible(posmod(maxi(0,i)+direction,_visible_indices.size()))
