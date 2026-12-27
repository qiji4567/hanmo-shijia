extends SceneTree
const Stride=preload("res://atlas/resident_stride.gd")
const Wrist=preload("res://atlas/resident_meal.gd")
const Fingers=preload("res://atlas/resident_fingers.gd")
func _initialize():run.call_deferred()

func run():
	var game=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(game)
	game.automatic=false
	game.visit(0)
	var d=game.district
	var window=d.shop_daylight.shutter
	var body=d.walker_body
	var task=d.shutter_action
	var other=d.townsfolk.assignments[38].job.id
	var max_error=.0
	var drift=.0
	var steps=.0
	d.start_walk(window.to_global(Vector3(.36,-window.Y+.047,1.27)))
	for k in 3:await process_frame
	assert(d.shutter_option().is_empty() and not d.request_shutter())
	for run_id in 4:
		if run_id==3:window=d.shop_daylight.opposite
		d.third_person=run_id!=0
		d.start_walk(window.to_global(Vector3(-.792 if run_id==3 else .793,-window.Y+.047,.801)))
		d.heading=atan2(window.global_basis.z.x,window.global_basis.z.z)-.63
		d.refresh_camera()
		for k in 3:await process_frame
		assert(not window.staffed and d.shutter_option() in ["开窗","关窗"])
		var origin=d.walker.position
		assert(d.request_shutter() and not d.request_shutter())
		assert(task.record.shutter==window)
		var end=task.aim
		var held=0
		var soles=[]
		var last=origin
		var count=0
		for frame in 500:
			await process_frame
			count+=1
			if d.walker.position.distance_to(last)>.099:print("Motion ",run_id," ",frame," from ",window.to_local(last)," to ",window.to_local(d.walker.position))
			steps=maxf(steps,d.walker.position.distance_to(last))
			last=d.walker.position
			if not task.active:break
			assert(d.on_foot and body.is_visible_in_tree())
			assert(window.occupied and body.shutter==task)
			if task.held:
				held+=1
				assert(body.walker_head.visible==d.third_person)
				for j in 2:
					var p=body.figure.to_global(Wrist.wrist_pose(body.arms[j])*Fingers.GRIP)
					max_error=maxf(max_error,p.distance_to(window.handles[j].global_position))
					var rig=body.gait.rigs[j]
					var sole=rig.to_global(rig.get_bone_global_pose(2)*(Vector3.DOWN*Stride.ANKLE))
					if held==1:soles.append(sole)
					drift=maxf(drift,soles[j].distance_to(sole))
				if run_id==2 and held==16:
					var before=window.fractions
					d.start_walk(origin+Vector3.UP*.1)
					for k in 6:await process_frame
					assert(not window.occupied and not task.active and window.fractions==before)
					break
				if run_id==1 and held in [4,14]:d.toggle_third_person()
		print("Window ",run_id," first person ",not d.third_person," held ",held," frames ",count," leaves ",window.fractions," floor drift ",drift," grip ",max_error)
		assert(d.townsfolk.assignments[38].job.id==other)
		assert(not task.active and not window.occupied and not body.shutter and body.gait.work_shift==Vector3.ZERO)
		assert(body.visible==d.third_person and body.gait.neck.visible)
		if run_id!=2:
			assert(held>28 and window.fractions==Vector2.ONE*end)
			assert(origin.distance_to(d.walker.position)>.63)
	print("Pace ",steps," per rendered frame")
	assert(max_error<.001 and drift<.001 and steps<.095)
	game.free()
	print("PASS both unattended windows, player approach, both cameras, planted feet, contacts, reversal and interruption cleanup")
	quit()
