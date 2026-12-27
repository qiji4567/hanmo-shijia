extends SceneTree
const Landing=preload("res://atlas/porter_rest.gd")
func _initialize():run.call_deferred()

func run():
	var game=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(game)
	game.automatic=false
	game.visit(0)
	var d=game.district
	d.street()
	var folk=d.households
	var routes=folk.street_evening.routines.filter(func(r):return r.load_prop!=null)
	var shifts={}
	var baskets=[]
	var worst=0.
	var reach_error=0.
	var floor_error=0.
	var wrist=0.
	var elbow_speed=0.
	var ids={}
	for r in routes:
		r.checkpoint=Vector3.INF
		r.was_free=false
		r.prior_elbow=Vector3.INF
		ids[r.row[0].name]=r.row[0]
	for k in 360:
		var t=k*.15
		for r in routes:
			if r.stage=="homeward" and r.position.distance_to(r.seat)<2.:
				d.camera.position=r.seat+r.home.basis*Vector3(1.4,1.6,2.65)
				d.camera.look_at(r.seat+Vector3.UP*.88)
		folk.animate(t,20.25)
		for r in routes:
			if r.stage!="porch":continue
			assert(r.row[0]==ids[r.row[0].name] and r.load_prop.is_visible_in_tree())
			var at=r.load_prop.to_global(Landing.REST)
			if r.porch_time>=Landing.TOUCH:
				if r.checkpoint.is_finite():worst=maxf(worst,at.distance_to(r.checkpoint))
				else:r.checkpoint=at
			if not r.visual.get("active",false):continue
			var model=r.visual.model
			var hand=model.rig.get_bone_global_pose(model.limbs[1]+3)
			var grip=r.load_prop.to_local(model.global_transform*(hand*model.POLE_CENTER))-Landing.REST
			var err=Vector2(grip.x,grip.y).length()
			if r.porch_time<=Landing.TOUCH:
				assert(model.activity=="carry" and not r.eating)
				var w=model.rig.get_bone_pose_rotation(model.limbs[1]+3)
				wrist=maxf(wrist,(w*Vector3.DOWN).angle_to(Vector3.DOWN))
				var elbow=model.rig.get_bone_global_pose(model.limbs[1]+2).origin
				if r.prior_elbow.is_finite():elbow_speed=maxf(elbow_speed,elbow.distance_to(r.prior_elbow)/.15)
				r.prior_elbow=elbow
				if err>reach_error:
					reach_error=err
					print("peak ",r.row[0].name," ",r.porch_time," error ",err)
				shifts[r.row[0].name]=true
			if r.porch_time>=Landing.END and r.eating:
				assert(err>.13 and not model.haft_active)
				if not r.was_free:
					for hook in r.baskets.hooks:
						var foot=hook.to_global(Vector3.DOWN*Landing.DEPTH)
						floor_error=maxf(floor_error,absf(foot.y-d.land.height_at(foot.x,foot.z)))
						for prev in baskets:assert(foot.distance_to(prev)>.366)
						baskets.append(foot)
					r.was_free=true
		if routes.all(func(r):return r.stage=="porch" and r.porch_time>=12.):break
	print("seen ",shifts," baskets ",baskets.size()," anchor shift ",worst," floor ",floor_error," grip ",reach_error," wrist degrees ",rad_to_deg(wrist)," elbow speed ",elbow_speed)
	assert(shifts.size()>=2 and baskets.size()>=4 and worst<.001 and floor_error<.002 and reach_error<.005 and wrist<deg_to_rad(58.) and elbow_speed<1.35)
	assert(routes.all(func(r):return r.stage=="porch" and r.leg==r.points.size()))
	print("PASS live homeward roster, arm reach, ground contact, stable baskets and dinner")
	quit()
