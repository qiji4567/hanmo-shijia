extends SceneTree
## Inspect all clothing cuts at the rim and at both ends of the bench.
const Person=preload("res://luoyang/person.gd")
func _initialize():run.call_deferred()
func run():
	var warmest=0.
	var slip=0.
	var worst=0.
	var floor_y=INF
	var seat_y=INF
	var contact=0.
	var speed=0.
	var count=0
	for fps in [24,60]:
		for i in 5:
			var actor=Node3D.new()
			root.add_child(actor)
			actor.scale=Vector3.ONE*(.94 if i%2 else 1.032)
			actor.rotation.y=-1.63
			actor.position=Vector3(17.,.01,-6.)
			var body=Person.new()
			actor.add_child(body)
			body.build(i,i+19,false)
			body.stool=true
			body.activity="eat"
			body.seat_height=.387/body.scale.y
			body.seat_back=.14/body.global_basis.z.length()
			var dish=actor.to_global(Vector3(0.,.656+.039/actor.scale.y,.531/actor.scale.y))
			body.dish_spot=body.to_local(dish)
			var feet=[Vector3.INF,Vector3.INF]
			var previous=Vector3.INF
			var lifted=0
			var wide=0.
			var gap=0.
			var local=INF
			for k in range(0,fps*12+1):
				var t=float(k)/fps
				var bend=clampf(t*1.19,0.,1.)*(1.-clampf((t-11.)*1.19,0.,1.))
				body.serve_time=t
				body.pose(t,0.,0.,bend)
				var pelvis=body.rig.get_bone_global_pose(0).origin
				if previous.is_finite():speed=maxf(speed,pelvis.distance_to(previous)*fps)
				previous=pelvis
				for j in 2:
					var b=body.limbs[j]
					var ankle=body.rig.get_bone_global_pose(b+6).origin
					if t<1. and ankle.y>.096:lifted|=1<<j
					if t>1. and t<11.:
						if feet[j].is_finite():slip=maxf(slip,feet[j].distance_to(ankle))
						feet[j]=ankle
						var knee=body.rig.get_bone_global_pose(b+5).origin
						wide=maxf(wide,absf(knee.y-pelvis.y))
				if t>1. and t<11.:
					contact=maxf(contact,absf(pelvis.y-.108-body.seat_height))
					for j in range(10,50):
						var p=body.skirt.transform*(body.fabric.rest[j]+body.fabric.offsets[j])
						floor_y=minf(floor_y,p.y)
						if absf(p.x)<.237 and p.z<-.069:
							local=minf(local,p.y-body.seat_height)
				if t>=10.18 and t<10.33:
					var grip=(body.palm(0)+body.palm(1))*.5
					gap=maxf(gap,grip.distance_to(dish-body.global_basis.y*.031))
					count+=1
			print("cut ",i," at ",fps," fps knee ",wide," hips ",contact," rear clearance ",local," serving ",gap)
			seat_y=minf(seat_y,local)
			worst=maxf(worst,gap)
			warmest=maxf(warmest,wide)
			assert(lifted==3)
			actor.free()
	print("Maximum errors hip ",contact," knee ",warmest," speed ",speed," slip ",slip," hand ",worst," min floor ",floor_y," rear ",seat_y)
	assert(count>=55 and contact<.001 and warmest<.085 and speed<1.08)
	assert(slip<.001 and worst<.028 and floor_y>.025 and seat_y>.001)
	print("PASS seated pelvis, one foot at a time, cloth clearance and bowl return at 24 and 60 fps")
	quit()
