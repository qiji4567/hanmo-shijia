extends SceneTree
const Folk=preload("res://atlas/townsfolk.gd")
const Layout=preload("res://atlas/city_layout.gd")
const Floor=preload("res://tests/hall_staff.gd").Floor
func _initialize():run.call_deferred()
func run():
	var view=Camera3D.new()
	root.add_child(view)
	view.current=true
	var layout=Layout.make(5,true)
	var town=Folk.new()
	root.add_child(town)
	var land=Floor.new()
	town.add_child(land)
	preload("res://atlas/shop_joinery.gd").new().furnish(town,land,layout.sites)
	town.build("长安",land,5,363,layout)
	var r=town.assignments[30]
	var state=town.states[30]
	var row=town.people[30]
	var actor=row[0]
	var sash=r.shutter
	var gap=.0
	var still=0
	var rain=0
	var clock=0.
	var first=Vector2.ZERO
	var held=Vector2.ZERO
	var previous=Vector2.ZERO
	var speed=.0
	var light=.0
	for k in 530:
		clock=k/24.
		town.current_time=clock
		var weather=.86 if clock>12. else .0
		sash.daylight(1.,.6,weather,1.)
		view.position=r.work_position+Vector3(1.,1.38,1.5)
		if k==48:
			first=sash.fractions
			assert(first.x>.1 and first.y>0. and first.x<.90)
			assert(town.talk_to(30,actor.to_global(Vector3(.94,.0,.36))).available)
		if k==100:held=sash.fractions
		if k>=102 and k<148:
			assert(sash.fractions.is_equal_approx(held))
			still+=1
		if k>=230 and k<256:view.position+=Vector3.RIGHT*160.
		town.evaluate_resident(r,state,row,clock,10.,view)
		var task=actor.get_meta("housekeeping")
		gap=maxf(gap,task.miss)
		if k==2:light=sash.wash.light_energy
		if k>=220 and k<288:assert(sash.fractions==Vector2.ONE and sash.wash.light_energy>light*2.)
		if k>=230 and k<256:assert(not task.active)
		if clock>12. and sash.fractions.x<previous.x:
			rain+=1
			assert(task.window.grasp.x>.999)
		speed=maxf(speed,24.*sash.THROW*maxf(absf(previous.x-sash.fractions.x),absf(previous.y-sash.fractions.y)))
		previous=sash.fractions
	assert(sash.fractions==Vector2.ZERO and not actor.has_meta("reply_motion"))
	assert(gap<.001 and still>40 and rain>=30 and speed<.40)
	sash.daylight(.0,.0,.0,1.)
	assert(not sash.wash.visible)
	print("Stopped at ",held," from ",first," still ",still," closing ",rain," speed ",speed," peak grip error ",gap)
	town.free()
	print("PASS reply mid-stroke, steady handles, distance re-entry, rain closure, window light and night")
	quit()
