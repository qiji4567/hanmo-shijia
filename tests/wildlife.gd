extends SceneTree

var failed:=false

func check(condition:bool,message:String)->void:
	if not condition:
		failed=true
		printerr(message)

func _initialize()->void:
	var wildlife=preload("res://atlas/local_wildlife.gd").new()
	root.add_child(wildlife)
	wildlife.build(193)
	check(wildlife.birds.size()==12 and wildlife.wolves.size()==2,"Expected both flocks and the wolf pair")
	for sample in [[2.,"夜栖"],[6.25,"飞行"],[9.,"觅食"],[13.,"午歇"],[16.,"觅食"],[22.,"夜栖"]]:
		wildlife.hour=sample[0]
		wildlife.animate(10.,0.)
		for bird in wildlife.birds:
			check(bird.activity==sample[1],"Incorrect bird activity at %.2f"%sample[0])
			match bird.activity:
				"夜栖","午歇":
					check(bird.body.position.is_equal_approx(bird.perch),"Resting bird must be supported by its branch")
				"飞行":
					check(bird.body.position.y>bird.patch.y+.5,"Departing bird must clear the meadow")
				"觅食":
					check(bird.body.position.is_equal_approx(bird.patch),"Feeding bird must stand on the ground")
	wildlife.hour=10.
	wildlife.animate(10.,0.)
	var den:Vector3=wildlife.wolves[0].body.position
	wildlife.hour=14.
	wildlife.animate(18.,0.)
	check(den.is_equal_approx(wildlife.wolves[0].body.position),"Resting wolf drifted")
	wildlife.hour=19.
	wildlife.animate(22.,0.)
	check(den.distance_to(wildlife.wolves[0].body.position)>2.,"Wolf did not patrol at dusk")
	var species=preload("res://atlas/field_species.gd")
	for kind in ["fox","boar","yak"]:
		var animal:Dictionary=species.spawn(wildlife,kind,Vector3.ZERO,.4)
		var mesh:MeshInstance3D=animal.walker
		var leg_weights:=Array(mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2])
		check(leg_weights.any(func(w:Vector2):return w.x==1.) and leg_weights.any(func(w:Vector2):return w.x==2.),
			"Missing diagonal foot groups for "+kind)
		var active_hour:=19.5 if kind=="fox" else 10.
		species.animate(animal,12.,4,active_hour,0.)
		var previous:Vector3=animal.body.position
		species.animate(animal,12.01,4,active_hour,0.)
		var travel:Vector3=(animal.body.position-previous).normalized()
		check(travel.dot(animal.body.basis.x.normalized())>.98,"Walking backwards: "+kind)
	if not failed: print("PASS feeding, roosts, patrols, diagonal foot groups and travel headings")
	wildlife.hour=10.
	var bird:Dictionary = wildlife.birds[0]
	var deer:Dictionary = wildlife.animals[0]
	var observer:Vector3 = deer.body.position + Vector3.LEFT * 12.
	var original:Vector3 = deer.body.position
	for frame in 15:
		wildlife.animate(22. + frame * 0.05, 0.05, observer)
	check(deer.activity == "抬头警戒" and original.is_equal_approx(deer.body.position), "A deer should pause when a pedestrian comes into view")
	observer = original + Vector3.LEFT * 4.
	for frame in 20:
		wildlife.animate(23. + frame * 0.05, 0.05, observer)
	check(deer.activity == "转身逃开" and deer.body.position.distance_to(observer) > 6.0, "A closer pedestrian should send the deer away")
	check(deer.body.basis.x.dot(deer.body.position - observer) > 0., "A fleeing deer should face its path")
	observer = bird.patch
	wildlife.animate(25., 0.2, observer)
	check(bird.activity == "受惊飞起" and bird.body.position.y > bird.patch.y, "A feeding bird should lift off")
	for frame in 40:
		wildlife.animate(25. + frame * 0.05, 0.05, observer)
	check(bird.body.position.is_equal_approx(bird.perch), "A flushed bird should land on its supporting branch")
	wildlife.animate(27.1, 0.1)
	check(bird.activity == "在枝上警戒", "A bird should wait before returning")
	for frame in 190:
		wildlife.animate(27.2 + frame * 0.05, 0.05)
	check(bird.activity == "觅食" and bird.body.position.is_equal_approx(bird.patch), "After a quiet interval, the bird should return to forage")
	check(deer.activity in ["低头啃草","抬头走动"], "Undisturbed deer should resume grazing")
	for h in [1.,13.]:
		wildlife.hour = h
		wildlife.animate(41.,.25)
		var bed: Vector3 = deer.body.position
		wildlife.animate(45.,.25)
		check(deer.activity == "卧息反刍" and bed.is_equal_approx(deer.body.position) and bed.y < -.3,
			"Quiet deer should fold their legs and stay bedded during their rest period")
		wildlife.animate(45.2,.2,bed+Vector3.RIGHT*4.)
		check(deer.activity == "转身逃开" and absf(deer.body.position.y)<.01,"A resting deer should rise when startled")
	check_wolf_hunt()
	check_hunter_priority()
	check_escape()
	if not failed: print("PASS wildlife schedules, fear, pursuit, escape, shared feeding and satiety")
	wildlife.free()
	quit(1 if failed else 0)

func check_wolf_hunt() -> void:
	var wildlife=preload("res://atlas/local_wildlife.gd").new()
	root.add_child(wildlife)
	wildlife.build(193)
	wildlife.hour=17.75
	wildlife.animate(0.,0.)
	var saw_pursuit := false
	var saw_flight := false
	var shared := false
	var down: Dictionary = {}
	for i in 1100:
		wildlife.animate(i*.05,.05)
		saw_pursuit = saw_pursuit or not wildlife.quarry.is_empty()
		saw_flight = saw_flight or wildlife.animals.any(func(a):return a.activity=="躲狼奔逃")
		if down.is_empty() and not wildlife.carcass.is_empty():
			down = wildlife.carcass
			var hip:Vector3=down.fallen_at-.49*down.body.basis.x+Vector3.UP*.923*down.body.scale.y
			check(wildlife.wolves.any(func(w):return (w.body.transform*w.rig.muzzle_point()).distance_to(hip)<.27),
				"A wolf muzzle must reach the actual haunch before a deer falls")
		if wildlife.wolves.all(func(w):return w.activity=="低头分食鹿肉"):
			shared = true
			check(wildlife.wolves.all(func(w):return w.body.position.distance_to(down.fallen_at)<1.05),"Both wolves must reach the carcass before eating")
	check(saw_pursuit and saw_flight and shared,"The natural dusk encounter must show fear, chase and feeding")
	check(not down.is_empty() and not down.alive and down.roll>1.4 and down.meat_left<.001,"The downed deer should stay still, with its meal consumed")
	check(wildlife.pack_fullness>.95 and wildlife.wolves.all(func(w):return w.activity=="饱食歇息"),"A fed pack should return to rest")
	check(wildlife.animals.filter(func(a):return not a.alive).size()==1,"A satisfied wolf should leave the rest of the deer alive")
	wildlife.free()

func check_escape() -> void:
	var wildlife=preload("res://atlas/local_wildlife.gd").new()
	root.add_child(wildlife)
	wildlife.build(193)
	wildlife.hour=17.75
	# An adult has a head start; the fawn is outside the wolves' search radius.
	wildlife.animals[4].body.position = Vector3(-91.,0.,110.)
	var started := false
	for i in 240:
		wildlife.animate(i*.05,.05)
		started = started or not wildlife.quarry.is_empty()
	check(started and wildlife.quarry.is_empty() and wildlife.recover_time>0., "Wolves should give up when outrun")
	check(wildlife.animals.all(func(a):return a.alive) and wildlife.pack_fullness==0.,"An unsuccessful chase cannot provide food")
	wildlife.free()

func check_hunter_priority() -> void:
	var wildlife=preload("res://atlas/local_wildlife.gd").new()
	root.add_child(wildlife)
	wildlife.build(193)
	wildlife.hour = 17.75
	wildlife.animate(0.,0.)
	var deer: Dictionary = wildlife.animals[4]
	var start: Vector3 = deer.body.position
	# From opposite directions: following the nearby observer's escape vector
	# here would send the deer back toward the pursuing pack.
	var wolf: Vector3 = wildlife.wolves[0].body.position
	var away := (start-wolf).normalized()
	wildlife.animate(.1,.1,start+away)
	check(not wildlife.quarry.is_empty() and deer.activity=="躲狼奔逃" and away.dot(deer.body.position-start)>.2,"Actual pursuit must outrank a nearer observer")
	wildlife.free()
