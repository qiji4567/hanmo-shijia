extends SceneTree
## Actual registered plants around the district. Only camera and time change.
var out:=OS.get_environment("HANMO_OUT")
var atlas
var d

func _initialize(): run.call_deferred()

func nearest(points:PackedVector3Array,site:Vector3) -> Vector3:
	var chosen:=Vector3.INF
	for p in points:
		if p.distance_squared_to(site)<chosen.distance_squared_to(site): chosen=p
	assert(chosen.is_finite())
	return chosen

func snap(label:String,eye:Vector3,aim:Vector3,angle:float):
	d.camera.global_position=d.to_global(eye)
	d.camera.look_at(d.to_global(aim))
	d.camera.fov=angle
	for frame in 3: await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(out.path_join(label+".png"))
	assert(result==OK)
	print("Grove ",label," ",aim," ",d.local_hour)

func run():
	if out.is_empty(): out="res://docs/世界生态实录/09-松林"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.visit(0)
	d=atlas.district
	d.controls.hide()
	atlas.set_process(false)
	var plants:Dictionary=d.nature.field_plants.plants
	var pine:=nearest(plants["松树"],Vector3(-38,0,84))
	var flowers:=nearest(plants["野花"],Vector3(17,0,54))
	if OS.get_environment("HANMO_TAKE")=="movie":
		await record(pine,flowers)
		quit()
		return
	for f in 6: await process_frame
	await snap("松枝",pine+Vector3(3.7,4.1,2.1),pine+Vector3(.5,5.,.7),41.)
	await snap("林下",pine+Vector3(-4.7,.9,4.),pine+Vector3(1.6,2.,-.1),54.)
	await snap("草间",flowers+Vector3(.23,.31,.88),flowers+Vector3.UP*.19,44.)
	await snap("花坡",flowers+Vector3(.85,.57,1.77),flowers+Vector3.UP*.18,46.)
	atlas.advance_time(21.5)
	atlas._process(.01)
	await snap("晨林",Vector3(-55.,1.18,91.),Vector3(-40.,1.76,85.),38.)
	await snap("晨光",pine+Vector3(5.,3.,-4.),pine+Vector3(1.2,4.8,1.),49.)
	await snap("狼窝",Vector3(-32.,.68,85.7),Vector3(-37.,.6,85.),39.)
	quit()

func record(pine:Vector3,flowers:Vector3):
	atlas.automatic=true
	for i in 192:
		var eye:Vector3
		var aim:Vector3
		var angle:float
		if i<64:
			var t:=smoothstep(0.,63.,i)
			eye=pine+Vector3(-4.7+t*.54,.9,4.-.82*t)
			aim=pine+Vector3(1.6,2.-.53*t,-.1)
			angle=54.-6.*t
		elif i<108:
			var t:=smoothstep(64.,107.,i)
			eye=flowers+Vector3(.23+t*.27,.31,.88+.14*t)
			aim=flowers+Vector3.UP*.19
			angle=44.
		else:
			if i==108: atlas.advance_time(21.5)
			var t:=smoothstep(108.,191.,i)
			eye=Vector3(-55.,1.18,91.-t*.81)
			aim=Vector3(-40.,1.64,85.)
			angle=38.-t*5.
		atlas._process(1./24.)
		d.camera.global_position=d.to_global(eye)
		d.camera.look_at(d.to_global(aim))
		d.camera.fov=angle
		if i in [0,64,108,191]:
			print(i," ",d.local_hour," ",d.nature.wildlife.animals[3].activity)
		await process_frame
