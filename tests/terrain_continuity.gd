extends SceneTree

const Land = preload("res://atlas/country_land.gd")
const Ring = preload("res://atlas/terrain_clip_ring.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var source = preload("res://atlas/relief.gd").new()
	source.build(190)
	var land := Land.new()
	root.add_child(land)
	land.setup(source,Land.STREAM_MAP,190)
	var channel := land.stream_origin
	var bank := channel+Vector2(31.696,5.072)
	for radius in [500000., 1800., 95., 4., .01]:
		land.refresh(bank,radius)
		var fine = land.rings[land.finest_step]
		var coarse = land.rings[land.finest_step*2.]
		var corner:Vector2 = fine.corner
		var step:float = fine.spacing
		for i in Ring.SIDE:
			for offset in [Vector2(i,0),Vector2(0,i),Vector2(i,Ring.SIDE-1),Vector2(Ring.SIDE-1,i)]:
				var point:Vector2 = corner+offset*step
				assert(absf(fine.height_at(point,land.finest_morph)-coarse.height_at(point,0.))<.002)
	assert(land.finest_step==Land.MIN_TERRAIN_SPACING)
	assert(absf(land.height_at(bank.x,bank.y)-land.drawn_height_at(bank.x,bank.y))<.003)
	var probe := bank-Vector2(9.01,7.04)
	land.refresh(bank,159.9999)
	var before := land.drawn_height_at(probe.x,probe.y)
	land.refresh(bank,160.)
	assert(absf(before-land.drawn_height_at(probe.x,probe.y))<.002)
	land.refresh(channel,1.)
	assert(land.habitat_at(channel.x,channel.y)=="water")
	assert(land.habitat_at(channel.x-25.,channel.y)!="water")
	assert(land.habitat_at(channel.x+25.,channel.y)!="water")
	assert(absf(land.drawn_height_at(channel.x,channel.y)-land.water_height_at(channel.x,channel.y))<.002)
	# Walk both ways across a recenter boundary. Shared samples must keep
	# their geographic heights even when they move to different array indices.
	for offset in [Vector2.ZERO,Vector2(8,0),Vector2(16,8),Vector2(8,-8),Vector2.ZERO]:
		land.refresh(bank+offset,26.)
		var inner_ring = land.rings[land.finest_step]
		for z in range(0,Ring.SIDE,3):
			for x in range(0,Ring.SIDE,3):
				var point:Vector2 = inner_ring.corner+Vector2(x,z)*inner_ring.spacing
				assert(absf(inner_ring.sampled_heights[z*Ring.SIDE+x]-land.height_at(point.x,point.y))<.002)
	var global_land=preload("res://atlas/planet_land.gd").new()
	root.add_child(global_land)
	var tibet:=Vector2((84.4-103.)*2.8,(34.-28.4)*2.4)
	global_land.setup(source,tibet,190)
	var point:=Vector2(33000.,-25000.)
	var site:Vector2=global_land.to_map(point)
	var original_height:float=global_land.height_at(point.x,point.y)
	global_land.set_anchor(site)
	assert(absf(global_land.height_at(0.,0.)-original_height)<.05, "Recentring the global tangent plane must retain the physical ridge")
	print("PASS terrain mesh seams, zoom morph, centimetre sampling and Jiangpu channel banks")
	quit()
