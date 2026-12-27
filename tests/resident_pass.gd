extends SceneTree
const Folk=preload("res://atlas/townsfolk.gd")
const Land=preload("res://atlas/district_land.gd")
const Space=preload("res://atlas/pedestrian_space.gd")
func _initialize():run.call_deferred()

func run():
	var land=Land.new()
	land.build(190,100.)
	var folk=Folk.new()
	root.add_child(folk)
	folk.build("洛阳",land)
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.current=true
	var flow=folk.foot_traffic
	var actor=folk.people[32][0]
	var guid=folk.states[32].job_id
	for fps in [24,60]:
		flow.watch_walker(Vector3.INF,Vector3.INF)
		var pos=Vector3(-114.,0.,5.74)
		var min_body=INF
		var min_camera=INF
		var peak=0.
		var speed=0.
		var prev=Vector3.INF
		for k in fps*6:
			var t=k/float(fps)
			var heading=PI*.5-.198*sin(smoothstep(26.,112.,t*24.)*TAU)
			var motion=Vector3.FORWARD.rotated(Vector3.UP,heading)
			var pace=4.5 if t>=52./24 and t<101./24 else 1.45
			if t>.25 and t<125./24:pos+=motion*pace/fps
			pos.y=land.height_at(pos.x,pos.z)
			cam.position=pos-motion*3.55+Vector3.UP*1.656
			flow.watch_walker(pos,cam.position)
			folk.animate(t,10.)
			var direct=flow.duty(folk.assignments[32],t)
			assert(actor.visible and folk.states[32].job_id==guid)
			assert(actor.position==folk.states[32].position)
			min_body=minf(min_body,actor.position.distance_to(pos))
			var head=actor.position+Vector3.UP*1.47*actor.scale.y
			var closest=Geometry3D.get_closest_point_to_segment(head,cam.position,pos+Vector3.UP*1.29)
			min_camera=minf(min_camera,head.distance_to(closest))
			peak=maxf(peak,Vector2(actor.position.x,actor.position.z).distance_to(direct.position))
			if prev.is_finite():speed=maxf(speed,actor.position.distance_to(prev)*fps)
			prev=actor.position
		print(fps," Hz ",folk.states[32].name," body ",min_body," lens ",min_camera," lateral ",peak," max speed ",speed)
		assert(min_body>.80 and min_camera>.68 and peak<1.19 and speed<2.35)
		flow.watch_walker(Vector3.INF,Vector3.INF)
		folk.animate(9.,10.)
		assert(not flow.detours.has(32))
		var point=flow.duty(folk.assignments[32],9.).position
		assert(point.distance_to(Vector2(actor.position.x,actor.position.z))<.001)
	var vendor=folk.people[1][0]
	var old=vendor.position+Vector3.BACK*.83
	var aim=Vector3.FORWARD*.49
	var near=Space.citizens(folk,old,aim)
	assert(near.has(vendor))
	var stopped=old+Space.clip(old,aim,near)
	assert(stopped.distance_to(vendor.position)>.55)
	land.free()
	print("PASS on-foot player, passing resident, camera arm and stall clearance")
	quit()
