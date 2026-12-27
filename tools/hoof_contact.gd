extends SceneTree
## Measure the rendered ground below the actual four hoof joints.
var out:=OS.get_environment("HANMO_OUT")
var atlas
const Rig=preload("res://atlas/woodland_rig.gd")

func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="user://hoof_contact"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	atlas.focus=atlas.relief.lonlat(115.25,35.38)
	atlas.open_country(.003)
	var c=atlas.country
	var deer:Dictionary={}
	for i in 52:
		atlas.present_country(0.)
		for tile in c.tiles.values():
			if not tile[1].herd.is_empty():
				deer=tile[1].herd[0]
				break
		if not deer.is_empty():break
	assert(not deer.is_empty())
	var start:Vector3=deer.body.global_position
	c.look_at_site(Vector2(start.x,start.z),3.8,deer.body.rotation.y+.45,.14)
	c.view_radius=c.radius
	c.watch_wildlife()
	for i in 18: atlas.present_country(0.)
	c.controls.hide()
	atlas.automatic=true
	var peak:=0.
	var bias:=0.
	var total:=0.
	var count:=0
	for f in 96:
		atlas.advance_time(1./480.)
		atlas.present_country(1./24.)
		var body:Node3D=deer.body
		var aim:=body.to_global(Vector3(-.1,.31,0.))
		c.camera.global_position=aim+body.global_basis*Vector3(.54,.081,2.14)
		c.camera.look_at(aim)
		c.camera.fov=36.
		var rig:Rig=deer.rig
		var gaps:=[]
		var pressure:=[]
		for i in 4:
			var leg:=rig.get_bone_global_pose(13+4*i)
			var foot:=body.to_global(rig.sole_point(leg))
			var soil:float=c.land.drawn_height_at(foot.x,foot.z)
			var gap:float=foot.y-soil
			bias=maxf(bias,absf(c.land.height_at(foot.x,foot.z)-soil))
			gaps.append(snappedf(gap,.0001))
			var px:=Vector2i((Vector2(foot.x,foot.z)-c.tracks.area.position)*c.tracks.PIXELS)
			pressure.append(snappedf(c.tracks.image.get_pixelv(px).r,.001))
			# At this walking speed a swinging foot pitches downward.
			if absf(leg.basis.x.y)<.004:
				peak=maxf(peak,absf(gap))
				total+=absf(gap)
				count+=1
		if f%12==0:
			print(f," gaps ",gaps," ground pressure ",pressure)
			if DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
				assert(result==OK)
		if DisplayServer.get_name()!="headless":await process_frame
	print("level feet ",count," mean ",total/maxi(1,count)," max ",peak," surface error ",bias)
	atlas.queue_free()
	await process_frame
	quit()
