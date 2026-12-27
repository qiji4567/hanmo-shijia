extends SceneTree

const Wildlife = preload("res://atlas/local_wildlife.gd")
const Population = preload("res://atlas/herbivore_population.gd")
const District = preload("res://atlas/district.gd")
const Journal = preload("res://atlas/field_journal.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var w := Wildlife.new()
	root.add_child(w)
	w.build(193)
	var town := {}
	w.bind_life_history(town)
	w.hour = 10.
	w.history.hour = 34
	w.animate(0.,0.)
	assert(town.is_empty())
	var bird: Dictionary = w.birds[0]
	for i in 80: w.animate(i*.05,.05,bird.patch)
	var frightened: Array = town["草甸鸟/0"]
	assert(frightened.size()==2 and frightened[0].hour==34 and "拍翅" in frightened[0].text)
	assert(not town.has("草甸鸟/6"))
	for i in 200: w.animate(4.+i*.05,.05)
	assert("落回西边草甸" in frightened.back().text and bird.activity=="觅食")

	w.hour = 17.75
	w.history.hour = 41
	var target := -1
	for i in 1000:
		w.animate(14.+i*.05,.05)
		if not w.carcass.is_empty() and w.wolves.all(func(wolf): return wolf.activity=="低头分食鹿肉"):
			target = w.animals.find(w.carcass)
			break
	assert(target>=0 and town.fallen.has(target) and town.pack.prey==target)
	assert("倒下" in town["鹿/%d"%target].back().text)
	assert(town["狼/0"].any(func(note): return "侧" in note.text and note.hour==41))
	assert(town["狼/1"].any(func(note): return "侧" in note.text and note.hour==41))
	var saved: Dictionary = bytes_to_var(var_to_bytes(town))
	var district := District.new()
	root.add_child(district)
	district.build("柳溪村",193,100.,SystemFont.new(),0)
	var restored = district.nature.wildlife
	restored.bind_life_history(saved)
	var active: Array = district.observed_animals()
	var traces: Array = district.observed_animals(true)
	assert(active.size()+1==traces.size() and district.case_subject("deer").index==0)
	var dead: Dictionary = traces.filter(func(a): return a.species=="鹿" and a.index==target)[0]
	assert(dead.life_events==saved["鹿/%d"%target] and dead.activity=="已倒地")
	assert(not restored.animals[target].alive and restored.carcass==restored.animals[target])
	restored.history.hour = 41
	restored.hour = 17.75
	restored.animate(0.,0.)
	assert(saved==town)
	for i in 1200: restored.animate(i*.05,.05)
	assert(restored.carcass.is_empty() and saved.pack.prey==-1 and saved.pack.fullness>.9)
	assert(saved.fallen.size()==1 and not restored.animals[target].alive)
	var notes: Array = []
	for i in 12:
		restored.history.hour += 1
		restored.history.record("狼",0,"巡回窝口。")
		restored.history.record("狼",0,"巡回窝口。")
	notes = saved["狼/0"]
	assert(notes.size()==8 and notes[0].hour+7==notes[7].hour)
	w.free()
	district.free()
	check_population()
	print("PASS per-animal meadow disturbance, pursuit, death, visit history and restored feeding")
	quit()

func check_population() -> void:
	var pop := Population.create("deer",193,0)
	var district := District.new()
	root.add_child(district)
	district.build("柳溪村",193,100.,SystemFont.new(),0)
	var wildlife = district.nature.wildlife
	wildlife.sync_population(pop)
	assert(wildlife.animals.size()==18)
	assert(wildlife.animals[8].sick and wildlife.animals[8].body.visible)
	var legacy := {"fallen":{4:Vector3(-49,0,90)}}
	wildlife.bind_life_history(legacy)
	var event_count: int = pop.events.size()
	wildlife.bind_life_history(legacy)
	assert(not pop.animals[4].alive and pop.events.size()==event_count)
	var inspected: Array = district.observed_animals()
	assert(inspected.any(func(animal): return animal.species=="鹿" and animal.index==8 and "患病" in animal.activity))
	# Spring fawns appear beside their own mothers on the day they are born.
	var due := 360
	for a in pop.animals:
		if a.alive and a.due>=0: due=mini(due,a.due)
	Population.advance(pop,due)
	wildlife.sync_population(pop)
	assert(wildlife.animals.size()>18 and not wildlife.animals[4].has("body"))
	var calf: Dictionary = wildlife.animals[18]
	var mother: Dictionary = wildlife.animals[pop.animals[18].mother]
	assert(calf.mother==pop.animals[18].mother and calf.stage=="幼年")
	assert(calf.body.position.distance_to(mother.body.position)<2. and calf.body.scale.y<mother.body.scale.y)
	# Place this fawn within sight of the den to exercise a successful contact.
	calf.body.position = wildlife.WOLF_DEN + Vector3(-4.,0.,2.)
	calf.home = calf.body.position
	wildlife.hour = 17.75
	wildlife.history.hour = due*24+17
	for frame in 900:
		wildlife.animate(frame*.05,.05)
		if not wildlife.carcass.is_empty(): break
	assert(not wildlife.carcass.is_empty())
	var struck: int = wildlife.animals.find(wildlife.carcass)
	assert(not pop.animals[struck].alive and pop.animals[struck].cause=="被狼捕食")
	# A successful kill feeds the pair across later dusk visits before another hunt.
	var whole_meal: float = wildlife.carcass.meat_left
	for frame in 600:
		if wildlife.carcass.is_empty(): break
		wildlife.animate(60.+frame*.1,.1)
	assert(wildlife.carcass.is_empty())
	assert(is_equal_approx(wildlife.pack_fullness,whole_meal))
	var next_evening: int = wildlife.history.hour+24
	var full_before: float = wildlife.pack_fullness
	wildlife.history.hour = next_evening
	wildlife.animate(60.1,.1)
	assert(wildlife.quarry.is_empty() and wildlife.pack_fullness>.28 and wildlife.pack_fullness<full_before)
	wildlife.history.hour += 24*5
	wildlife.animate(60.2,.1)
	assert(wildlife.pack_fullness==0.)
	# A dead case animal retains its story ID even when its body has decayed.
	Population.kill(pop,0,due,"衰老")
	Population.advance(pop,due+4)
	wildlife.sync_population(pop)
	assert(not wildlife.animals[0].has("body"))
	assert(district.case_subject("deer").index==0 and "旧迹" in district.case_subject("deer").name)
	district.free()

func check_newborn() -> void:
	var book := Journal.new()
	var herd := book.herd_for("洛阳",190,0)
	var due: int = herd.animals[5].due
	book.advance_herds(due)
	var calf: Dictionary = herd.animals.filter(func(a): return a.mother==5 and a.born==due)[0]
	assert(calf.id>=18)
	var town := District.new()
	root.add_child(town)
	town.build("洛阳",193,100.,SystemFont.new(),6)
	var w = town.nature.wildlife
	w.sync_population(herd)
	w.bind_life_history(book.town_history("洛阳"))
	w.history.hour = due*24+18
	w.hour = 18.
	var sighting: Dictionary = town.observed_animals().filter(func(r): return r.species=="鹿" and r.index==calf.id)[0]
	var legacy: Dictionary = sighting.duplicate(true)
	legacy.erase("birth_record")
	var old_card := book.encounter(legacy,w.history.hour)
	book.examine(sighting.id,4,old_card)
	var card := book.encounter(sighting,w.history.hour)
	assert(card.title=="%d号鹿的生辰"%(int(calf.id)+1) and card.local_story)
	assert(card.lead.contains("第%d日"%(due+1)) and card.lead.contains("母兽是6号，父兽是1号"))
	assert(card.lenses.size()==5 and card.lenses[2].text.contains("相隔"))
	assert(book.notes[sighting.id].old_page.contains(old_card.title) and book.notes[sighting.id].seen.is_empty())
	var animal: Dictionary = w.animals[calf.id]
	# Stage a close encounter with a known newborn, then use the actual predator tick.
	w.quarry = animal
	w.wolves[0].body.position = animal.body.position-Vector3.RIGHT*1.83
	animal.body.rotation.y=0.
	w.wolves[0].body.rotation.y = 0.
	w.begin_pursuit()
	for tick in 48:
		w.animate_wolves(tick*.02,.02)
		if not w.carcass.is_empty():break
	w.animate(.05,.05)
	assert(not calf.alive and w.carcass==animal)
	var seen_dead: Dictionary = town.observed_animals(true).filter(func(r): return r.id==sighting.id)[0]
	var dead_card := book.encounter(seen_dead,w.history.hour)
	assert(dead_card.lenses[1].text.contains("被狼捕食") and dead_card.lenses[4].text.contains("倒下"))
	var copy := Journal.new()
	assert(copy.restore(bytes_to_var(var_to_bytes(book.snapshot())),w.history.hour))
	var restored := Wildlife.new()
	root.add_child(restored)
	restored.build(193)
	restored.sync_population(copy.herd_for("洛阳",190,due))
	restored.bind_life_history(copy.town_history("洛阳"))
	assert(restored.carcass==restored.animals[calf.id] and not restored.carcass.alive)
	var saved: Array = copy.town_history("洛阳")["鹿/%d"%calf.id]
	assert("倒下" in saved.back().text)
	var damaged := book.snapshot().duplicate(true)
	damaged.animal_histories["洛阳"].fallen[herd.animals.size()] = Vector3.ZERO
	assert(not Journal.new().restore(damaged,w.history.hour))
	restored.free()
	town.free()
