extends SceneTree
const Folk=preload("res://atlas/townsfolk.gd")
const Layout=preload("res://atlas/city_layout.gd")
const Floor=preload("res://tests/hall_staff.gd").Floor
const Grip=preload("res://atlas/linen_handling.gd")
const Stride=preload("res://atlas/resident_stride.gd")

func _initialize():run.call_deferred()

func run():
	var land=Floor.new()
	var layout=Layout.make(5,true)
	var view=Camera3D.new()
	root.add_child(view)
	view.current=true
	for hz in [24,60]:
		var town=Folk.new()
		root.add_child(town)
		town.build("成都",land,5,536,layout)
		var r=town.assignments[30]
		var state=town.states[30]
		var row=town.people[30]
		var actor=row[0]
		var head=actor.get_meta("head")
		var rate=1.+.055*sin(r.profile.voice)
		var first=Grip.PERIOD*2./rate-r.phase+1.89
		view.position=r.work_position+Vector3(1.,1.45,1.12)
		town.current_time=first
		town.evaluate_resident(r,state,row,first,10.,view)
		var task=actor.get_meta("housekeeping")
		var gait=actor.get_meta("stride_driver")
		var other=actor.to_global(Vector3(-.85,.0,-1.53))
		assert(town.talk_to(30,other).available)
		var low=Vector4.ONE*INF
		var high=Vector4.ONE*-INF
		var slip=.0
		var gap=.0
		var feet=[]
		var speed=.0
		var prev=head.position
		for k in 6*hz:
			var time=float(k)/hz
			town.current_time=first+time
			town.evaluate_resident(r,state,row,first+time,10.,view)
			for j in 2:
				var sole=row[3][j].transform*gait.rigs[j].get_bone_global_pose(2)*(Vector3.DOWN*Stride.ANKLE)
				if k==0:feet.append(sole)
				slip=maxf(slip,feet[j].distance_to(sole))
			if time>.97 and time<4.4:
				assert(task.folding.held)
				var pose=Vector4(gait.body_offset.x,head.rotation.z,task.hand_goals[0].y-task.hand_goals[1].y,head.position.x)
				low=low.min(pose)
				high=high.max(pose)
				speed=maxf(speed,head.position.distance_to(prev)*hz)
				gap=maxf(gap,task.miss)
			prev=head.position
		var span=high-low
		print(hz," Hz transfer ",span.x," head roll ",rad_to_deg(span.y)," corner differential ",span.z," head translation ",span.w," peak ",speed," hand ",gap," foot ",slip)
		assert(span.x>.028 and span.y>.06 and span.z>.038 and span.w>.008)
		assert(speed<.64 and gap<.0001 and slip<.0001)
		assert(not actor.has_meta("reply_motion"))
		town.free()
	land.free()
	print("PASS conversation weight transfer, roll, attached corners, unbroken ground contact and release")
	quit()
