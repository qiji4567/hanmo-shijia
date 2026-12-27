extends SceneTree
const Marks=preload("res://atlas/meadow_tracks.gd")
func _initialize(): run.call_deferred()
func run():
	var marks:=Marks.new()
	var start:=Vector3(-1023.25,0.,-142.5)
	var centre:=Vector2(start.x,start.z)
	assert(marks.recenter(centre))
	marks.stamp(start,.48,.95,1.)
	var bite:=marks.cropped(start)
	assert(bite>.5)
	for move in [Vector2(16.,0.),Vector2(-16.,16.),Vector2(0.,-16.)]:
		assert(marks.recenter(centre+move))
		assert(marks.cropped(start)==bite and not marks.bends.is_empty())
	assert(marks.recenter(centre+Vector2(128.,0.)))
	assert(marks.cropped(start)==0. and marks.cells.is_empty() and marks.bends.is_empty())
	# Open the actual campaign to exercise tile creation and cleanup.
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	atlas.focus=atlas.relief.lonlat(115.25,35.38)
	atlas.open_country(.003)
	var c=atlas.country
	var deer:Dictionary={}
	for i in 28:
		atlas.present_country(0.)
		for tile in c.tiles.values():
			if not tile[1].herd.is_empty():
				deer=tile[1].herd[0]
				break
		if not deer.is_empty():break
	assert(not deer.is_empty())
	var p:Vector3=deer.body.global_position
	c.look_at_site(Vector2(p.x,p.z),3.8,deer.body.rotation.y+.45,.14)
	c.view_radius=c.radius
	c.watch_wildlife()
	for i in 5:atlas.present_country(.11)
	assert(deer.has("rig") and deer.rig.visible and c.tracks.cells.size()>0)
	assert(c.tracks.previous==Vector3.INF)
	for tile in c.tiles.values():
		for grass in [tile[1].grass_material,tile[1].flower_material,tile[1].reed_material]:
			assert(grass.get_shader_parameter("meadow_origin")==c.tracks.area.position)
			assert(grass.get_shader_parameter("meadow_marks")==c.tracks.texture)
	c.look_at_site(Vector2(p.x+2.,p.z),2.,0.,.1)
	c.toggle_foot()
	atlas.present_country(.11)
	assert(c.tracks.previous==Vector3(c.center.x,0.,c.center.y))
	c.sailing=true
	c.ground_contact(.11)
	assert(not c.tracks.previous.is_finite())
	atlas.close_country()
	atlas.queue_free()
	await process_frame
	print("PASS rolling field overlap, long jump, world-map hoof contacts, shared materials, spectator, walking and sailing")
	quit()
