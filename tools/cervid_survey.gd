extends SceneTree
## Visit three actual campaign habitats and find local stags using their IDs.
const Herd=preload("res://atlas/country_cervids.gd")
var out:=OS.get_environment("HANMO_OUT")
var atlas
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/42-鹿科"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	for point in [Vector2(115.25,35.38),Vector2(125.2,46.2),Vector2(114.1,44.6)]:
		await survey(point)
		atlas.close_country()
		await process_frame
	quit()

func survey(point:Vector2):
	atlas.focus=atlas.relief.lonlat(point.x,point.y)
	atlas.open_country(.003)
	var c=atlas.country
	var deer:Dictionary
	var eco
	for i in 30:
		atlas.present_country(0.)
		for tile in c.tiles.values():
			if not tile[1].herd.is_empty() and tile[1].herd[0].stag:
				eco=tile[1]
				deer=eco.herd[0]
				break
		if not deer.is_empty():break
	if deer.is_empty():
		push_error("No stag at "+str(point))
		return
	var body:Node3D=deer.body
	var p:=body.global_position
	c.look_at_site(Vector2(p.x,p.z),4.,.4,.2)
	c.view_radius=c.radius
	c.controls.hide()
	for i in 10:atlas.present_country(.05)
	var label:String=Herd.LABEL[deer.breed]
	var records:Array=c.tile_animals(eco,deer.id.get_slice("/鹿/",0),c.tile_place(eco))
	assert(records[0].name==label+" 1" and records[0].id==deer.id)
	print(point," ",label," ",deer.id," ",deer.activity," ",body.scale.y)
	# Switch to a real pedestrian near this individual to capture head lift.
	c.toggle_foot()
	atlas.automatic=true
	for i in 7:
		atlas.advance_time(1./480.)
		atlas.present_country(1./24.)
	atlas.automatic=false
	for k in 2:
		var aim:=body.to_global(Vector3(.03,1.13,0.) if k==0 else Vector3(.576,1.63,0.))
		c.camera.global_position=aim+body.global_basis*(Vector3(1.42,.21,3.84) if k==0 else Vector3(1.41,.28,1.81))
		c.camera.look_at(aim)
		c.camera.fov=40.
		for i in 3:await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(out.path_join(label+str(k)+".png"))==OK)
