extends SceneTree

const Atlas = preload("res://atlas/atlas.tscn")
const Archive = preload("res://atlas/atlas_save.gd")
const Journal = preload("res://atlas/field_journal.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	atlas.open_nature()
	var book = atlas.nature_panel
	book.tabs.current_tab = book.tabs.get_tab_count()-1
	var register = book.herd_ledger
	assert("存活 18 只" in register.summary.text)
	register.locations.select(register.locations.item_count-1)
	register.locations.item_selected.emit(register.locations.selected)
	assert("存活 24 只" in register.summary.text and register.rows.size()==24)
	book.africa_button.pressed.emit()
	var watch = book.wildlife_watch
	for i in 600: watch.advance_herd(1./30.)
	var pop: Dictionary = watch.population
	var kills: Array = pop.animals.filter(func(a): return not a.alive)
	assert(kills.size()==1 and "捕食" in kills[0].cause)
	var dead_id: int = kills[0].id
	watch.closed.emit()
	assert("存活 23 只" in register.summary.text and "被捕食 1" in register.summary.text)
	register.month_button.pressed.emit()
	assert(atlas.herd_wait_hour>=0 and register.stop_button.visible)
	while atlas.herd_wait_hour>=0: atlas.tick_herd_wait()
	assert(atlas.travel_day()==30 and pop.day==30)
	assert(atlas.journal.deer_populations["柳溪村"].day==30)
	assert(pop.animals.size()>24 and register.rows.size()==pop.animals.size())
	var foal: Dictionary = pop.animals[24]
	assert(foal.alive and foal.mother>=0 and foal.born>0)
	assert(not pop.animals[dead_id].alive)
	register.month_button.pressed.emit()
	register.stop_button.pressed.emit()
	assert(atlas.herd_wait_hour==-1 and atlas.travel_day()==30 and not register.stop_button.visible)
	atlas.close_nature()
	var path := "user://test_population_%d.save" % OS.get_process_id()
	var archive := Archive.new(path)
	assert(archive.save_atlas(atlas),archive.message)
	var census: Dictionary = atlas.journal.snapshot().duplicate(true)
	atlas.advance_time(24.)
	assert(archive.load_atlas(atlas),archive.message)
	assert(atlas.travel_day()==30 and atlas.journal.snapshot()==census)
	atlas.open_nature()
	atlas.nature_panel.africa_button.pressed.emit()
	watch = atlas.nature_panel.wildlife_watch
	assert(watch.members.has(foal.id) and not watch.members.has(dead_id))
	assert(watch.members[foal.id].mother==foal.mother)
	watch.closed.emit()
	atlas.close_nature()
	# Earlier slots had five deer and positions for kills, but no age records.
	var legacy := Journal.new()
	var old := legacy.snapshot()
	old.erase("deer_populations")
	old.erase("zebra_population")
	old.erase("zebra_encounter")
	old.animal_histories = {"柳溪村":{"fallen":{4:Vector3(-46.,0.,92.)}}}
	assert(legacy.restore(old,100))
	var restored := legacy.herd_for("柳溪村",190,4)
	assert(not restored.animals[4].alive)
	var events: int = restored.events.size()
	assert(legacy.herd_for("柳溪村",190,4).events.size()==events)
	var bad := census.duplicate(true)
	bad.zebra_population.animals[foal.id].mother = foal.id
	assert(not legacy.restore(bad))
	atlas.free()
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	print("PASS species register, kill, world month, newborn, cancel, save/load and legacy death migration")
	quit()
