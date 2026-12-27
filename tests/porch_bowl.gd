extends SceneTree
func _initialize():call_deferred("run")
func run():
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.advance_time(7.45)
	atlas.visit(0)
	var d=atlas.district
	d.select_view(1)
	d.street()
	var f=d.households
	var sample:=0
	var guests=f.street_evening.routines.filter(func(r):return r.has("stand") and r.eating)
	for r in guests:
		var actor=r.row[0]
		var stand=r.stand
		var prev=Vector3.INF
		var jump:=0.
		var end_error:=0.
		var lifted:=0.
		var released:=0.
		var low:=INF
		var checked:=0
		d.camera.global_position=stand.global_position+stand.global_basis*Vector3(1.,1.,1.)
		d.camera.look_at(stand.global_position+Vector3.UP*.8)
		f.street_evening.last_time=-1.
		f.animate(0.,17.46)
		for frame in 290:
			f.animate((frame+1)/24.,17.46)
			if r.porch_time<8.:continue
			var body=r.visual.model
			var bowl=r.meal
			var spot=f.to_global(r.dish_spot)
			assert(r.visual.active and stand.visible and bowl.visible)
			var palm=(body.palm(1)+body.palm(0))*.5
			if prev!=Vector3.INF:jump=maxf(jump,prev.distance_to(bowl.global_position))
			prev=bowl.global_position
			if r.porch_time<10.17:
				lifted=maxf(lifted,bowl.global_position.y-spot.y)
				assert(palm.distance_to(bowl.global_position)<.04)
			if r.porch_time>=10.17 and r.porch_time<10.34:
				end_error=maxf(end_error,palm.distance_to(spot-Vector3.UP*.031))
				checked+=1
			if r.porch_time>=10.34:
				assert(bowl.global_position.distance_to(spot)<.001)
				released=maxf(released,palm.distance_to(spot))
			low=minf(low,bowl.global_position.y-spot.y)
		print("Dinner ",actor.name," age ",actor.get_meta("family_age",0)," jump ",jump," grip ",end_error," release ",released," lift ",lifted," low ",low)
		assert(checked>=3 and jump<.09 and end_error<.025 and released>.16 and low>-.006 and lifted>.1)
		sample+=1
		if sample>=3:break
	assert(sample>=3)
	print("PASS ",sample," meals on porch stands, palm contact, stable release")
	quit()
