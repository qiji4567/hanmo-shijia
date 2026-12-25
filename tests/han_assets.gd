extends SceneTree

const MeshLod = preload("res://atlas/mesh_lod.gd")
const Pathing = preload("res://atlas/post_path.gd")
const Synthesis = preload("res://atlas/weather_synthesis.gd")
var failed:=false

func check(ok:bool,message:String)->void:
	if not ok:
		failed=true
		printerr(message)

func _initialize()->void: call_deferred("run")

func run()->void:
	check(MeshLod.choose_band(8.,0)==0,"Near street distance must stay in LOD0")
	check(MeshLod.choose_band(14.,0)==0,"LOD0 must keep hysteresis until the leave distance")
	check(MeshLod.choose_band(18.,0)==1,"Leaving LOD0 must step to LOD1")
	check(MeshLod.choose_band(11.,1)==0,"Returning inside LOD0 enter distance must restore fine detail")
	check(MeshLod.choose_band(50.,1)==1,"LOD1 must hold through its leave margin")
	check(MeshLod.choose_band(130.,2)==2,"LOD2 must hold through its leave margin")
	check(MeshLod.choose_band(160.,2)==3,"Far distances must drop upgraded near meshes")
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.visit(0)
	var city=atlas.district
	check(city.slice_detail!=null and city.get_node_or_null("SliceDetail")!=null,"Luoyang must load the upgraded south-gate and market detail")
	check(city.slice_detail.get_node_or_null("SouthGateDetail")!=null,"South gate detail must be present")
	check(city.slice_detail.get_node_or_null("BakeryStoveDetail")!=null,"Bakery stove detail must be present")
	city.street()
	await physics_frame
	city.toggle_third_person()
	city.refresh_camera()
	check(city.walker_body.get_node_or_null("HanRig") is Skeleton3D,"Third-person walker must show a Skeleton3D body")
	var posed:Skeleton3D=city.walker_body.skeleton
	city.walker_body.present(true,.2,0.,false)
	var thigh:=posed.find_bone("LeftUpperLeg")
	check(thigh>=0 and posed.get_bone_pose_rotation(thigh) != Quaternion.IDENTITY,"Walking must pose the walker skeleton")
	city.present(.05,{"kind":0,"precip":0.,"temp":17.,"wind":Vector2(2.,0.),"cloud":.2,"wetness":0.,"snow":0.,"humidity":.4,"fog":.1,"daylight":1.},"春","晴",10.)
	var shell_batches:=0
	for node in city.find_children("*","MultiMeshInstance3D",true,false):
		var group:=node as MultiMeshInstance3D
		if not group.has_meta("city_shell"): continue
		shell_batches+=1
		check(group.visibility_range_end<=0. and not group.has_meta("runtime_lod"),"City-wide architecture batches must stay drawable in the street view")
		check(group.custom_aabb.size.length()>1.,"Architecture batches must keep a metre-scale bounding box")
	check(shell_batches>0,"Luoyang must keep city-wide wall and hall batches")
	var overview_visible:=0
	for node in city.find_children("*","MultiMeshInstance3D",true,false):
		if node.visible: overview_visible+=1
	city.select_view(4)
	city.present(.05,{"kind":0,"precip":0.,"temp":17.,"wind":Vector2(2.,0.),"cloud":.2,"wetness":0.,"snow":0.,"humidity":.4,"fog":.1,"daylight":1.},"春","晴",10.)
	var restored:=0
	for node in city.find_children("*","MultiMeshInstance3D",true,false):
		if node.visible: restored+=1
		if node.has_meta("runtime_lod"):
			check(false,"Overview must restore MultiMesh ranges instead of keeping the near cull")
			break
	check(restored>0 and overview_visible>0,"City overview must keep architecture meshes visible")
	var relief=atlas.relief
	var route:Dictionary=Pathing.build(relief,atlas.scenario,"柳溪村","洛阳")
	check(route.length>8000. and route.km>8.,"Liuxi-Luoyang path must keep the real countryside length")
	var start:Vector3=route.points[0]
	var finish:Vector3=route.points[route.points.size()-1]
	check(start.distance_to(finish)>8000.,"The sampled road must actually travel between the two settlements")
	var bent:=false
	var chord:=finish-start
	for point in route.points:
		var offset:Vector3=point-start
		var along:=offset.dot(chord.normalized())
		if (offset-chord.normalized()*along).length()>40.:
			bent=true
			break
	check(bent,"The ride path must keep the post-road bend rather than a straight slide")
	for label in ["footstep","cloth","hoof","market","night"]:
		var sound:=Synthesis.stream(label)
		var peak:=0
		for i in range(0,sound.data.size(),174):
			peak=maxi(peak,absi(sound.data.decode_s16(i)))
		check(sound.stereo and sound.loop_mode==AudioStreamWAV.LOOP_FORWARD and sound.get_length()>=6. and peak>750 and peak<32767,
			"Invalid original synthesized PCM for "+label)
	if not failed: print("PASS upgraded meshes, skeleton, LOD hysteresis, real path and original audio")
	quit(1 if failed else 0)
