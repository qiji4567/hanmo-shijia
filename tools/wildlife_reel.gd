extends SceneTree
## Record the campaign, with fixed-step camera tracking. No artwork or staged actors.
## HANMO_TAKE=survey Godot --fixed-fps 24 --script tools/wildlife_reel.gd
var atlas
var district
var wild
var take := OS.get_environment("HANMO_TAKE")
var out := OS.get_environment("HANMO_OUT")
var frame := 0

func _initialize():
	call_deferred("start")

func start():
	if out.is_empty(): out = "res://docs/世界生态实录"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas = load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	atlas.visit(0)
	district = atlas.district
	wild = district.nature.wildlife
	district.controls.hide()
	print("Campaign ",district.town_name,"  ",district.local_hour,"h  deer=",wild.animals.size())
	if take != "movie":
		await survey()

func lens(subject:Node3D, lift:float, offset:Vector3, fov:float=42.) -> void:
	var center := subject.global_position + Vector3.UP*lift
	var eye := center + subject.global_basis.orthonormalized()*offset
	district.camera.fov = fov
	district.camera.global_position = eye
	district.camera.look_at(center)

func still(label:String) -> void:
	await RenderingServer.frame_post_draw
	var file := out.path_join(label+".png")
	var err := root.get_texture().get_image().save_png(file)
	assert(err==OK)
	print("Saved ",file)

func survey():
	for i in 12: await process_frame
	for item in [["草甸鸟",wild.birds[0],0.,Vector3(.72,.32,1.08)],["门外鹿",wild.animals[0],.92,Vector3(1.38,.14,2.73)],["狼窝",wild.wolves[0],.81,Vector3(1.45,.42,2.75)],["鹿群",wild.animals[1],.76,Vector3(4.,1.63,-6.6)]]:
		for i in 3:
			await process_frame
			lens(item[1].body,item[2],item[3])
		await still(item[0])
	quit()

func track(label:String) -> void:
	district.fill_animal_menu()
	var menu:PopupMenu = district.animal_menu.get_popup()
	for i in menu.item_count:
		if menu.get_item_text(i).begins_with(label):
			district.follow_animal(i)
			print("Tracking ",menu.get_item_text(i))
			return
	assert(false,"Missing actor: "+label)

func _process(_delta):
	if district==null or take!="movie": return false
	match frame:
		0: track("门外鹿 1")
		63: track("草甸鸟 1")
		104:
			district.stop_following()
			district.start_walk(Vector3(-14,0,62))
		106: track("草甸鸟 1")
		145: track("狼 1")
		184:
			district.select_view(7)
			atlas.wait_until_dusk()
			district.heading = .92
			district.elevation = .19
			district.refresh_camera()
		331:
			if not wild.carcass.is_empty(): track("狼 1")
	if frame in [12,62,94,115,123,130,139,171,210,250,301,357]:
		print("Frame ",frame," ",wild.wolves[0].activity," ",wild.animals[0].activity," ",wild.birds[0].activity)
		still("动作%03d" % frame)
	frame+=1
	return frame>=372
