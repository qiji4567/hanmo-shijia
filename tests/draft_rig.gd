extends SceneTree
const Party = preload("res://atlas/road_party.gd")
const Rig = preload("res://atlas/draft_rig.gd")
var failed := false

func check(ok:bool, message:String) -> void:
	if not ok:
		printerr(message)
		failed = true

func inspect_skin(rig:Rig) -> void:
	var n := rig.get_bone_count()
	check(n==26 and rig.skin.get_bind_count()==n,"Expected independent ears, neck, tail and leg chains")
	for i in n:
		check((rig.get_bone_global_rest(i)*rig.skin.get_bind_pose(i)).is_equal_approx(Transform3D.IDENTITY),
			"Incorrect inverse bind for "+rig.get_bone_name(i))
	var arrays := rig.animal.mesh.surface_get_arrays(0)
	var weights:PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var bones:PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var seen := {}
	var joints := 0
	for j in arrays[Mesh.ARRAY_VERTEX].size():
		var total := 0.
		var links := 0
		for k in 4:
			var i:int = j*4+k
			if weights[i]<=0.: continue
			seen[bones[i]] = true
			total += weights[i]
			links += 1
		if links>1: joints += 1
		check(absf(total-1.)<.0001,"Incorrect weights")
	check(seen.size()==n and joints>500,"Skin needs blended cross-sections and every joint")

func inspect_activity(party:Party) -> void:
	var rig := party.draft
	var foot := Rig.LEGS+3
	var before := rig.get_bone_global_pose(foot)
	party.pose(3.42,true,true,"挽车")
	party._update_equid(.07,12.)
	var after := rig.get_bone_global_pose(foot)
	check(before.origin.distance_to(after.origin)>.025,"No travel-driven stride")
	party._update_equid(.35,12.)
	check(after.is_equal_approx(rig.get_bone_global_pose(foot)),"Legs stepped at unchanged distance")
	var muzzle := Vector3(1.239,1.628,0.) if party.donkey else Vector3(1.318,1.69,0.)
	var tip := muzzle-rig.points[Rig.HEAD]
	for action in ["饮水","吃草料","嚼草歇脚","卸轭吃草"]:
		party.pose(3.42,false,true,action)
		for i in 50:
			party._update_equid(.05,12.)
			if i<31: continue
			var y := (rig.get_bone_global_pose(Rig.HEAD)*tip).y
			check(y>.078 and y<.158,"Muzzle out of reach at "+action+" y="+str(y))
	for i in 4:
		var paw := Rig.LEGS+i*4+3
		check(rig.get_bone_global_pose(paw).origin.distance_to(rig.points[paw])<.001,
			"Hooves moved during care")
	party.pose(3.42,false,true,"宿歇")
	for i in 25: party._update_equid(.1,12.)
	var pose := rig.get_bone_global_pose(Rig.RIBS)
	party._update_equid(.21,12.)
	check(not pose.is_equal_approx(rig.get_bone_global_pose(Rig.RIBS)),"Rib cage forgot to breathe")
	check((rig.get_bone_global_pose(Rig.HEAD)*tip).y>1.,"Head failed to lift after drinking")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var horse:Mesh
	for kind in ["行人","马车","驴车"]:
		var party := Party.new()
		root.add_child(party)
		party.build(kind)
		party.exposure(1,{"foliage_season":3,"wetness":.73})
		party.pose(3.,true,true,"挽车")
		party.set_cargo("陶器",11)
		camera.position = Vector3(0.,0.,67.)
		party._process(.01)
		check(not party.draft,"Distant observer created a skeleton")
		if kind=="行人":
			party.free()
			continue
		var cargo := party.load_bags.mesh
		var driver := party.driver
		var wheel := party.wheels[0]
		camera.position = Vector3(0.,0.,31.)
		party._process(.01)
		var rig := party.draft
		check(rig and rig.visible and not party.neck.visible and not party.far_animal.visible,
			"Close view did not switch to skeletal rendering")
		check(rig.basis.x.is_equal_approx(Vector3.BACK),"Equid did not face down the shafts")
		check(party.driver==driver and wheel.visible and party.load_bags.visible and party.load_bags.mesh==cargo,
			"View switch affected driver, wheels or cargo")
		check(rig.last_season==3 and rig.last_wet==7 and rig.guard.material_override==rig.coat,
			"Regional winter and rain did not reach the near animal")
		party.exposure(1,{"wetness":1.,"wind":Vector2(4.,-2.)})
		check(rig.coat.get_shader_parameter("coat_wind")==Vector2(4.,-2.),"Draft coat lost crosswind")
		check(rig.coat.get_shader_parameter("winter")==0. and rig.coat.get_shader_parameter("soaked")==1.,
			"The active coat did not follow seasonal change")
		inspect_skin(rig)
		inspect_activity(party)
		party._update_equid(.05,37.*37.)
		check(rig.visible,"Lost the near animal within hysteresis margin")
		party._update_equid(.05,42.*42.)
		check(not rig.visible and party.neck.visible and party.hooves[0].visible and party.far_animal.visible,
			"Far geometry failed to return")
		party.exposure(0,{"wetness":0.})
		party._update_equid(.05,23.*23.)
		check(rig.last_season==0 and rig.last_wet==0 and rig.last_wind==Vector2.ZERO,"Old wet coat survived reentry")
		check(party.draft==rig,"Replaced an existing skeleton")
		if kind=="马车":
			horse = rig.animal.mesh
		else:
			check(horse!=rig.animal.mesh and horse.get_aabb().end.x>rig.animal.mesh.get_aabb().end.x+.05,
				"Donkey needs a distinct short muzzle")
		party.free()
	camera.free()
	if not failed: print("PASS equid skin, travel, rest, watering, feeding, horse/donkey shape, LOD and cart preservation")
	quit(1 if failed else 0)
