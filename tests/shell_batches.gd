extends SceneTree
const City=preload("res://atlas/city_architecture.gd")
const LOD=preload("res://atlas/mesh_lod.gd")
func _initialize():run.call_deferred()

func run():
	var city:=City.new()
	var scene:=Node3D.new()
	root.add_child(scene)
	city.build(scene,190,"洛阳",null,city.Places.Rank.CAPITAL,city.CityLayout.make(city.Places.Rank.CAPITAL,true))
	var expected:={}
	var source:=[]
	var gpu:=DisplayServer.get_name()!="headless"
	var original:=0
	for key:String in city._batches:
		var parts:=key.split("/")
		if parts.size()>2:continue
		original+=1
		var shape:String=parts[1]
		if shape=="pole" and parts[0] in ["linen","indigo","madder"]:shape="cloth_roll"
		for batch in City.shell_groups(city._batches[key],shape,true):source.append(batch)
		for pose:Transform3D in city._batches[key]:
			var id:=[city._materials[parts[0]],city._shapes[shape],pose]
			expected[id]=expected.get(id,0)+1
	var rigid:CylinderMesh=city._shapes.pole
	var cloth:CylinderMesh=city._shapes.cloth_roll
	assert(rigid.rings==0 and cloth.rings>0 and rigid.get_aabb()==cloth.get_aabb())
	assert(rigid.get_faces().size()==48*3 and rigid.radial_segments==cloth.radial_segments)
	var groups:={}
	var total:=0
	for node in scene.get_children():
		if not node.has_meta("city_shell"):continue
		var poses:Array=source[groups.size()]
		groups[node]=true
		var mm:MultiMesh=node.multimesh
		assert(poses.size()==mm.instance_count)
		# Dummy rendering stores no per-instance transform buffer. Also run
		# with a viewport to verify every uploaded transform by readback.
		for i in mm.instance_count:
			var pose:Transform3D=mm.get_instance_transform(i) if gpu else poses[i]
			var id:=[node.material_override,mm.mesh,pose]
			assert(expected.get(id,0)>0)
			expected[id]-=1
			assert(node.custom_aabb.encloses(pose*mm.mesh.get_aabb()))
			total+=1
	assert(groups.size()>original)
	assert(expected.values().all(func(v):return v==0))
	for close in [true,false,true]:
		LOD.present_multimesh(groups,close)
		for node in groups:assert(node.visibility_range_end==0. and not node.has_meta("runtime_lod"))
	print("GPU readback ",gpu," shells ",original," to ",groups.size()," instances ",total)
	scene.free()
	print("PASS all capital transforms, meshes, materials, bounds, straight poles and flexible bolts retained")
	quit()
