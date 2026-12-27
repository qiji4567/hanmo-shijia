extends SceneTree
## Ground camera beside the player's first-person path in the Luoyang district.
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()

func run():
	if out.is_empty():out="res://docs/世界生态实录/14-草径"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.visit(0)
	atlas.set_process(false)
	atlas.automatic=true
	var d=atlas.district
	d.controls.hide()
	var flowers:=Vector3(9.873844,0.,56.33844)
	var cam=d.camera
	d.start_walk(flowers-Vector3.RIGHT*1.8)
	for f in 128:
		# Repeat a short traverse along +X, then stop clear of the flowers.
		d.walker.position.x=flowers.x+clampf((f-38.)*.065,-1.8,2.1)
		atlas._process(1./24.)
		cam.position=flowers+Vector3(.17,.51,1.13)
		cam.look_at(flowers+Vector3.UP*.15)
		cam.fov=40.
		if f in [0,12,25,32,36,38,40,42,44,48,52,60,72,86,100,120]:
			print(f," ",d.walker.position," pressure ",d.nature.tracks.image.get_pixel(351,41))
			await RenderingServer.frame_post_draw
			var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
			assert(result==OK)
		await process_frame
	quit()
