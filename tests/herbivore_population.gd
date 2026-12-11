extends SceneTree

const Population = preload("res://atlas/herbivore_population.gd")

func _initialize() -> void:
	for kind in ["deer","zebra"]:
		check_calendar(kind)
	check_health_and_pregnancy()
	check_empty()
	print("PASS stable herbivore families, pregnancy, growth, health, old age, deaths, density and calendar replay")
	quit()

func check_calendar(kind: String) -> void:
	var group := Population.create(kind,190,1)
	assert(Population.valid(group))
	var initial: int = group.animals.size()
	var dam: Dictionary = group.animals[5]
	assert(dam.due>group.day and dam.sex=="F")
	var due: int = dam.due
	var calf_size := Population.size_factor(group,group.animals[4])
	var duplicate: Dictionary = bytes_to_var(var_to_bytes(group))
	var from_save := duplicate.duplicate(true)
	Population.advance(duplicate,1200)
	for day in range(2,1201): Population.advance(from_save,day)
	assert(Population.valid(duplicate) and duplicate==from_save, "Skipping days must yield identical descendants and outcomes")
	Population.advance(group,due-1)
	assert(Population.valid(group))
	assert(group.animals.filter(func(a: Dictionary): return a.mother==5).is_empty())
	Population.advance(group,due)
	var young: Array = group.animals.filter(func(a: Dictionary): return a.mother==5)
	assert(young.size()==1 and young[0].born==due and young[0].alive and young[0].father==0)
	assert(Population.stage(group,young[0])=="幼年" and Population.size_factor(group,young[0])<.7)
	assert(Population.size_factor(group,group.animals[4])>calf_size)
	assert(not group.animals[8].sick and group.events.any(func(e): return "病愈" in e.text or "病亡" in e.text))
	var victim: int = young[0].id
	assert(Population.kill(group,victim,due,"捕食"))
	assert(not Population.kill(group,victim,due,"捕食"))
	Population.advance(group,due+500)
	assert(not group.animals[victim].alive and group.animals[victim].died==due and group.animals[victim].cause=="捕食")
	assert(group.animals[initial-1].cause in ["病亡","衰老"])
	var bad := group.duplicate(true)
	bad.animals[victim].alive = true
	assert(not Population.valid(bad))
	bad = group.duplicate(true)
	bad.animals[4].mother = 4
	assert(not Population.valid(bad))

	for year in range(2,18):
		Population.advance(group,due+year*360)
		assert(Population.valid(group))
		var alive: Array = group.animals.filter(func(a: Dictionary): return a.alive)
		assert(alive.size()>0 and alive.size()<=Population.RULES[kind].capacity)
	assert(group.events.size()<=Population.EVENT_LIMIT and group.animals.size()>initial)

func check_empty() -> void:
	var group := Population.create("zebra",191,1)
	for a in group.animals: assert(Population.kill(group,a.id,1,"捕食"))
	Population.advance(group,30000)
	assert(group.animals.size()==24 and Population.valid(group))
	assert(group.animals.all(func(a): return not a.alive))

func check_health_and_pregnancy() -> void:
	var outcomes := {}
	for seed_value in 100:
		var group := Population.create("zebra",seed_value,1)
		var ill: Dictionary = group.animals[8]
		Population.advance(group,ill.sick_until)
		assert(not ill.sick)
		if ill.alive:
			outcomes["recovered"] = true
		else:
			assert(ill.cause=="病亡")
			outcomes["died"] = true
		if outcomes.size()==2: break
	assert(outcomes.size()==2)
	var group := Population.create("deer",192,1)
	var due: int = group.animals[5].due
	Population.kill(group,5,1,"捕食")
	Population.advance(group,due)
	assert(group.animals.all(func(a): return a.mother!=5))
	var female_only := Population.create("zebra",193,1)
	for a in female_only.animals:
		if a.sex=="M": Population.kill(female_only,a.id,1,"捕食")
	# A mother can deliver a calf after the sire dies. No new pregnancies
	# occur until a surviving male descendant reaches breeding age.
	var pregnant: Array = female_only.animals.filter(func(a): return a.due>=0)
	var founders: int = female_only.animals.size()
	Population.advance(female_only,370)
	var births: Array = female_only.animals.slice(founders)
	assert(not births.is_empty() and births.size()<=pregnant.size())
	for calf in births:
		assert(female_only.animals[calf.mother] in pregnant)
		assert(calf.father>=0 and not female_only.animals[calf.father].alive)
	assert(female_only.animals.all(func(a): return a.due<0))
