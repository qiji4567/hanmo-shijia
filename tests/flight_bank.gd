extends SceneTree

const Aviary = preload("res://atlas/meadow_raptors.gd")

func _initialize():
	run.call_deferred()

func run():
	for hz in [15,24,60]:
		for miss in [false,true]:
			var birds:=Aviary.new()
			root.add_child(birds)
			birds.bind({},10)
			var body:Node3D=birds.hawk.body
			var dt:=1./float(hz)
			var peak:=0.
			var turn:=0.
			var took_off:=false
			var home:=false
			for i in 16*hz:
				var prev:=body.transform
				var returning:=birds.phase in [Aviary.Phase.CARRY,Aviary.Phase.RETURN]
				birds.animate(i*dt,dt,10.,10,Aviary.PATCH if miss and took_off else Vector3.INF)
				if not took_off and birds.phase==Aviary.Phase.PURSUIT:
					took_off=true
					if miss:body.position-=Vector3.RIGHT*5.
				if not returning: continue
				assert(body.position.distance_to(prev.origin)<4.3*dt)
				peak=maxf(peak,absf(body.rotation.x))
				turn=maxf(turn,prev.basis.x.angle_to(body.basis.x))
				if not miss:
					var meal:Node3D=birds.flock[birds.state.meal].body
					assert(meal.position.distance_to(body.position)<.08)
				if birds.phase in [Aviary.Phase.WATCH,Aviary.Phase.EAT]:
					home=true
					break
			print(hz," Hz miss=",miss," max degrees per step=",rad_to_deg(turn)," bank=",rad_to_deg(peak)," ",birds.result)
			assert(home and peak>.25 and turn<deg_to_rad(32.))
			assert(is_zero_approx(body.rotation.x) and is_zero_approx(body.rotation.z))
			assert(body.position.is_equal_approx(Aviary.PERCH+birds.perch.high))
			assert((birds.phase==Aviary.Phase.WATCH)==miss)
			birds.free()
	print("PASS continuous turns, talon attachment and touchdown")
	quit()
