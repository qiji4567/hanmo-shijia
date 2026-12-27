extends SceneTree
const Layers=preload("res://tests/resident_layers.gd")
const Folk=preload("res://atlas/townsfolk.gd")
const Land=preload("res://atlas/district_land.gd")
const Wardrobe=preload("res://atlas/wardrobe.gd")

func _initialize():run.call_deferred()
func run():
	var folk=Folk.new()
	var land=Land.new()
	root.add_child(folk)
	land.build(190,100.)
	folk.build("洛阳",land)
	var camera=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	folk.animate(0.,14.15)
	var row=folk.people[37]
	var actor=row[0]
	camera.position=actor.position+Vector3(1.,1.,2.)
	folk.set_observer(actor.position,4.,37)
	for k in 18:folk.animate(0.,14.15)
	var checks=0
	var missed=0
	var peak=0.
	var smallest=INF
	for k in 144:
		var t=k/24.
		camera.position=actor.position+Vector3(1.,1.,2.)
		if k%24==0:
			Wardrobe.set_wind(Vector2(10.,1.).rotated(k*PI/72.))
			Wardrobe.set_wet(.73 if k>=72 else .12)
		folk.animate(t,14.15)
		var d=actor.get_meta("stride_driver").drape
		var result=Layers.overlap(row,d)
		if result[0]>peak:
			peak=result[0]
			print("New maximum ",k," ",result)
		checks+=result[2]
		missed+=result[1]
		smallest=minf(smallest,result[4])
	print("144 frames, wind and rain, ",checks," probes, ",missed," crossings, clearance ",smallest)
	land.free()
	assert(checks>200000 and missed==0)
	print("PASS streamed encounter and patrol skirt in crosswinds")
	quit()
