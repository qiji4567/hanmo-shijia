extends SceneTree

const Wardrobe = preload("res://atlas/wardrobe.gd")
const ResidentHead = preload("res://atlas/resident_head.gd")
var failed:=false

func check(ok:bool,message:String)->void:
	if not ok:
		failed=true
		printerr(message)

func _initialize()->void: call_deferred("run")

func run()->void:
	var thin:=ResidentHead.body_metrics({"age":32,"variant":0,"form":0},"书吏")
	var heavy:=ResidentHead.body_metrics({"age":32,"variant":0,"form":2},"脚夫")
	var woman:=ResidentHead.body_metrics({"age":32,"variant":1,"form":1},"织工")
	var child:=ResidentHead.body_metrics({"age":8,"variant":0,"form":1},"孩童")
	check(heavy.mass>thin.mass and heavy.waist>thin.waist,"Heavy and thin adults must keep different waist mass")
	check(heavy.limb>thin.limb,"A porter must keep thicker limbs than a clerk")
	check(woman.hip>woman.shoulder and woman.hip>thin.hip,"Adult women must keep a wider hip than shoulder line")
	check(thin.shoulder>woman.shoulder,"Adult men must keep a wider shoulder line")
	check(child.limb<thin.limb,"Children must keep slimmer limbs than adults")
	var town=preload("res://atlas/townsfolk.gd").new()
	var ground=preload("res://atlas/district_land.gd").new()
	root.add_child(town)
	ground.build(190,100.)
	town.build("洛阳",ground)
	var actor:Node3D=town.people[0][0]
	var head:Node3D=actor.get_meta("head")
	var face:MeshInstance3D=head.get_node_or_null("Face")
	check(face!=null and head.get_node_or_null("Hair")!=null,
		"Near residents must keep a sculpted face and hair")
	check(actor.has_meta("body") and Wardrobe.motion_value(face,&"smile")!=null,
		"Near residents must keep stored body metrics and a resting expression")
	var other_face:MeshInstance3D=town.people[1][0].get_meta("head").get_node("Face")
	var smile_before:float=Wardrobe.motion_value(face,&"smile")
	ResidentHead.express(face,town.assignments[0].profile,true)
	check(Wardrobe.motion_value(face,&"speech")==1. and Wardrobe.motion_value(face,&"smile")>=smile_before,
		"Conversation must open speech and keep a readable expression")
	check(Wardrobe.motion_value(other_face,&"speech")==0.,"An adjacent resident must not speak with the selected actor")
	ResidentHead.express(face,town.assignments[0].profile,false)
	check(Wardrobe.motion_value(face,&"speech")==0.,"Idle faces must close speech")
	var seen:=false
	for i in town.people.size():
		var other:Node3D=town.people[i][0]
		if other.get_meta("body").mass!=actor.get_meta("body").mass or other.get_meta("body").shoulder!=actor.get_meta("body").shoulder:
			seen=true
			break
	check(seen,"Luoyang street actors must not all share one body shape")
	# Release the isolated cast before loading another copy of Luoyang.
	town.free()
	ground.free()
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.visit(0)
	var city=atlas.district
	city.street()
	await physics_frame
	city.toggle_third_person()
	city.refresh_camera()
	var walker_head:Node3D=city.walker_body.get_node_or_null("HanRig/Head")
	if walker_head==null:
		walker_head=city.walker_body.find_child("Head",true,false)
	check(walker_head!=null and walker_head.get_node_or_null("Face")!=null and walker_head.get_node_or_null("Hair")!=null,
		"Third-person walker must show the same sculpted head")
	# Let the normal scene shutdown release the live viewport after it draws.
	await process_frame
	await process_frame
	if not failed: print("PASS resident faces, expressions, body metrics and walker head")
	quit(1 if failed else 0)
