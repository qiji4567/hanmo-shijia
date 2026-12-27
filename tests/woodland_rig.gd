extends SceneTree

const Rig = preload("res://atlas/woodland_rig.gd")
var failed := false

func check(ok:bool, why:String) -> void:
	if not ok:
		printerr(why)
		failed = true

func make_actor(wolf:bool,phase:float,juvenile:bool=false) -> Rig:
	var actor := Node3D.new()
	root.add_child(actor)
	var rig := Rig.new()
	actor.add_child(rig)
	rig.build(wolf,not wolf,phase,juvenile)
	return rig

func inspect_skin(rig:Rig) -> void:
	var n := rig.get_bone_count()
	check(n==27 and rig.find_bone("Withers")==26 and rig.skin.get_bind_count()==n,"Missing skeletal chain or skin")
	check(rig.animal.get_node(rig.animal.skeleton)==rig and rig.animal.skin==rig.skin,
		"Mesh has no skeleton binding")
	for i in n:
		var inverse := rig.skin.get_bind_pose(i)
		var rest := rig.get_bone_global_rest(i)
		check((rest*inverse).is_equal_approx(Transform3D.IDENTITY),"Incorrect inverse bind")
	var arrays := rig.animal.mesh.surface_get_arrays(0)
	var indices:PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var vertices:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var influences := {}
	var mixed := 0
	check(indices.size()==vertices.size()*4 and weights.size()==indices.size(),"Incomplete weights")
	for j in vertices.size():
		var weight := 0.
		var links := 0
		for k in 4:
			var index := 4*j+k
			if weights[index]<=0.: continue
			check(indices[index]>=0 and indices[index]<n,"Invalid joint")
			influences[indices[index]] = true
			weight += weights[index]
			links += 1
		check(absf(1.-weight)<.0001,"Unnormalized vertex")
		if links>1: mixed += 1
	check(influences.size()==n and mixed>500,"Expected blended neck, shoulder and leg sections")

func inspect_pose(rig:Rig) -> void:
	var nose := Vector3(.977,.966,0.) if rig.wolf else Vector3(1.033,1.382,0.)
	var tip := nose-rig.points[Rig.HEAD]
	rig.pose(0.,0.,0.,0.,0.)
	for i in 4:
		var paw := Rig.LEGS+Rig.JOINTS*i+3
		check(rig.get_bone_global_pose(paw).origin.distance_to(rig.points[paw])<.001,
			"Hoof or paw moved off the plane at rest")
	var front := Rig.LEGS+3
	var stand := rig.get_bone_global_pose(front).origin
	var step_start := rig.step
	rig.pose(.1,.1,.67,0.,0.)
	check(stand.distance_to(rig.get_bone_global_pose(front).origin)>.009 and rig.step!=step_start,
		"Distance travelled should move the feet")
	var step_end := rig.step
	rig.pose(.2,.1,0.,0.,0.)
	check(rig.step==step_end,"Standing feet continued to advance")
	var min_y := INF
	var max_y := -INF
	for i in 90:
		var t := .06*i
		rig.pose(t,0.,0.,0.,1.)
		var at := rig.get_bone_global_pose(Rig.HEAD)*tip
		min_y = minf(min_y,at.y)
		max_y = maxf(max_y,at.y)
	check(min_y>.025 and max_y<(.23 if rig.wolf else .13),"Feeding height outside range %f..%f"%[min_y,max_y])
	rig.pose(1.,0.,0.,1.,0.)
	var rest := rig.get_bone_global_pose(front).origin
	check(rest.y>.41 and ((rest.x>.60) if rig.wolf else (rest.x<.24)),"Resting posture must depend on species")
	for i in 100:
		rig.pose(.03*i,.03,7.3,0.,0.,1.)
		for j in rig.get_bone_count():
			check(rig.get_bone_global_pose(j).is_finite(),"Non-finite gallop")
	rig.pose(0.,0.,0.,0.,0.,0.,true)
	var dead := rig.get_bone_global_pose(Rig.HEAD)
	rig.pose(2.,.1,0.,0.,0.,0.,true)
	check(dead.is_equal_approx(rig.get_bone_global_pose(Rig.HEAD)),"Fallen animal still breathing")

func inspect_terrain(rig:Rig) -> void:
	var actor:Node3D = rig.get_parent()
	actor.rotation.y = .73
	actor.scale = Vector3.ONE*.79
	var flat := func(_at:Vector2): return 3.
	var slope := func(at:Vector2): return 3.+.078*at.x+.033*at.y
	var steep := func(at:Vector2): return 3.+16.*at.x
	actor.position = Vector3(0.,3.,0.)
	for terrain in [flat,slope]:
		rig.pose(1.,0.,0.,0.,0.,0.,false,terrain)
		for i in 4:
			var paw := Rig.LEGS+Rig.JOINTS*i+3
			var tip := rig.get_bone_global_pose(paw)*Vector3(.043,-.09,0.)
			var contact := actor.transform*tip
			var expected:float = terrain.call(Vector2(contact.x,contact.z))
			check(absf(contact.y-expected)<.001,"Rotated hoof missed sampled terrain")
	rig.pose(1.,0.,0.,0.,0.,0.,false,steep)
	for i in 4:
		var paw := Rig.LEGS+Rig.JOINTS*i+3
		var change := rig.get_bone_global_pose(paw).origin.y-rig.points[paw].y
		check(change>=-.056 and change<=.111,"Steep slope overextended a leg")
	rig.pose(1.,.01,0.,0.,0.,0.,false,flat)
	check(rig.hoof_delta[0]>0. and rig.hoof_delta[0]<.11,"Abrupt terrain edge was not smoothed")
	actor.position.x += 20.
	rig.pose(2.,.01,6.,0.,0.,0.,false,flat)
	for i in 4:
		var paw := Rig.LEGS+Rig.JOINTS*i+3
		check(rig.get_bone_global_pose(paw).origin.distance_to(rig.points[paw])<.001,
			"Teleport retained old slope or an artificial sprint")

func _initialize() -> void:
	call_deferred("run")

func inspect_pup(adult:Rig) -> void:
	var pup := make_actor(true,.48,true)
	inspect_skin(pup)
	var adult_mesh := adult.animal.mesh
	var young_mesh := pup.animal.mesh
	check(young_mesh!=adult_mesh,"Pup still uses adult proportions")
	var body := adult_mesh.get_aabb()
	var young := young_mesh.get_aabb()
	check(young.end.x<body.end.x-.06 and young.position.x>body.position.x+.11,
		"Expected a shorter pup muzzle and brush")
	var adult_data := adult_mesh.surface_get_arrays(0)
	var young_data := young_mesh.surface_get_arrays(0)
	var root_count:=[0,0,0,0]
	var joints:PackedInt32Array=young_data[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=young_data[Mesh.ARRAY_WEIGHTS]
	var tags:PackedVector2Array=young_data[Mesh.ARRAY_TEX_UV2]
	var widest:=0.
	for vertex in tags.size():
		if absf(tags[vertex].y-1.25)>.01:continue
		var link:=4*vertex
		if joints[link]>=Rig.LEGS:continue
		var leg:=int((joints[link+1]-Rig.LEGS)/Rig.JOINTS)
		check(joints[link]==(Rig.RIBS if leg<2 else Rig.PELVIS),"Upper leg follows the wrong trunk bone")
		if weights[link]<.6:continue
		root_count[leg]+=1
		widest=maxf(widest,absf(young_data[Mesh.ARRAY_VERTEX][vertex].z))
	print("Pup upper leg anchors ",root_count," max radius from midline ",widest)
	check(root_count.min()>=36 and widest<.145,"Upper leg root may protrude through the pup coat")
	for bone in [Rig.HEAD,Rig.LEGS+3]:
		var widths := []
		for arrays in [adult_data,young_data]:
			var max_z := 0.
			var vertices:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			for j in vertices.size():
				if indices[4*j]==bone: max_z = maxf(max_z,absf(vertices[j].z))
			widths.append(max_z)
		check(widths[1]>widths[0]+.01,"Expected wider pup head and paws")
	adult.pose(.3,0.,0.,1.,0.)
	pup.pose(.3,0.,0.,1.,0.)
	for i in adult.get_bone_count():
		check(pup.get_bone_global_pose(i).is_equal_approx(adult.get_bone_global_pose(i)),
			"Pup proportions changed resting animation")
	pup.set_appearance(false)
	check(pup.animal.mesh==adult_mesh,"Mature wolf failed to return to shared adult shape")
	pup.get_parent().free()

func run() -> void:
	for wolf in [false,true]:
		var a := make_actor(wolf,.48)
		var b := make_actor(wolf,3.18)
		check(a.animal.mesh==b.animal.mesh and a.coat!=b.coat,"Expected shared mesh, distinct markings")
		inspect_skin(a)
		inspect_pose(a)
		if wolf: inspect_pup(a)
		if not wolf:
			inspect_terrain(a)
			a.set_appearance(false,true)
			check(a.animal.mesh!=b.animal.mesh,"Fawn still wearing antlers")
			a.set_appearance(true)
			check(a.animal.mesh==b.animal.mesh,"Stag mesh did not return")
		a.get_parent().free()
		b.get_parent().free()
	if not failed: print("PASS woodland skin weights, binding, gait, hoof terrain, grazing, rest, wolf pup, antlers and fallen state")
	quit(1 if failed else 0)
