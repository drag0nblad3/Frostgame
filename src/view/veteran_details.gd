class_name VeteranDetails
extends RefCounted
## Attach tiny cosmetic details after loading baked geometry. This preserves
## existing baked-cache signatures and does not modify shared resources.
static func signature(f: Figure) -> String:
	return "%d:%d:%d"%[int(f.injury_types.get("lost_eye",0)),int(f.injury_types.get("smashed_jaw",0)),mini(2,f.survived_knockouts)]


static func decorate(model: Node3D,f: Figure) -> void:
	if f.campaign_id<0:
		return
	var head:=model.get_node_or_null("Head") as Node3D
	if head==null:
		return
	var detail:=Node3D.new()
	detail.name="VeteranDetails"
	head.add_child(detail)
	if int(f.injury_types.get("lost_eye",0))>0:
		var patch:=MiniatureFactory.sphere(detail,Vector3(-0.036,0.135,-0.175),Vector3(0.083,0.062,0.033),Color("382c27"))
		patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		MiniatureFactory.box(detail,Vector3(0.035,0.14,-0.16),Vector3(0.20,0.015,0.015),Color("382c27"))
	if int(f.injury_types.get("smashed_jaw",0))>0:
		var scar:=MiniatureFactory.box(detail,Vector3(0.068,0.043,-0.169),Vector3(0.016,0.073,0.012),Color("96594e"))
		scar.rotation.z=-0.55
	if f.survived_knockouts>0:
		var scar:=MiniatureFactory.box(detail,Vector3(0.079,0.09,-0.156),Vector3(0.012,0.055,0.009),Color("a36d5d"))
		scar.rotation.z=0.7
	if detail.get_child_count()==0:
		detail.free()
	else:
		MiniatureBatch.bake(detail)
