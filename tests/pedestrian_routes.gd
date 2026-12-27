extends SceneTree
const Folk=preload("res://atlas/townsfolk.gd")
const Land=preload("res://atlas/district_land.gd")
const Routes=preload("res://atlas/pedestrian_routes.gd")
func _initialize():run.call_deferred()

func run():
	var folk=Folk.new()
	var land=Land.new()
	land.build(190,100.)
	root.add_child(folk)
	folk.build("洛阳",land)
	folk.animate(.0,14.15)
	var index=37
	var neighbor=129
	var subject=folk.people[index][0]
	var camera=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	camera.position=subject.position+Vector3(-2.,1.6,2.)
	folk.set_observer(subject.position,4.,index)
	for k in 18:folk.animate(0.,14.15)
	assert(folk.local_people.has(neighbor))
	var porter=folk.local_people[neighbor].figure[0]
	var record=folk.local_people[neighbor].record
	var min_person=INF
	var min_load=INF
	var max_speed=0.
	var max_turn=0.
	var nearest=INF
	var duties=[folk.states[index].job_id,folk.resident_state(neighbor).job_id]
	for hz in [24,60]:
		var previous=Vector3.INF
		var yaw=0.
		for k in 7*hz:
			var t=k/float(hz)
			camera.position=subject.position+Vector3(-2.,1.6,2.)
			folk.animate(t,14.15)
			var a=folk.states[index]
			var b=folk.resident_state(neighbor)
			assert(a.status=="当值" and b.status=="当值")
			assert(a.job_id==duties[0] and b.job_id==duties[1] and a.action=="巡街")
			assert(a.position==subject.position and b.position==porter.position)
			assert(b.action=="沿街运送"+str(record.job.product))
			var separation=subject.position.distance_to(porter.position)
			min_person=minf(min_person,separation)
			for hook in porter.get_node("ShoulderPole").hooks:
				var bag=hook.to_global(Vector3.DOWN*.50)
				min_load=minf(min_load,bag.distance_to(subject.global_position+Vector3.UP*.84))
			if previous.is_finite():
				max_speed=maxf(max_speed,previous.distance_to(subject.position)*hz)
				max_turn=maxf(max_turn,absf(angle_difference(yaw,subject.rotation.y))*hz)
			previous=subject.position
			yaw=subject.rotation.y
			if k==3*hz:
				# Pausing cannot advance the path or change who passes first.
				folk.animate(t,14.15)
				assert(subject.position==previous and porter.position==b.position)
				nearest=minf(nearest,separation)
		print(hz," Hz clearance ",min_person," load centre ",min_load," speed ",max_speed," yaw ",rad_to_deg(max_turn))
	assert(min_person>1.03 and nearest<1.16 and min_load>.58)
	assert(max_speed<1.38 and max_turn<2.)
	for clock_hour in [13.76,21.31]:
		# A delivery assignment must not overwrite either commute.
		folk.animate(4.,clock_hour)
		var moving=folk.resident_state(neighbor)
		var fraction=(clock_hour-13.5)*2. if clock_hour<14. else 1.-(clock_hour-21.)*2.
		var at=folk.along(record.commute,record.commute.length*fraction)
		assert(moving.action==("沿街赴工" if clock_hour<14. else "沿街归家"))
		assert(Vector2(moving.position.x,moving.position.z).distance_to(at)<.001)
	folk.animate(4.,23.)
	assert(not porter.visible and porter.position==record.home_position)
	var p=folk.path_data(PackedVector2Array([Vector2.ZERO,Vector2(1.,0.),Vector2(1.,5.)]))
	assert(Routes.sample(p,0.)==Vector2.ZERO and Routes.sample(p,6.)==Vector2(1.,5.))
	land.free()
	print("PASS streamed porter, watch patrol, shared turn, carried load and shift transitions")
	quit()
