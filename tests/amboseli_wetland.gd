extends SceneTree
const Watch = preload("res://atlas/amboseli_watch.gd")
const Marsh = preload("res://atlas/amboseli_wetland.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var watch := Watch.new()
	root.add_child(watch)
	watch.set_process(false)
	var marsh := watch.wetland
	var old := watch.encounter.duplicate(true)
	old.erase("wetland")
	assert(Watch.valid_encounter(old,watch.population))
	watch.follow_eagle.button_pressed = true
	assert(not watch.follow_lion.button_pressed)
	var caught := -1
	var saw_swoop := false
	var saw_dive := false
	for tick in 2400:
		watch.advance_herd(.05)
		if marsh.state.phase==Marsh.SWOOP:
			saw_swoop = true
			for id in Marsh.FISH_COUNT:
				if marsh.swimming_point(id).y < marsh.fish_point(id,marsh.state.time).y-.05: saw_dive = true
		if marsh.state.phase==Marsh.CARRY:
			caught = marsh.state.target
			assert(marsh.fish[caught].visible and marsh.eagle.position.distance_to(marsh.fish[caught].position)<.25)
			break
	assert(saw_swoop and caught>=0)
	assert(watch.reading.text.contains("携鱼") and watch.camera.fov<14.)
	var saved := watch.encounter.duplicate(true)
	assert(Watch.valid_encounter(saved,watch.population))
	var bad := saved.duplicate(true)
	bad.wetland.taken = 0
	assert(not Watch.valid_encounter(bad,watch.population))
	var where := marsh.eagle.position
	var population := watch.population
	watch.free()
	watch = Watch.new()
	watch.population = population
	watch.encounter = saved
	root.add_child(watch)
	watch.set_process(false)
	marsh = watch.wetland
	assert(marsh.state.phase==Marsh.CARRY and where.distance_to(marsh.eagle.position)<.001)
	var fed := false
	for tick in 820:
		watch.advance_herd(.1)
		fed = fed or marsh.state.phase==Marsh.EAT
	assert(fed and marsh.state.phase==Marsh.REST)
	assert(marsh.state.taken==1<<caught and not marsh.fish[caught].visible)
	watch.follow_eagle.button_pressed = true
	watch.follow_lion.button_pressed = true
	assert(not watch.follow_eagle.button_pressed)
	# Stage a final approach to a fish already deep enough to escape.
	marsh.state.phase = Marsh.SWOOP
	marsh.state.target = (caught+1)%Marsh.FISH_COUNT
	var target: int = marsh.state.target
	marsh.state.time = fposmod(PI*.5-target*2.3,TAU)/.61
	marsh.state.elapsed = Marsh.OUT_SECONDS
	marsh.state.aim = marsh.fish_point(target,marsh.state.time)
	marsh.advance(.001)
	assert(marsh.state.phase==Marsh.RETURN and marsh.state.taken==1<<caught)
	Watch.Population.advance(population,population.day+1)
	watch.sync_population(population)
	assert(marsh.state.phase==Marsh.PERCH and marsh.state.taken==0)
	# Trace several observation windows to cover the school diving at an incoming bird.
	for tick in 2200:
		marsh.advance(.05)
		if marsh.state.phase==Marsh.REST:
			marsh.set_day({},1)
		for id in Marsh.FISH_COUNT:
			if marsh.swimming_point(id).y < marsh.fish_point(id,marsh.state.time).y-.05: saw_dive = true
		if saw_dive: break
	assert(saw_dive)
	watch.free()
	print("PASS Amboseli eagle, fleeing fish, missed strike, captured meal, optics and save continuity")
	quit()
