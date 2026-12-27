extends SceneTree
const Space=preload("res://atlas/pedestrian_space.gd")
func _initialize():run.call_deferred()
func run():
	var actor=Node3D.new()
	root.add_child(actor)
	var origin=Vector3.FORWARD*1.27
	var hit=Space.clip(origin,Vector3.BACK*3.,[actor])
	assert(absf((origin+hit).length()-.713)<.001)
	var overlap=Vector3.RIGHT*.15
	assert(Space.clip(overlap,Vector3.RIGHT,[actor])==Vector3.RIGHT)
	assert(Space.clip(overlap,Vector3.LEFT,[actor]).is_zero_approx())
	var slide=Space.clip(Vector3.FORWARD*.713,Vector3(.05,0,.074),[actor])
	assert(absf(slide.x-.05)<.001 and absf(slide.z)<.001)
	assert(Space.clip(origin+Vector3.UP*2.,Vector3.BACK*2.,[actor])==Vector3.BACK*2.)
	actor.free()
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	for index in [0,24]:
		atlas.visit(index)
		var d=atlas.district
		d.select_view(1)
		d.street()
		await physics_frame
		var actors=Space.gather(d.households)
		assert(not actors.is_empty())
		var stable=0
		for person in actors:
			var old=person.position
			var forward=-person.basis.z.normalized()
			for yaw in [0.,1.,2.,3.]:
				var offset=forward.rotated(Vector3.UP,yaw)
				offset.y=0.
				offset=offset.normalized()
				var at=old+offset*1.3
				for i in 17:
					at+=Space.clip(at,-offset*.15,[person])
					assert(at.distance_to(old)>.55)
				assert(person.position==old)
			stable+=1
		print(d.town_name," obstacles ",stable)
		d.leave()
		await process_frame
		await process_frame
	atlas.free()
	print("PASS crowd sweep, tangential slide, escape, raised street and stationary residents")
	quit()
