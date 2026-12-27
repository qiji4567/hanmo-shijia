extends SceneTree
const Person=preload("res://luoyang/person.gd")
const Meal=preload("res://atlas/meal_bowl.gd")
func _initialize():run.call_deferred()
func run():
	var floor_min=INF
	var pre=0.
	var drift=0.
	var grip=0.
	var hand=0.
	var speed=0.
	var lift=INF
	var lip_gap=0.
	for fps in [24,60]:
		for i in 5:
			var actor=Node3D.new()
			root.add_child(actor)
			actor.scale=Vector3.ONE*[.97,.94,1.039,1.,.94][i]
			actor.position=Vector3(-24.6,1.,-9.)
			actor.rotation.y=.59*i-.21
			var body=Person.new()
			actor.add_child(body)
			body.build(i,i+19,false)
			body.stool=true
			body.activity="eat"
			body.seat_height=.387/body.scale.y
			body.seat_back=.14/body.global_basis.z.length()
			var dish=actor.to_global(Vector3(0.,.656+.039/actor.scale.y,.531/actor.scale.y))
			body.dish_spot=body.to_local(dish)
			var bowl=MeshInstance3D.new()
			actor.add_child(bowl)
			var last=dish
			var previous=Vector3.INF
			var top=0.
			var reach=INF
			var err=0.
			for k in range(0,5*fps+1):
				var t=float(k)/fps
				var bend=clampf(t*1.19,0.,1.)
				body.take_time=t
				body.serve_time=t
				body.pose(t,0.,0.,bend)
				bowl.global_transform=Transform3D(actor.global_basis.orthonormalized(),dish)
				Meal.hold(bowl,body,1.-smoothstep(1.37,1.56,t),false)
				var center=(body.palm(0)+body.palm(1))*.5
				var pos=bowl.global_position
				assert(bowl.mesh!=null and pos.is_finite())
				if body.sip>.995:
					var rim=bowl.to_global(Vector3(0.,.033,-.093))
					reach=minf(reach,rim.distance_to(body.to_global(body.lip_local())))
				speed=maxf(speed,pos.distance_to(last)*fps)
				if t<1.37:pre=maxf(pre,pos.distance_to(dish))
				if t>1.36 and t<1.58:err=maxf(err,center.distance_to(dish-body.global_basis.y*.031))
				if t>=1.58:grip=maxf(grip,(pos-bowl.global_basis.y*.031).distance_to(center))
				if previous.is_finite():hand=maxf(hand,previous.distance_to(body.palm(0))*fps)
				previous=body.palm(0)
				floor_min=minf(floor_min,pos.y-dish.y)
				top=maxf(top,pos.y-dish.y)
				if t>1.58 and t<1.76:
					var delta=pos-dish
					drift=maxf(drift,Vector2(delta.x,delta.z).length())
				last=pos
			print("lift cut ",i," at ",fps," contact ",err," height ",top)
			pre=maxf(pre,err)
			lift=minf(lift,top)
			lip_gap=maxf(lip_gap,reach)
			actor.free()
	print("contact ",pre," hold ",grip," min ",floor_min," height ",lift," drift ",drift," peak ",speed," hand ",hand," rim ",lip_gap)
	assert(pre<.025 and grip<.001 and floor_min>-.006 and lift>.26 and lip_gap<.012)
	assert(drift<.04 and speed<1.1 and hand<3.)
	print("PASS bowl waits at stand, palms close, lift and controlled turn toward lips")
	quit()
