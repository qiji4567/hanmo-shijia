extends SceneTree
const Ecology=preload("res://atlas/country_ecology.gd")
const Fauna=preload("res://atlas/country_fauna.gd")
const Mosaic=preload("res://tests/country_ecology.gd")
func _initialize(): run.call_deferred()
func run():
	for hz in [15,24,60]:
		var dt:=1./float(hz)
		var eco:=Ecology.new()
		root.add_child(eco)
		eco.fauna=Fauna.new()
		eco.build(Mosaic.TestLand.new(),Vector2i.ZERO,190,null)
		var deer:Dictionary=eco.herd[0]
		var body:Node3D=deer.body
		var eye:=Camera3D.new()
		eco.add_child(eye)
		eye.make_current()
		eco.present(0.,0,10.,{},10.,false)
		# Approach from the muzzle to require a near half-turn.
		var along:Vector2=deer.dir
		var sign_x:=signf(along.dot(Vector2(body.basis.x.x,body.basis.x.z)))
		var spot:Vector2=deer.home+along*sign_x*5.
		var goal:Vector2=deer.home-along*sign_x*4.
		eye.position=Vector3(spot.x,eco.height(spot)+1.68,spot.y)
		eco.present(0.,0,10.,{},10.,false)
		var start:=body.position
		var peak:=0.
		var turn:=0.
		for i in 4*hz:
			var before:=body.transform
			eco.present(dt,0,10.,{},10.+i*dt*.05,true)
			var delta:=body.position-before.origin
			peak=maxf(peak,delta.length()/dt)
			turn=maxf(turn,before.basis.x.angle_to(body.basis.x)/dt)
			if i==0:assert(start.is_equal_approx(body.position) and deer.alert==1.)
			if delta.length()>.01:assert(body.basis.x.dot(delta)>0.)
		print(hz," Hz peak m/s ",peak," angular rate ",turn)
		assert(peak<=5.15 and peak>.15 and turn<=8.72)
		assert(Vector2(body.position.x,body.position.z).distance_to(goal)<.01)
		assert(eco.fauna.encounters.has(deer.id))
		eco.free()
	print("PASS streamed deer turn before flight, accelerate and settle, 15/24/60 Hz")
	quit()
