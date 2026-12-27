extends SceneTree
const Folk=preload("res://atlas/townsfolk.gd")
const Places=preload("res://atlas/settlement_catalog.gd")
const Layout=preload("res://atlas/city_layout.gd")
const Wardrobe=preload("res://atlas/wardrobe.gd")
const Stride=preload("res://atlas/resident_stride.gd")
const Grip=preload("res://atlas/linen_handling.gd")
const Floor=preload("res://tests/hall_staff.gd").Floor
func _initialize():run.call_deferred()

func run():
	var land=Floor.new()
	var camera=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	for id in [0,14,2,3]:
		var site=Places.CITIES[id]
		var rank=site[3]
		var layout=Layout.make(rank,Places.fortified(site[0]))
		var town=Folk.new()
		root.add_child(town)
		town.build(site[0],land,rank,190+173*id,layout)
		var i=town.core_count-4
		var record=town.assignments[i]
		var state=town.states[i]
		var row=town.people[i]
		var actor=row[0]
		var head=actor.get_meta("head")
		var start=2.*Grip.PERIOD/(1.+.055*sin(record.profile.voice))-record.phase+1.89
		if id==3:
			start=(3.*record.inventory.PERIOD+2.80)/(1.+.055*sin(record.profile.voice))-record.phase
		camera.position=record.work_position+Vector3(-1.,1.44,1.)
		town.current_time=start
		town.evaluate_resident(record,state,row,start,10.,camera)
		var task=actor.get_meta("housekeeping")
		var gait=actor.get_meta("stride_driver")
		var face=head.get_node("Face")
		var here=state.position
		var quantity=state.quantity
		var reference=state.job_id
		var listener=actor.to_global(Vector3(-.85,.0,-1.53))
		var first=task.hand_goals[0].y
		var last=head.quaternion
		var still=0
		var lower=0
		var frames=0
		var turn=0.
		var gap=0.
		var pitch=0.
		var travel=0.
		var recorded=-1.
		var rise=0.
		var eye_start=0
		var eye_return=0
		var residual=0.
		var foot=[]
		assert(town.talk_to(i,listener).available)
		for k in 165:
			var t=start+k/24.
			town.current_time=t
			town.evaluate_resident(record,state,row,t,10.,camera)
			assert(task.active and state.position==here and state.quantity==quantity and reference==state.job_id)
			gap=maxf(gap,task.miss)
			turn=maxf(turn,last.angle_to(head.quaternion)*24.)
			last=head.quaternion
			for j in 2:
				var ankle=row[3][j].transform*gait.rigs[j].get_bone_global_pose(2)
				var toe=ankle*(Vector3.DOWN*Stride.ANKLE)
				if k==0:foot.append(toe)
				travel=maxf(travel,toe.distance_to(foot[j]))
			if Wardrobe.motion_value(face,&"speech")>.07:frames+=1
			if actor.has_meta("reply_motion"):
				var reply=actor.get_meta("reply_motion")
				var focus=face.get_meta("eyelids")
				if reply.watching and reply.weight<.22:
					if focus.iris.y>.001:eye_start+=1
				if not reply.watching and reply.weight>.7 and t>=reply.finish:
					if focus.iris.y<-.002:
						eye_return+=1
						residual=maxf(residual,reply.weight)
			if k>=24 and k<100:
				if head.rotation.y>.33 and Wardrobe.motion_value(face,&"gaze_down")<.01:still+=1
				pitch=maxf(pitch,head.rotation.x)
				if id==2:
					assert(task.folding.held)
					if task.hand_goals[0].y<first-.055:lower+=1
					if recorded<0.:recorded=task.folding.beat
					assert(absf(recorded-task.folding.beat)<.01)
				if id==3:
					var rack=task.counting
					assert(rack.held and rack.current==1)
					if task.hand_goals[0].y<first-.055:lower+=1
					if recorded<0.:recorded=rack.phase
					assert(absf(recorded-rack.phase)<.01)
			if k>121 and id==2:rise=maxf(rise,absf(task.folding.beat-recorded))
			if k>121 and id==3:rise=maxf(rise,absf(task.counting.phase-recorded))
		print(site[0]," ",state.action," response ",frames," facing ",still," down ",lower," turn ",turn," pitch ",pitch," width ",foot[0].distance_to(foot[1])," feet ",travel," grip ",gap," resume ",rise)
		assert(foot[0].distance_to(foot[1])>.245 and travel<.001)
		assert(gap<.001 and frames>22 and still>=62 and turn<5.4)
		assert(not actor.has_meta("reply_motion") and Wardrobe.motion_value(face,&"speech")==0.)
		print("Eyes lead lift ",eye_start," return ",eye_return," neck weight at return ",residual)
		assert(eye_start>=1 and eye_return>=1 and residual>.85)
		if id in [2,3]:assert(lower>62 and rise>.5)
		if id==0:assert(pitch>.18)
		town.free()
	land.free()
	print("PASS working reply, planted split stance, shoulder, eye line, tool pause, return and register")
	quit()
