extends SceneTree

const Aviary = preload("res://atlas/meadow_raptors.gd")
const Wildlife = preload("res://atlas/local_wildlife.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var meadow := Wildlife.new()
	root.add_child(meadow)
	assert(meadow.avian==null and meadow.avian_subjects("test","柳溪村").is_empty())
	var state := {}
	meadow.bind_avian(state,10)
	var aviary := meadow.avian
	assert(aviary.flock.size()==8 and Aviary.valid_state(state,10))
	var watch := meadow.avian_subjects("test","柳溪村")
	assert(watch.size()==9 and watch[0].species=="雀鹰" and watch[1].species=="树麻雀")
	var escaped := state.duplicate(true)
	var witnessed_alarm := false
	var saw_flight := false
	var saw_meal := false
	var lost_id := -1
	for i in 1500:
		aviary.animate(i/60.,1./60.,10.,10,Vector3.INF)
		for bird in aviary.flock:
			witnessed_alarm = witnessed_alarm or bird.activity=="抬头警戒"
			saw_flight = saw_flight or bird.activity=="惊飞避入篱丛"
		if aviary.phase==Aviary.Phase.CARRY and lost_id<0:
			lost_id = state.flock[state.meal].id
			assert(aviary.hawk.body.position.distance_to(aviary.flock[state.meal].body.position)<.18)
			assert(Aviary.valid_state(state,10))
		if aviary.phase==Aviary.Phase.EAT and state.remaining<Aviary.EATING_SECONDS:
			saw_meal = true
			break
	assert(witnessed_alarm and saw_flight and saw_meal and lost_id>=0)
	var reentry := Wildlife.new()
	root.add_child(reentry)
	reentry.bind_avian(state,10)
	assert(reentry.avian.phase==Aviary.Phase.EAT)
	assert(reentry.avian.hawk.body.position.distance_to(reentry.avian.flock[state.meal].body.position)<.15)
	for i in 800:
		reentry.avian.animate(i*.05,.05,10.,10,Vector3.INF)
	assert(state.meal==-1 and reentry.avian_subjects("test","柳溪村").size()==8)
	var original_slot := lost_id % Aviary.COUNT
	assert(state.flock[original_slot].lost==10)
	var bad := state.duplicate(true)
	bad.flock[original_slot].lost = 20
	assert(not Aviary.valid_state(bad,10))
	# A later visitor is a distinct individual; old observations keep their ID.
	reentry.avian.animate(0.,0.,10.,10+8*24,Vector3.INF)
	assert(Aviary.valid_state(state,10+8*24) and state.flock[original_slot].id!=lost_id)
	assert(reentry.avian_subjects("test","柳溪村").size()==9)
	# Alarm from a walking observer gives the flock a head start on a real pursuit.
	aviary.bind(escaped,10)
	aviary.rest = 0.
	aviary.animate(0.,.02,10.,10,Vector3.INF)
	assert(aviary.phase==Aviary.Phase.PURSUIT)
	aviary.hawk.body.position = Aviary.PERCH+Vector3(-5.,0,0)
	for i in 180:
		aviary.animate(i/60.,1./60.,10.,10,Aviary.PATCH)
	assert(escaped.last_meal==-1 and "落空" in aviary.result)
	aviary.animate(0.,0.,23.,23,Vector3.INF)
	for bird in aviary.flock:
		assert(bird.body.position.is_equal_approx(bird.cover) and bird.activity=="篱中夜栖")
	assert(Aviary.valid_state({},10) and not Aviary.valid_state({"meal":0},10))
	meadow.free()
	reentry.free()
	print("PASS sparrowhawk pursuit, flock escape, meal, night shelter and persistent prey identity")
	quit()
