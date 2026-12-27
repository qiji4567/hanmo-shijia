extends SceneTree

const Atlas = preload("res://atlas/atlas.tscn")
const Archive = preload("res://atlas/atlas_save.gd")

func _initialize() -> void:
	run.call_deferred()

func follow(d, member: Dictionary) -> void:
	d.fill_animal_menu()
	var popup:PopupMenu = d.animal_menu.get_popup()
	for i in popup.item_count:
		if is_same(popup.get_item_metadata(i).get("animal"),member):
			d.follow_animal(i)
			return
	assert(false,"Missing animal in tracking menu")

func run() -> void:
	var path := "user://district_wildlife_%d.save" % OS.get_process_id()
	var archive := Archive.new(path)
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	atlas.visit(0)
	var d = atlas.district
	d.select_view(7)
	var wildlife = d.nature.wildlife
	# The second deer is hidden from the popup, so row 1 now points at index 2.
	var herd:Dictionary = wildlife.population
	assert(wildlife.Population.kill(herd,1,herd.day,"病亡"))
	wildlife.sync_population(herd)
	follow(d,wildlife.animals[2])
	var who:String = d.following_name
	d.radius = 2.17
	d.heading = -.84
	d.refresh_camera()
	assert(archive.save_atlas(atlas))
	var slot = archive._slot(atlas)
	var data:Dictionary = slot._read(path)
	assert(data.version==7 and data.town.tracked_animal=={"species":"鹿","index":2})
	assert(not data.town.watching_pack)
	var malformed:Dictionary = data.duplicate(true)
	malformed.town.tracked_animal.index = herd.animals.size()
	archive._atlas = atlas
	assert(not archive.restore(malformed) and atlas.district==d)
	malformed.town.tracked_animal = {"species":"幼狼","index":0}
	assert(not archive.restore(malformed) and atlas.district==d)
	malformed.town.tracked_animal = {"species":"狼","index":1}
	malformed.town.frame_pack_zoom = 1
	assert(not archive.restore(malformed) and atlas.district==d)
	archive._atlas = null
	assert(archive.load_atlas(atlas),archive.message)
	d = atlas.district
	wildlife = d.nature.wildlife
	assert(d.following==wildlife.animals[2].body and is_same(d.tracked_animal,wildlife.animals[2]))
	assert(d.following_name==who and d.camera.fov==42. and d.view_target.is_equal_approx(d.follow_position()))
	assert(is_equal_approx(d.radius,2.17) and is_equal_approx(d.heading,-.84))
	for key in ["wolves","birds"]:
		var member:Dictionary = wildlife.get(key)[1]
		follow(d,member)
		var ref := archive._district_animal(d)
		var height:float = d.tracking_height
		d.stop_following()
		archive._restore_tracking(d,{"tracked_animal":ref})
		assert(is_same(member,d.tracked_animal) and d.following==member.body and d.tracking_height==height)
	d.select_view(7)
	d.frame_pack_zoom = false
	d.radius = 9.63
	assert(archive.save_atlas(atlas))
	d.street()
	assert(archive.load_atlas(atlas),archive.message)
	d = atlas.district
	assert(d.watching_pack and not d.frame_pack_zoom and d.tracked_animal.is_empty())
	assert(is_equal_approx(d.radius,9.63) and not d.on_foot)
	var older: Dictionary = slot._read(path)
	older.version = 6
	older.calendar = fposmod(older.calendar, float(atlas.SEASON_HOURS))
	for key in ["watching_pack","frame_pack_zoom","tracked_animal"] + Archive.CAMERA_FIELDS: older.town.erase(key)
	assert(slot.write(older) and archive.load_atlas(atlas) and archive.message=="已读取上次存档")
	d = atlas.district
	assert(not d.watching_pack and d.tracked_animal.is_empty() and is_equal_approx(d.radius,9.63))
	atlas.free()
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(path+suffix)
	print("PASS district stable animal identity, filtered menu, camera orbit, pack zoom, malformed tracking and previous v6 save")
	quit()
