extends SceneTree
## Follow a registered wildflower clump from soil level.
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/23-花草"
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
	for i in 125:
		atlas._process(1./24.)
		var u:=smoothstep(6.,112.,i)
		var aim:=flowers+Vector3.UP*lerpf(.17,.206,u)
		cam.position=aim+Vector3(lerpf(.19,-.06,u),lerpf(.19,.069,u),lerpf(.85,.39,u))
		cam.look_at(aim)
		cam.fov=41.
		if i in [0,12,28,48,60,72,84,96,106,112,120]:
			await RenderingServer.frame_post_draw
			var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%i))
			assert(result==OK)
			print(i," ",d.nature.meadow.get_shader_parameter("plant_wind"))
		await process_frame
	quit()
