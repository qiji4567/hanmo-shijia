extends SceneTree
## Follow a catalogued wild deer, then walk through the same streamed glade.
var out:=OS.get_environment("HANMO_OUT")
var atlas

func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="res://docs/世界生态实录/16-原野"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	atlas.focus=atlas.relief.lonlat(115.25,35.38)
	atlas.open_country(.003)
	var c=atlas.country
	var deer:Dictionary={}
	for i in 28:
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
	for i in 18:atlas.present_country(0.)
	var shots:=[0,12,36,58,70,82,96,104,110,116,122,130,144,156,164]
	var path:=Vector3.ZERO
	atlas.automatic=true
	for f in 168:
		if f==12:c.controls.hide()
		if f==84:
			var best:=INF
			for tile in c.tiles.values():
				for patch in tile[1].grass_cells.values():
					if patch==null or not patch.has_node("Blossoms"):continue
					var flowers=patch.get_node("Blossoms")
					var mm:MultiMesh=flowers.multimesh
					for i in mm.instance_count:
						var spot:Vector3=flowers.to_global(mm.get_instance_transform(i).origin)
						var cost:=spot.distance_to(start)
						if cost<best:
							best=cost
							path=spot
			print("Country meadow ",path," from ",start," ",best)
			assert(best<40.)
			c.look_at_site(Vector2(path.x-1.6,path.z),2.,.0,.12)
			c.toggle_foot()
			assert(c.on_foot and not c.sailing)
		if f>=84:c.move_target(Vector2(path.x+clampf((f-113)*.067,-1.6,1.85),path.z))
		atlas._process(1./24.)
		if f>=84:
			c.camera.global_position=path+Vector3(.17,.46,.96)
			c.camera.look_at(path+Vector3.UP*.14)
			c.camera.fov=43.
		elif f>=12:
			var p:Vector3=deer.body.global_position
			var basis:Basis=deer.body.global_basis.orthonormalized()
			var aim:=p+Vector3.UP*.86+basis.x*.22
			var zoom:=smoothstep(15.,80.,f)
			c.camera.global_position=aim+basis*Vector3(.68,.23,lerpf(3.27,2.94,zoom))
			c.camera.look_at(aim)
			c.camera.fov=43.
		if f in shots and f<84:
			var soles:=[]
			for i in 4:
				var point:Vector3=deer.body.global_transform*(deer.rig.get_bone_global_pose(13+i*4)*Vector3(.043,-.09,0.))
				soles.append(snappedf(point.y-c.land.height_at(point.x,point.z),.001))
			print("Sole gaps ",soles)
		if f in shots:
			print(f," ",deer.id," ",deer.activity," cells ",c.tracks.cells.size()," eye ",c.camera.position)
			snap(f)
		await process_frame
	quit()
func snap(f:int):
	await RenderingServer.frame_post_draw
	var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
	assert(result==OK)
