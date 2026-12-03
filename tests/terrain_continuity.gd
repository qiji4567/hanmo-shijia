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
	print("PASS terrain mesh seams, zoom morph, centimetre sampling and Jiangpu channel banks")
	quit()
