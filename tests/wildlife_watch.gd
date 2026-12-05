extends SceneTree

const Watch = preload("res://atlas/amboseli_watch.gd")

func _initialize() -> void:
	call_deferred("run")

func count_living(watch: Watch) -> int:
	return watch.herd.filter(func(member: Dictionary): return member.alive).size()

func check_hunt(watch: Watch) -> void:
	var starting_count := count_living(watch)
	assert(starting_count>=20 and watch.families.size()>=3)
	var saw_warning := false
	var saw_flight := false
	var saw_capture := false
	var saw_meal := false
	var carcass: Dictionary = {}
	for i in 1200:
		var before: int = count_living(watch)
		var hunger: float = watch.hunt.hunger
		watch.advance_herd(1./30.)
		var hunt := watch.hunt
		for member in watch.herd:
			saw_warning = saw_warning or member.state==Watch.WATCH_LION
			saw_flight = saw_flight or member.state==Watch.EVADE
			if member.alive:
				assert(member.body.position.y>=-.01)
		if count_living(watch) < before:
			carcass = hunt.target
			assert(saw_warning and saw_flight and not carcass.alive)
			assert(hunt.body.position.distance_to(carcass.body.position)<1.56)
			saw_capture = true
		if hunt.state==hunt.FEED:
			assert(saw_capture and carcass.fall>=.98 and hunt.hunger<hunger)
			assert(hunt.body.position.distance_to(carcass.body.position)<2.5)
			saw_meal = true
		if not carcass.is_empty():
			assert(not carcass.alive and not carcass.bolting and carcass.state=="倒地")
	assert(saw_meal and count_living(watch)==starting_count-1)
	assert(watch.hunt.state==watch.hunt.REST and watch.hunt.hunger<.25)
	var satiety: float = watch.hunt.hunger
	for i in 800: watch.advance_herd(.5)
	assert(watch.hunt.state==watch.hunt.REST and count_living(watch)==starting_count-1)
	assert(is_equal_approx(satiety,watch.hunt.hunger))
	var remaining: float = carcass.meat
	assert(remaining>0. and remaining<carcass.body.scale.x*1.28)
	assert(not watch.population.animals[carcass.id].alive)
	# Once hungry again, a nearby unfinished carcass can feed the lion without another kill.
	watch.hunt.hunger = .72
	watch.hunt.recovery = 0.
	for i in 100: watch.advance_herd(.05)
	assert(count_living(watch)==starting_count-1 and carcass.meat<remaining)

func check_escape(watch: Watch) -> void:
	# A group already in flight has a head start; an exhausted lion must give up.
	var starting_count := count_living(watch)
	var target: Dictionary = watch.herd[0]
	var start: Vector3 = target.body.position-Vector3(0,0,21.)
	watch.hunt.body.position = Vector3(start.x,Watch.Land.ground_height(start.x,start.z),start.z)
	watch.hunt.body.rotation.y = -PI*.5
	watch.hunt.state = watch.hunt.CHASE
	watch.hunt.target = target
	watch.hunt.chase_time = 0.
	for i in 180: watch.advance_herd(.05)
	assert(watch.hunt.state==watch.hunt.REST and watch.hunt.hunger>=.9)
	assert(count_living(watch)==starting_count)

func run() -> void:
	var atlas = preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	atlas.open_nature()
	var book = atlas.nature_panel
	book.tabs.current_tab = book.tabs.get_tab_count()-1
	book.africa_button.pressed.emit()
	var watch: Watch = book.wildlife_watch
	assert(watch != null and not book.book_frame.visible)
	assert(watch.camera.get_world_3d() != atlas.cam.get_world_3d())
	var first_count := count_living(watch)
	check_hunt(watch)
	var meal := watch.hunt.hunger
	var carcass_id: int = watch.hunt.target.id
	watch.closed.emit()
	book.africa_button.pressed.emit()
	watch = book.wildlife_watch
	assert(count_living(watch)==first_count-1 and not watch.members[carcass_id].alive)
	assert(is_equal_approx(watch.hunt.hunger,meal))
	assert(watch.hunt.target.id==carcass_id)
	assert(Watch.valid_encounter(watch.encounter,watch.population))
	watch.closed.emit()
	assert(book.wildlife_watch == null and book.book_frame.visible and not atlas.is_processing())

	# A separate encounter isolates an already-escaping group from the persisted meal.
	watch = Watch.new()
	root.add_child(watch)
	check_escape(watch)
	watch.free()
	watch = Watch.new()
	root.add_child(watch)
	watch.hunt.body.position.x = -100.
	watch.hunt.hunger = .05
	watch.hunt.rest(200.)
	var arrival := {}
	var fed_again := false
	for tick in 2400:
		watch.advance_herd(.08)
		for i in watch.herd.size():
			var animal: Dictionary = watch.herd[i]
			var p: Vector3 = animal.body.position
			assert(p.y >= -.01, "Zebra entered the marsh")
			if animal.state == Watch.DRINK:
				assert(Vector2(p.x,p.z).distance_to(animal.shore)<.13)
				arrival[i] = true
			elif animal.drank and animal.state == Watch.GRAZE:
				fed_again = true
	assert(arrival.size()==watch.herd.size() and fed_again)
	var lead: Vector3 = watch.herd[0].body.position
	watch.camera.position = lead+Vector3(.5,1.65,.5)
	watch.advance_herd(.05)
	assert(watch.herd[0].state==Watch.FLEE)
	assert(watch.herd.any(func(member: Dictionary): return member.family!=watch.herd[0].family and member.state!=Watch.FLEE))
	for tick in 60: watch.advance_herd(.05)
	assert(lead.distance_to(watch.herd[0].body.position)>4.)
	watch.camera.position = Vector3(-70.,2.,76.)
	for tick in 240: watch.advance_herd(.05)
	assert(watch.herd.all(func(member: Dictionary): return member.state != Watch.FLEE))
	var parent: Dictionary = watch.population
	var due := 100000
	for record: Dictionary in parent.animals:
		if record.due>parent.day: due = mini(due,record.due)
	assert(due<parent.day+400)
	Watch.Population.advance(parent,due)
	watch.sync_population(parent)
	var births := 0
	for record: Dictionary in parent.animals:
		if record.born!=parent.day: continue
		var foal: Dictionary = watch.members[record.id]
		var dam: Dictionary = watch.members[record.mother]
		assert(foal.stage=="幼年" and foal.family==dam.family)
		assert(foal.body.scale.x<dam.body.scale.x and foal.body.position.distance_to(dam.body.position)<2.)
		births += 1
	assert(births>0)
	Watch.Population.advance(parent,parent.day+400)
	watch.sync_population(parent)
	assert(count_living(watch)==parent.animals.filter(func(a): return a.alive).size())
	for member in watch.herd:
		var record: Dictionary = parent.animals[member.id]
		assert(is_equal_approx(member.body.scale.x,Watch.Population.size_factor(parent,record)))
		assert(member.sick==record.sick)
		assert(record.alive or parent.day-record.died<=Watch.REMAINS_DAYS)
	watch.free()
	var visits: Array = []
	book.site_requested.connect(func(site: Dictionary): visits.append(site))
	for button in book.tabs.find_children("*","Button",true,false):
		if button.text == "东亚 · 柳溪村林缘": button.pressed.emit()
	assert(visits.size()==1 and atlas.district.town_name=="柳溪村" and atlas.district.selection==7)
	atlas.free()
	print("PASS wildlife visits, warning, flight, capture, feeding, satiety, escape, water and human disturbance")
	quit()
