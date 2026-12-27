extends SceneTree

const Market=preload("res://luoyang/market.tscn")
const Places=preload("res://atlas/settlement_catalog.gd")

func _initialize():
	call_deferred("run")

func run():
	var locations={}
	var levels={}
	var out_dir=OS.get_environment("HANMO_GALLERY")
	for row in Places.CITIES:
		var market=Market.instantiate()
		market.setup(row[0],row[3],190)
		root.add_child(market)
		assert(market.shop_count==12 and market.route.size()==12)
		assert(market.walkers.size()==4+row[3])
		assert(market.merchants.size()>0)
		assert(market.town==row[0] and market.hamlet==(row[3]<=2))
		assert(market.cam.current)
		assert(market.walkers[0][1].face.mesh.get_surface_count()>=5)
		assert(market.walkers[0][1].limbs.size()==2)
		locations[market.town]=market.route
		levels[row[3]]=true
		if not out_dir.is_empty():
			for node in market.get_children():
				if node is CanvasLayer: node.hide()
			market.set_process(false)
			market._process(.8)
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out_dir.path_join(market.town+".png"))==OK)
		print("Checked ",row[0]," ",market.street_title," ",market.climate)
		market.free()
		await process_frame
	assert(locations.size()==Places.CITIES.size() and levels.size()==7)
	print("PASS all ",locations.size()," location streets at 7 settlement levels")
	quit()
