extends SceneTree
func _initialize():run.call_deferred()
func run():
	var game=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(game)
	game.automatic=false
	game.visit(1)
	var d=game.district
	var folk=d.townsfolk
	var r=folk.assignments[30]
	var actor=folk.people[30][0]
	var sash=d.shop_daylight.shutter
	assert(sash==r.shutter and sash.attendant==30)
	d.start_walk(sash.to_global(Vector3(1.33,-1.56,1.02)))
	var f=InputEventKey.new()
	f.physical_keycode=KEY_F
	f.pressed=true
	var gap=.0
	var spoken=0
	var shifts=0
	var last=Vector2.ZERO
	var previous_position=r.work_position
	for frame in 710:
		d.elapsed+=1./24.
		var hour=10. if frame<672 else 22.
		var rain=.8 if frame>=448 else .0
		sash.daylight(1.,.63,rain,1.)
		folk.animate(d.elapsed,hour)
		d.update_activity(.34)
		if frame==25:
			assert(sash.occupied and not d.shutter_button.visible)
			assert(not d.request_shutter())
		if frame==139:
			assert(sash.fractions==Vector2.ONE and d.shutter_button.visible)
			assert(d.shutter_button.text=="请关窗  F")
			var p=d.walker.position
			d.walker.position=sash.to_global(Vector3(.0,-1.56,-.52))
			assert(d.shutter_option().is_empty() and not d.request_shutter())
			d.walker.position=p
			d._unhandled_input(f)
			print("Close at ",frame," ",d.dialogue)
			assert("这就关" in d.dialogue and not d.request_shutter())
		if frame==300:
			assert(sash.fractions==Vector2.ZERO and d.shutter_option()=="请开窗")
			d.shutter_button.pressed.emit()
			print("Open at ",frame," ",d.dialogue)
			assert("这就开" in d.dialogue and not d.request_shutter())
		if frame==447:assert(sash.fractions==Vector2.ONE)
		if frame==567:assert(sash.fractions==Vector2.ZERO)
		if frame==590:
			assert(sash.fractions==Vector2.ZERO and d.shutter_option()=="请开窗")
			d._unhandled_input(f)
			print("Refusal ",frame," ",d.dialogue)
			assert("风雨正紧" in d.dialogue)
		if frame==705:assert(not sash.staffed and d.shutter_option()=="开窗" and sash.staff_option(folk,d.walker.position).is_empty())
		if frame<672:
			assert(folk.states[30].job_id==r.job.id and folk.states[30].position==previous_position)
			var task=actor.get_meta("housekeeping")
			if last!=sash.fractions:
				shifts+=1
				assert(task.window.held or task.window.grasp.x>.999 or task.window.grasp.y>.999)
			if actor.has_meta("reply_motion") and actor.get_meta("reply_motion").opening>.08:spoken+=1
			gap=maxf(gap,task.miss)
		last=sash.fractions
	assert(gap<.001 and spoken>=27 and shifts>112)
	print("Delivery ",spoken," moving ",shifts," grip ",gap," position ",previous_position)
	game.free()
	print("PASS campaign interaction via F and button, distance, no through-wall requests, busy, weather and shift")
	quit()
