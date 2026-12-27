extends SceneTree
const Archive=preload("res://atlas/atlas_save.gd")
const Journal=preload("res://atlas/field_journal.gd")
const Field=preload("res://atlas/field_observations.gd")
const Birds=preload("res://atlas/meadow_raptors.gd")
const Cities=preload("res://atlas/settlement_catalog.gd")
func _initialize():run.call_deferred()
func run():
	var old:=Journal.new().snapshot()
	old.erase("regional_flocks")
	var legacy:=Journal.new()
	assert(legacy.restore(old,10) and legacy.regional_flocks.is_empty())
	var register:=Journal.new()
	var sample:=Birds.new()
	root.add_child(sample)
	for c in Cities.CITIES:
		sample.bind(register.flock_for(c[0]),10)
		assert(Birds.valid_state(register.flock_for(c[0]),10))
	sample.free()
	assert(register.regional_flocks.size()==Cities.CITIES.size()-1)
	var saved:=register.snapshot().duplicate(true)
	var journal:=Journal.new()
	assert(journal.restore(saved,10))
	for invalid in ["柳溪村","虚构小镇","洛阳"]:
		var bad:=saved.duplicate(true)
		bad.regional_flocks[invalid]=bad.meadow_birds.duplicate(true)
		if invalid=="洛阳": bad.regional_flocks[invalid].flock[0].id=11
		assert(not journal.restore(bad,10) and journal.snapshot()==saved)
	var file := "user://regional_flocks_%d.save"%OS.get_process_id()
	var archive:=Archive.new(file)
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.visit(0)
	var d=atlas.district
	d.select_view(d.HAWK_VIEW)
	var a:Birds=d.nature.wildlife.avian
	var offset:=a.position
	assert(offset!=Vector3.ZERO and d.target==offset+d.MEADOW_EDGE)
	var birds:Array=d.observed_animals()
	var r:Dictionary=birds[birds.find_custom(func(b):return b.species=="雀鹰")]
	assert(Field.position_of(r).is_equal_approx(a.hawk.body.global_position))
	assert(d.viewpoint.get_selected_id()==d.HAWK_VIEW and d.poultry==null)
	# A walker near this translated patch, not the Liuxi coordinates, raises alarm.
	var origin:=a.position+a.PATCH
	d.nature.wildlife.animate(.1,.1,origin)
	assert(a.refuge_time>0.)
	for i in 1200:
		a.animate(i/30.,1./30.,10.,10,Vector3.INF)
		if a.phase==Birds.Phase.EAT:break
	assert(a.state.last_meal==10 and a.state.meal>=0)
	var before:=a.state.duplicate(true)
	assert(archive.save_atlas(atlas))
	atlas.return_to_map()
	atlas.visit(1)
	var b:Birds=atlas.district.nature.wildlife.avian
	assert(b.position!=offset and b.state.last_meal==-1 and atlas.journal.flock_for("洛阳")==before)
	atlas.return_to_map()
	assert(archive.load_atlas(atlas))
	d=atlas.district
	assert(d.selection==d.HAWK_VIEW and d.nature.wildlife.avian.position==offset)
	assert(atlas.journal.flock_for("洛阳")==before and atlas.journal.meadow_birds.is_empty())
	assert(d.nature.wildlife.avian.phase==Birds.Phase.EAT)
	atlas.free()
	for extra in ["",".tmp",".bak"]:
		if FileAccess.file_exists(file+extra):DirAccess.remove_absolute(ProjectSettings.globalize_path(file+extra))
	print("PASS ",Cities.CITIES.size()," independent flocks, real hunt and walker, two towns, save/reload, rejected invalid or duplicate slots, older saves")
	quit()
