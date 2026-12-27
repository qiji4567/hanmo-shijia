extends SceneTree
const Fauna = preload("res://atlas/country_fauna.gd")
const Ecology = preload("res://atlas/country_ecology.gd")
const Mosaic = preload("res://tests/country_ecology.gd")

func _initialize() -> void: run.call_deferred()

func tile(memory:Fauna) -> Ecology:
	var eco:=Ecology.new()
	root.add_child(eco)
	eco.fauna=memory
	eco.build(Mosaic.TestLand.new(),Vector2i.ZERO,190,null)
	return eco

func run() -> void:
	for hz in [15,24,60]:
		check_flight(hz,10.1)
		check_flight(hz,10.92)
		check_flight(hz,10.1,true)
	print("PASS alarm launch, mid-flight restore, landing and deferred shore meal at 15/24/60 Hz")
	quit()

func check_flight(hz:int,start:float,road:=false) -> void:
	var memory:=Fauna.new()
	var eco:=tile(memory)
	var bird:Dictionary=eco.birds[0]
	var base:float=start-bird.clock_offset
	eco.present(0.,0,start,{},base,false)
	var perch:Vector3=bird.body.position
	var eye:=Camera3D.new()
	eco.add_child(eye)
	eye.position=perch+Vector3.UP*1.45
	eye.make_current()
	var prev:=perch
	var peak:=0.
	var max_speed:=0.
	var prev_yaw:float=bird.body.rotation.y
	for i in range(14*hz+1):
		var t:=float(i)/hz
		var hour:=base+(minf(2.,t)/3600.+maxf(0.,t-2.)*.05 if road else t*.05)
		eco.present(1./hz,0,start+hour-base,{},hour,i<=hz)
		var p:Vector3=bird.body.position
		if i==0: assert(perch.is_equal_approx(p))
		max_speed=maxf(max_speed,p.distance_to(prev)*hz)
		peak=maxf(peak,p.y-perch.y)
		assert(absf(angle_difference(prev_yaw,bird.body.rotation.y))*hz<4.51)
		prev_yaw=bird.body.rotation.y
		prev=p
		if i==hz*2:
			var copy:=Fauna.new()
			assert(copy.restore(memory.snapshot(),190,hour))
			var other:=tile(copy)
			other.present(0.,0,start+hour-base,{},hour,false)
			assert(p.is_equal_approx(other.birds[0].body.position))
			other.free()
			if road:
				assert(p.y>perch.y+4.)
				var bad:=memory.snapshot()
				bad[bird.id].flight_seconds=-1.
				assert(not copy.restore(bad,190,hour))
				var legacy:=memory.snapshot()
				for visit in legacy.values():
					visit.erase("flight_seconds")
					visit.erase("flight_hour")
				assert(copy.restore(legacy,190,hour))
		if i==hz*(7 if road else 5):
			assert(p.distance_to(perch)<.01)
			if start>10.9: assert(bird.activity=="落回浅岸补食")
	print(hz," Hz road ",road," at ",start," peak ",peak," max speed ",max_speed)
	assert(peak>5. and max_speed<12.)
	eco.free()
