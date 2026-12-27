extends SceneTree
## Follow the same grazing buck as the district tracking menu.
const Rig=preload("res://atlas/woodland_rig.gd")
var samples:=[PackedVector3Array(),PackedVector3Array()]
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()

func clearance(p:Vector3,stones:Array[Rect2])->float:
	var best:=INF
	for stone in stones:
		var v:Vector2=(Vector2(p.x,p.z)-stone.get_center()).abs()-stone.size*.5
		best=minf(best,v.max(Vector2.ZERO).length()+minf(maxf(v.x,v.y),0.))
	return best

func collect(rig:Rig):
	var data:=rig.animal.mesh.surface_get_arrays(0)
	for i in data[Mesh.ARRAY_VERTEX].size():
		var p:Vector3=data[Mesh.ARRAY_VERTEX][i]
		var zone:float=data[Mesh.ARRAY_TEX_UV2][i].y
		if data[Mesh.ARRAY_BONES][4*i]!=Rig.HEAD:continue
		if zone==3.:samples[0].append(p)
		if zone<-.5 or (zone==0. and p.y>rig.points[Rig.HEAD].y+.12):samples[1].append(p)
	print("pad / rack samples ",samples[0].size()," ",samples[1].size())
	assert(not samples[0].is_empty() and samples[1].size()>500)

func run():
	if out.is_empty():out="user://gate_browse"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	atlas.visit(0)
	var d=atlas.district
	d.fill_animal_menu()
	d.follow_animal(0)
	d.set_clean_view(true)
	var w=d.nature.wildlife
	var buck:Dictionary=w.animals[0]
	var body:Node3D=buck.body
	var rig:Rig=buck.rig
	collect(rig)
	print("stone footprints ",w.pasture_stones)
	assert(w.pasture_stones.size()>=8)
	var minima:=[INF,INF,INF]
	for f in 120:
		atlas._process(1./24.)
		var aim:=body.global_position+Vector3.UP*.82+body.global_basis.x*.33
		var side:=Vector3(-2.95,.71,1.82).rotated(Vector3.UP,-.65*smoothstep(0.,50.,f))
		d.camera.global_position=aim+side
		d.camera.look_at(aim)
		d.camera.fov=40.
		if f%6==0:
			var skull:=body.transform*rig.get_bone_global_pose(Rig.HEAD)*rig.skin.get_bind_pose(Rig.HEAD)
			for k in 2:
				for v:Vector3 in samples[k]:minima[k]=minf(minima[k],clearance(skull*v,w.pasture_stones))
			minima[2]=minf(minima[2],clearance(body.position,w.pasture_stones))
			print(f," ",buck.activity," centre ",body.position," min pad / rack / root ",minima)
			if DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				assert(root.get_texture().get_image().save_png(out.path_join(str(f)+".png"))==OK)
		await process_frame
	assert(minima[0]>.08 and minima[1]>.08 and minima[2]>.70)
	atlas.queue_free()
	await process_frame
	quit()
