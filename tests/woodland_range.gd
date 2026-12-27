extends SceneTree

const Journal = preload("res://atlas/field_journal.gd")
const Population = preload("res://atlas/herbivore_population.gd")
const Places = preload("res://atlas/settlement_catalog.gd")
const RangeLife = preload("res://atlas/woodland_range.gd")

func _initialize() -> void:
	check_live_candidates()
	check_calendar()
	check_scene_and_den()
	check_shortage()
	check_saved_state()
	check_settlements()
	print("PASS woodland ranges, independent hunts, litter survival, grazing, scarcity, calendar replay and migration")
	quit()

func check_live_candidates() -> void:
	var scene := preload("res://atlas/local_wildlife.gd").new()
	root.add_child(scene)
	scene.build(190)
	assert(not scene.choose_quarry().is_empty())
	var journal := Journal.new()
	var pop := journal.herd_for("洛阳",190,0)
	scene.sync_population(pop)
	scene.bind_life_history(journal.town_history("洛阳"))
	scene.history.hour = 17
	scene.hour = 17.75
	scene.animate(0.,0.)
	var chased := false
	for i in 600:
		scene.animate(i/24.,1./24.)
		chased = chased or not scene.quarry.is_empty()
		if not scene.carcass.is_empty(): break
	assert(chased and not scene.carcass.is_empty() and pop.range_state.last_hunt==0)
	var survivor: Dictionary = pop.animals.filter(func(a): return a.alive and a.id>=3)[0]
	var actor: Dictionary = scene.animals[survivor.id]
	# Isolate one deer by the den. Neither a fast-forward nor visiting from
	# another town should let this pack hunt again before day thirty.
	for deer in scene.animals: deer.home = scene.FIRST_HOMES[0]
	actor.home = scene.WOLF_DEN
	actor.body.position = scene.wolves[0].body.position
	journal.advance_herds(29,"洛阳")
	assert(not RangeLife.ready_to_hunt(pop) and scene.choose_quarry().is_empty())
	journal.advance_herds(30,"洛阳")
	assert(RangeLife.ready_to_hunt(pop) and is_same(scene.choose_quarry(),actor))
	survivor.born = pop.day-9
	assert(not RangeLife.eligible_prey(pop,survivor) and scene.choose_quarry().is_empty())
	survivor.born -= 1
	assert(RangeLife.eligible_prey(pop,survivor) and is_same(scene.choose_quarry(),actor))
	survivor.mother = 1
	assert(not RangeLife.eligible_prey(pop,survivor) and scene.choose_quarry().is_empty())
	assert(not RangeLife.eligible_prey(pop,pop.animals[0]))
	scene.free()

func check_calendar() -> void:
	var journal := Journal.new()
	var fast := Journal.new()
	for town in ["柳溪村","武威","交趾"]:
		journal.herd_for(town,190,0)
		fast.herd_for(town,190,0)
	for day in range(1,1201): journal.advance_herds(day)
	fast.advance_herds(1200)
	assert(journal.snapshot()==fast.snapshot())
	var first_visit := Journal.new()
	for town in journal.deer_populations:
		first_visit.herd_for(town,190,1200)
	assert(first_visit.snapshot()==journal.snapshot())
	var saved: Dictionary = bytes_to_var(var_to_bytes(journal.snapshot()))
	var copy := Journal.new()
	assert(copy.restore(saved,1200*24))
	copy.advance_herds(7200)
	journal.advance_herds(7200)
	assert(copy.snapshot()==journal.snapshot())
	for town in journal.deer_populations:
		var pop: Dictionary = journal.deer_populations[town]
		assert(Population.valid(pop))
		assert(pop.animals.any(func(a): return a.alive))
		assert(pop.animals.any(func(a): return a.mother>=0 and a.born>0))
		var state: Dictionary = pop.range_state
		assert(state.dispersed>0 and state.prey>=3)
		var prey: Dictionary = pop.animals[state.prey]
		assert(prey.cause=="被狼捕食" and prey.died==state.last_hunt)
		var notes: Dictionary = journal.town_history(town)
		assert(notes.pack.hour==prey.died*24 and notes.pack.fullness>0.)
		assert(notes["狼/0"].back().hour==notes.pack.hour)
		assert(notes["狼/1"].back().hour==notes.pack.hour)
		assert(notes["鹿/%d"%prey.id].back().hour==notes.pack.hour)

func check_scene_and_den() -> void:
	var journal := Journal.new()
	var pop := journal.herd_for("柳溪村",190,0)
	var state: Dictionary = pop.range_state
	journal.advance_herds(40,"柳溪村")
	assert(state.pups>0 and state.last_hunt==-1)
	var litter: int = state.pups
	var before: int = state.reserves
	assert(Population.kill(pop,3,pop.day,"被狼捕食"))
	assert(not Population.kill(pop,3,pop.day,"被狼捕食"))
	assert(state.reserves>before and state.prey==3)
	assert(RangeLife.hunt(pop,pop.animals)==-1)
	journal.advance_herds(250,"柳溪村")
	assert(state.pups==0 and state.dispersed==litter)
	journal.advance_herds(1200,"柳溪村")
	assert(state.last_hunt==40 and state.reserves==0)
	assert(not journal.animal_histories.has("柳溪村"))
	assert(pop.animals.filter(func(a): return a.cause=="被狼捕食").size()==1)

func check_shortage() -> void:
	var journal := Journal.new()
	var dry := journal.herd_for("敦煌",190,0)
	var warm := journal.herd_for("南海",190,0)
	assert(Population.capacity(dry)<Population.capacity(warm))
	for pop in [dry,warm]:
		pop.range_state.food = 0
		Population.advance(pop,70,true,3)
	assert(dry.range_state.food==0 and warm.range_state.food>50)
	assert(warm.animals.all(func(a): return a.condition==100))
	assert(dry.animals.any(func(a): return a.alive and a.condition<60))
	var weak: Dictionary = dry.animals.filter(func(a): return a.alive and a.condition<60)[0]
	var prior: int = weak.condition
	Population.advance(dry,110,true,1)
	assert(weak.alive and weak.condition>prior)
	var starved := journal.herd_for("武威",190,0)
	starved.range_state.food = 0
	starved.animals[3].condition = 1
	Population.advance(starved,10,true,3)
	assert(starved.animals[3].cause=="缺食衰竭" and Population.valid(starved))

func check_saved_state() -> void:
	var original := Journal.new()
	var legacy := Population.create("deer",190,2)
	original.deer_populations["洛阳"] = legacy
	var book := Journal.new()
	assert(book.restore(original.snapshot(),48))
	var herd := book.herd_for("洛阳",190,2)
	assert(herd.animals.all(func(a): return a.condition==100))
	assert(herd.range_state.prey==-1 and herd.range_state.habitat=="中原林缘")
	for key in ["pups","food","reserves","prey","last_hunt","habitat"]:
		var damaged := book.snapshot().duplicate(true)
		damaged.deer_populations["洛阳"].range_state[key] = "北地林缘" if key=="habitat" else 9999
		assert(not Journal.new().restore(damaged,48))
	var invalid := book.snapshot().duplicate(true)
	invalid.deer_populations["洛阳"].animals[1].condition = 0
	assert(not Journal.new().restore(invalid,48))

func check_settlements() -> void:
	var journal := Journal.new()
	var habitats := {}
	for city: Array in Places.CITIES:
		var herd := journal.herd_for(city[0],190,0)
		habitats[herd.range_state.habitat] = true
	assert(habitats.size()==5)
	journal.advance_herds(400)
	assert(journal.deer_populations.size()==Places.CITIES.size())
	assert(Journal.new().restore(journal.snapshot(),400*24))
