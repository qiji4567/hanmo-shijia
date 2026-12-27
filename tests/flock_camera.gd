extends SceneTree
const Archive=preload("res://atlas/atlas_save.gd")
const Game=preload("res://atlas/atlas.tscn")
func _initialize():run.call_deferred()

func row(d,label:String)->int:
	d.fill_animal_menu()
	var menu:PopupMenu=d.animal_menu.get_popup()
	for i in menu.item_count:
		if menu.get_item_text(i).begins_with(label):return i
	assert(false)
	return -1

func run():
	var path:="user://flock_camera_%d.save"%OS.get_process_id()
	var archive:=Archive.new(path)
	var atlas=Game.instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.visit(0)
	atlas.district.select_view(atlas.district.HAWK_VIEW)
	for label in ["树麻雀","雀鹰"]:
		var d=atlas.district
		d.follow_animal(row(d,label))
		assert(d.following_name.begins_with(label))
		var ref:=archive._district_animal(d)
		assert(ref.species==label and ref.index==0)
		d.heading=-.57
		d.refresh_camera()
		assert(archive.save_atlas(atlas))
		var data:Dictionary=archive._slot(atlas)._read(path)
		assert(data.town.tracked_animal==ref)
		data.town.tracked_animal.index+=8
		archive._atlas=atlas
		assert(not archive.restore(data) and atlas.district==d)
		archive._atlas=null
		assert(archive.load_atlas(atlas),archive.message)
		d=atlas.district
		assert(archive._district_animal(d)==ref and d.following_name.begins_with(label))
		assert(is_equal_approx(d.heading,-.57) and d.target.is_equal_approx(d.follow_position()))
		assert(d.following==d.tracked_animal.body)
	var d=atlas.district
	var birds=d.nature.wildlife.avian
	d.follow_animal(row(d,"树麻雀"))
	var stale:=row(d,"树麻雀")
	var index:int=d.tracked_sparrow
	birds.target=index
	birds.capture()
	atlas._process(.02)
	assert(d.tracked_animal.is_empty() and d.tracked_sparrow==-1 and "捕获" in d.arrived_note)
	birds.advance_clock(birds.clock_hour+24*8)
	d.follow_animal(stale)
	assert(d.tracked_animal.is_empty())
	d.follow_animal(row(d,"树麻雀"))
	assert(d.tracked_sparrow==index+8)
	d.select_view(7)
	assert(d.tracked_sparrow==-1 and d.tracked_animal.is_empty())
	atlas.free()
	for extra in ["",".tmp",".bak"]:
		if FileAccess.file_exists(path+extra):DirAccess.remove_absolute(ProjectSettings.globalize_path(path+extra))
	print("PASS bird tracking, save identity, orbit, predation and stale rows")
	quit()
