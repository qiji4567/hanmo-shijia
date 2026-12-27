extends SceneTree
## Run the normal atlas clock with a named commuter selected. Pass
## --fixed-fps 24 or 60 so the measurements cover real street seconds.
const Stride=preload("res://atlas/resident_stride.gd")
const Meal=preload("res://atlas/resident_meal.gd")
func _initialize():run.call_deferred()

func run():
	var game=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(game)
	game.automatic=false
	game.advance_time(1.73)
	game.visit(0)
	var d=game.district
	var town=d.townsfolk
	var i=14
	d.street()
	d.observe_resident(i)
	await process_frame
	await process_frame
	var record=town.assignments[i]
	var state=town.states[i]
	var row=town.people[i]
	var actor=row[0]
	var food=actor.get_meta("meal_motion")
	var gait=actor.get_meta("stride_driver")
	assert(food.near and d.watched==i and state.status=="赴工")
	var normal=game.STREET_HOURS_PER_SECOND
	var focused=game.observation_clock_rate()
	var observed=town.street_rate(-1,state.position,normal)
	assert(focused<normal and observed<=focused)
	assert(town.street_rate(-1,Vector3.INF,normal)==normal)
	assert(town.street_rate(-1,Vector3.ONE*25000.,normal)==normal)
	var limit=record.commute.length*2.*focused
	var before=town.current_hour
	var start=actor.position
	var previous=actor.position
	var toe=[Vector3.INF,Vector3.INF]
	var held=0
	var slip=0.
	var min_speed=INF
	var max_speed=.0
	var wrist=.0
	var lip=.0
	var bites=0
	var paused=0
	var behind=0.
	var resets=gait.restarts
	var fps=24 if not OS.has_environment("PACE_FPS") else OS.get_environment("PACE_FPS").to_int()
	game.automatic=true
	for k in fps*6:
		await process_frame
		var speed=previous.distance_to(actor.position)*fps
		previous=actor.position
		if k>1:
			min_speed=minf(min_speed,speed)
			max_speed=maxf(max_speed,speed)
		assert(state.name==record.profile.name and state.quantity==0 and state.position==actor.position)
		assert(state.status=="赴工" and food.active and game.automatic)
		var distance=record.commute.length*(1.-(record.job.start-town.current_hour)*2.)
		var expected=town.along(record.commute,distance)
		behind=maxf(behind,expected.distance_to(Vector2(actor.position.x,actor.position.z)))
		wrist=maxf(wrist,rad_to_deg(food.angle))
		if food.bite>.99:
			lip=maxf(lip,food.spoon.to_global(Meal.EDGE).distance_to(actor.to_global(food.lip)))
			bites+=1
		for j in 2:
			var rig=gait.rigs[j]
			var sole=rig.to_global(rig.get_bone_global_pose(2)*(Vector3.DOWN*Stride.ANKLE))
			var u=fposmod(gait.phase+j,2.)
			if u>.27 and u<.74 and gait.strength>.999 and k>fps*.4:
				if toe[j].is_finite():
					held+=1
					slip=maxf(slip,sole.distance_to(toe[j]))
				toe[j]=sole
			else:toe[j]=Vector3.INF
	print("Commute ",record.profile.name," at ",fps," Hz length ",record.commute.length," rate ",focused," normal ",normal," calendar ",before,"..",town.current_hour)
	print("Distance ",actor.position.distance_to(start)," expected speed ",limit," observed ",min_speed,"..",max_speed," travel error ",behind)
	print("Stance ",held," support slip ",slip," lip error ",lip," bite ",bites," wrist ",wrist," resets ",gait.restarts-resets)
	assert(absf(min_speed-limit)<.03 and absf(max_speed-limit)<.03 and behind<.002)
	assert(held>=fps and slip<.004 and lip<.003 and bites>4 and wrist<36. and gait.restarts==resets)
	game.automatic=false
	var stopped=actor.position
	for k in fps/2:
		await process_frame
		if gait.strength<.001:paused+=1
	assert(actor.position==stopped and paused>3)
	d.leave()
	await process_frame
	assert(game.district==null and game.cam.current)
	game.free()
	print("PASS normal atlas commute, calendar, feet and bite while moving, pause, return")
	quit()
