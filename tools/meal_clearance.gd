extends SceneTree
## Controlled obstruction test: relocate the result of the first live hunt
## next to an existing trunk. No changes to the town's trees or saved game.
var out:=OS.get_environment("HANMO_OUT")
var atlas
func _initialize():run.call_deferred()

func run():
	if out.is_empty():out="res://docs/世界生态实录/55-绕树"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.visit(0)
	atlas.set_process(false)
	atlas.automatic=true
	var d=atlas.district
	d.select_view(7)
	d.controls.hide()
	d.dusk_button.pressed.emit()
	var w=d.nature.wildlife
	for j in 420:
		atlas._process(1./24.)
		if not w.carcass.is_empty():break
	assert(not w.carcass.is_empty())
	var prey:Dictionary=w.carcass
	var tree:=Vector3.INF
	var best:=INF
	for bucket in w.trunks.grid.values():
		for candidate:Vector3 in bucket:
			var p:=Vector3(candidate.x,0.,candidate.z)
			var dist:=p.distance_to(prey.fallen_at)
			if dist>=best or candidate.y>.43:continue
			var free:=true
			for other:Vector3 in w.trunks.around(p):
				if other!=candidate and other.distance_to(candidate)<5.:free=false
			if free:
				tree=p
				best=dist
	assert(tree.is_finite())
	prey.fallen_at=tree-Vector3(.166,0.,1.)
	prey.body.rotation=Vector3.ZERO
	prey.roll=1.43
	w.pose_fallen_deer(prey,0.)
	w.wolves[0].body.position=tree+Vector3(.15,0.,1.91)
	w.wolves[1].body.position=tree+Vector3(-.21,0.,-3.18)
	var aim:Vector3=prey.fallen_at+Vector3.UP*.47
	print("Test tree ",tree," offset from hunt ",best)
	var both:=0
	for f in 132:
		atlas._process(1./24.)
		var cam:Camera3D=d.camera
		var t:=smoothstep(0.,115.,f)
		cam.position=aim+Vector3(5.4-2.45*t,1.03-.57*t,-1.35+.28*t)
		cam.look_at(aim)
		cam.fov=48.
		if w.wolves.all(func(a):return a.activity=="低头分食鹿肉"):both+=1
		if f%10==0:
			print(f," ",w.pack_brief()," ",w.wolves[0].body.position.distance_to(tree))
			await RenderingServer.frame_post_draw
			var result:=root.get_texture().get_image().save_png(out.path_join("%03d.png"%f))
			assert(result==OK)
		await process_frame
	print("Both eating ",both)
	assert(both>20)
	quit()
