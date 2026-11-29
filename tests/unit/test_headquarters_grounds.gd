extends TestCase


func test_ground_art_only_reflects_owned_facilities() -> void:
	var data: Dictionary={"base":"tower","resources":["kennel","celestial_telescope","not_a_resource"],"gold":240}
	var original:=data.duplicate(true)
	check_eq(HeadquartersGrounds.installed(data),["kennel","celestial_telescope"])
	var art:=HeadquartersGrounds.svg(data)
	check(art.contains(HeadquartersGrounds.MOTIFS["kennel"]))
	check(art.contains(HeadquartersGrounds.MOTIFS["celestial_telescope"]))
	check(not art.contains(HeadquartersGrounds.MOTIFS["crystal_ball"]))
	check_eq(data,original)
	data["base"]=""
	check(HeadquartersGrounds.installed(data).is_empty())
	check(not HeadquartersGrounds.svg(data).contains(HeadquartersGrounds.MOTIFS["kennel"]))


func test_every_resource_has_distinct_renderable_art() -> void:
	var ids:=HeadquartersGrounds.SLOTS
	for id in BaseResources.catalog():
		check(ids.has(id),"facility has a grounds slot")
		check(HeadquartersGrounds.MOTIFS.has(id))
	var data: Dictionary={"base":"library","resources":ids.duplicate(),"gold":400,"units":[{"dead":true}]}
	var image:=Image.new()
	check_eq(image.load_svg_from_string(HeadquartersGrounds.svg(data)),OK)
	check_eq(image.get_size(),Vector2i(480,160))
	check_eq(HeadquartersGrounds.stage(data),"Established stronghold")


func test_cache_key_only_changes_for_visible_state() -> void:
	var d: Dictionary={"base":"inn","resources":[],"gold":199,"games":1}
	var key:=HeadquartersGrounds.signature(d)
	d["games"]=2
	d["gold"]=100
	check_eq(HeadquartersGrounds.signature(d),key)
	d["gold"]=200
	check(HeadquartersGrounds.signature(d)!=key)
	key=HeadquartersGrounds.signature(d)
	d["resources"].append("scriptorium")
	check(HeadquartersGrounds.signature(d)!=key)
	check_eq(HeadquartersGrounds.stage(d),"Occupied hideout")
	d["units"]=[{"dead":true},{"dead":false}]
	check_eq(HeadquartersGrounds.losses(d),1)
	check(HeadquartersGrounds.summary(d).contains("1 recorded roster losses"))
