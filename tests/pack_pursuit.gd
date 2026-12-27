extends SceneTree
const Pack=preload("res://atlas/local_wildlife.gd")
func _initialize():run.call_deferred()
func crossed_path():
	# A calf can pass across the wolf's chest behind the teeth. The old
	# distance and heading checks alone counted this as a capture.
	var w:=Pack.new()
	root.add_child(w)
	w.build(193)
	w.hour=17.75
	var animal:Dictionary=w.animals[4]
	animal.body.position=w.WOLF_DEN+Vector3(.625,0.,.4)
	animal.body.rotation.y=PI*.5
	var runner:Dictionary=w.wolves[0]
	runner.body.position=w.WOLF_DEN
	runner.body.rotation.y=0.
	w.quarry=animal
	w.begin_pursuit()
	w.animate_wolves(.01,.01)
	var gap:=Pack.bite_gap(runner,animal)
	print("crossing body distance ",runner.body.position.distance_to(animal.body.position)," free jaw gap ",gap)
	assert(runner.body.position.distance_to(animal.body.position)<.85 and gap>.025)
	assert(w.carcass.is_empty() and animal.alive and w.pack_fullness==0.)
	w.free()

func run():
	crossed_path()
	for hz in [15,24,60]:
		var w:=Pack.new()
		root.add_child(w)
		w.build(193)
		w.hour=17.75
		var dt:float=1./hz
		var split:=false
		var tracked:=0
		var delta:=0.
		var first:=Vector3.ZERO
		var previous_head:=Transform3D.IDENTITY
		for i in range(9*hz):
			var before:Vector3=w.quarry.body.position if not w.quarry.is_empty() else Vector3.INF
			var old_ears:Vector2=w.wolves[1-w.lead_wolf].rig.listening
			w.animate(i*dt,dt)
			if not w.quarry.is_empty():
				previous_head=w.quarry.rig.get_bone_pose(w.quarry.rig.HEAD)
				var primary:Dictionary=w.wolves[w.lead_wolf]
				var other:Dictionary=w.wolves[1-w.lead_wolf]
				if i==0: first=w.second_side
				if before.is_finite():
					# Both wolves turn towards the prey's last position, even
					# though the flanker's paws pursue the intercept.
					var runner:Node3D=other.body
					var axis:=runner.basis.orthonormalized().transposed()*(before-runner.position)
					var cue:=Vector2(axis.x,-axis.z).normalized()
					var expected:=old_ears.lerp(cue,1.-exp(-dt*13.))
					assert(expected.distance_to(other.rig.listening)<.0001)
					tracked+=1
				assert(first.dot(w.second_side)>.999)
				assert(primary.activity=="追赶鹿群" and other.activity=="从侧面包抄")
				var gap:Vector3=other.body.position-primary.body.position
				delta=maxf(delta,gap.dot(first))
				var flank:=w.pursuit_goal(1-w.lead_wolf,other.body.position)
				if w.prey_velocity.length()>2. and flank.distance_to(w.quarry.body.position)>2.:
					split=true
			if not w.carcass.is_empty():
				var spot:Vector3=w.carcass.fallen_at
				# Reconstruct the standing target at the instant of contact.
				# Its root is already rolling by the end of this simulation tick.
				var prey:Node3D=w.carcass.body
				var hip:=spot-.49*prey.basis.x+Vector3.UP*.923*prey.scale.y
				var snout:=INF
				for hunter in w.wolves:
					var bite:Vector3=hunter.body.transform*(hunter.rig.muzzle_point()-Vector3(.027,.044,0.))
					snout=minf(snout,bite.distance_to(hip))
				var reach:=.057+.186*prey.scale.y
				print("jaw to hip ",snout," expected ",reach)
				assert(absf(snout-reach)<.018)
				var deer:=w.carcass
				var rig=deer.rig
				assert(deer.has("fall_pose") and deer.fall_pose.size()==rig.get_bone_count())
				assert(deer.fall_pose[rig.HEAD].is_equal_approx(previous_head))
				assert(rig.get_bone_pose(rig.HEAD).is_equal_approx(previous_head))
				var lead=w.wolves[w.lead_wolf].rig
				assert(lead.braking_from.size()==lead.get_bone_count())
				var lowest:=INF
				var last:float=deer.roll
				var frames:=1
				var flex:=0.
				while deer.has("fall_pose") and frames<hz:
					w.animate_wolves((i+frames)*dt,dt)
					lowest=minf(lowest,lead.get_bone_pose(lead.PELVIS).origin.y)
					w.pose_fallen_deer(deer,dt)
					assert(deer.roll>=last and deer.roll<=1.43)
					for bone in rig.get_bone_count():
						assert(rig.get_bone_global_pose(bone).is_finite())
					var elbow:float=rig.get_bone_pose_rotation(rig.LEGS+1).get_angle()
					flex=maxf(flex,elbow)
					last=deer.roll
					frames+=1
				assert(is_equal_approx(last,1.43) and not deer.has("fall_pose"))
				assert(frames==ceili(.54*hz) and flex>.3)
				var still:Transform3D=rig.get_bone_global_pose(rig.HEAD)
				w.pose_fallen_deer(deer,dt)
				assert(still.is_equal_approx(rig.get_bone_global_pose(rig.HEAD)))
				w.pose_fallen_deer(deer,0.)
				assert(still.is_equal_approx(rig.get_bone_global_pose(rig.HEAD)))
				assert(lead.braking_from.is_empty() and lowest<.68)
				assert(absf(lead.get_bone_pose(lead.PELVIS).origin.y-.73)<.01)
				print("settle frames ",frames," elbow ",flex," lowest pelvis ",lowest)
				break
		print(hz," Hz lateral separation ",delta," m, chase ",w.chase_time)
		assert(not w.carcass.is_empty() and split and delta>1.5 and tracked>hz)
		w.free()
	print("PASS pursuit leader, intercept, committed flank, physical contact at three time steps")
	quit()
