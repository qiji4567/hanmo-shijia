extends SceneTree
func _initialize():run.call_deferred()

func run():
	var game=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(game)
	game.automatic=false
	game.visit(55)
	var d=game.district
	var source=d.shop_daylight
	var first=source.shutter
	var second=source.opposite
	var folk=d.townsfolk
	var workers=[first.attendant,second.attendant]
	assert(workers==[13,24] and first!=second)
	assert(first.global_basis.z.dot(second.global_basis.z)<-.999)
	assert(first.screen!=second.screen)
	var held=[0,0]
	var worst=.0
	var independence=0
	var replies=[]
	var first_motion=[-1,-1]
	var hands=[]
	var peak_gap=0.
	var f=InputEventKey.new()
	f.physical_keycode=KEY_F
	f.pressed=true
	d.start_walk(second.to_global(Vector3(-1.,-1.56,.91)))
	for k in 510:
		d.elapsed+=1./24.
		source.illuminate(d.walker.position,{"sun_dir":first.global_basis.z,"daylight":1.},.0)
		folk.animate(d.elapsed,10.)
		d.update_activity(.32)
		assert(first.staffed and second.staffed)
		for j in 2:
			var i=workers[j]
			var work=folk.people[i][0].get_meta("housekeeping")
			assert(work.active and work.airing)
			if k==10:hands.append(work.window.leading)
			if work.window.reach.length()>.08 and first_motion[j]<0:first_motion[j]=k
			if work.window.held:held[j]+=1
			worst=maxf(worst,work.miss)
		if first.fractions.x>.99 and second.fractions.x<.01:independence+=1
		if k<130:peak_gap=maxf(peak_gap,(first.fractions-second.fractions).length())
		if k==136:
			assert(first.fractions==Vector2.ONE and second.fractions==Vector2.ONE)
			assert(second.wash.light_energy>first.wash.light_energy)
			assert(d.shutter_option()=="请关窗")
			d._unhandled_input(f)
			replies.append(d.dialogue)
			assert(folk.states[24].name in d.dialogue and folk.conversation_index==24)
		if k==315:
			assert(first.fractions==Vector2.ONE and second.fractions==Vector2.ZERO)
			assert(d.shutter_option()=="请开窗")
			d.start_walk(first.to_global(Vector3(1.33,-1.56,1.02)))
			assert(d.shutter_option()=="请关窗")
			d.shutter_button.pressed.emit()
			replies.append(d.dialogue)
			assert(folk.states[13].name in d.dialogue and folk.conversation_index==13)
	assert(second.fractions==Vector2.ZERO and first.fractions==Vector2.ZERO)
	assert(held.min()>67 and worst<.0015 and independence>60)
	print("Lead hands ",hands," initial reaches ",first_motion," peak sliding offset ",peak_gap)
	assert(hands==[0,1])
	assert(first_motion[0]>0 and first_motion[1]-first_motion[0]>=8 and peak_gap>.32)
	print(d.town_name," attendants ",workers," grips ",held," max drift ",worst," opposing states ",independence," replies ",replies)
	game.free()
	print("PASS independent illumination and simultaneous shifts in a playable hall, separate requests through F and button")
	quit()
