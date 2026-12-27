extends SceneTree
const Wardrobe=preload("res://atlas/wardrobe.gd")
const Meal=preload("res://atlas/resident_meal.gd")
func _initialize():run.call_deferred()

func run():
	var land=preload("res://atlas/district_land.gd").new()
	land.build(190,100.)
	var town=preload("res://atlas/townsfolk.gd").new()
	root.add_child(town)
	town.build("洛阳",land)
	var view=Camera3D.new()
	root.add_child(view)
	view.current=true
	var i=14
	var record=town.assignments[i]
	var state=town.states[i]
	var row=town.people[i]
	var actor=row[0]
	var head=actor.get_meta("head")
	var face=head.get_node("Face")
	var speed=1.+.053*sin(record.profile.voice+record.profile.age*.37)
	var base=0.
	var peak=0.
	var peak_tip=0.
	var mouth=0.
	var bites=0
	var samples=0
	var first=0.
	var last=0.
	for start in [.21,1.14,1.48,2.72,3.81,5.02]:
		base+=10.
		var offset=base+fposmod(start-(base+record.phase)*speed,Meal.PERIOD)/speed
		town.evaluate_resident(record,state,row,offset,11.73,null)
		view.position=actor.position+Vector3.UP*1.65-Vector3.FORWARD*1.65
		town.evaluate_resident(record,state,row,offset,11.73,view)
		var data=actor.get_meta("meal_motion")
		assert(absf(data.phase-start)<.001 and data.near)
		var home=state.position
		var before=state.duplicate(true)
		var listener=actor.position+actor.basis.orthonormalized()*Vector3(-1.39,.0,-1.42)
		town.current_time=offset
		assert(town.talk_to(i,listener).available)
		var old=head.quaternion
		var last_tip=data.spoon.to_global(Meal.EDGE)
		var active=0
		var gaze=0
		var paused=0
		var freeze=-1.
		var resumed=false
		var lowered=0.
		for frame in range(0,178):
			var age=frame/24.
			var t=age+offset
			town.current_time=t
			town.evaluate_resident(record,state,row,t,11.73,view)
			var tip=data.spoon.to_global(Meal.EDGE)
			peak=maxf(peak,head.quaternion.angle_to(old)*24.)
			peak_tip=maxf(peak_tip,last_tip.distance_to(tip)*24.)
			old=head.quaternion
			last_tip=tip
			var speech=Wardrobe.motion_value(face,&"speech")
			if data.bite>.99:
				bites+=1
				mouth=maxf(mouth,tip.distance_to(actor.to_global(data.lip)))
			if speech>.03:
				active+=1
				if active==1:
					first=minf(first,age) if first>0. else age
					last=maxf(last,age)
				assert(data.bite==0. and data.jaw<.20 and age<4.5)
			if age>3.6 and age<4.4:
				if head.rotation.y>.55:gaze+=1
				if freeze<0.:freeze=data.phase
				if absf(freeze-data.phase)<.005:paused+=1
			if age>5.2:
				assert(not actor.has_meta("reply_motion") and speech==0.)
				if absf(data.phase-freeze)>.1:resumed=true
				lowered=maxf(lowered,Wardrobe.motion_value(face,&"gaze_down"))
			assert(state.position==home and state.status==before.status and state.quantity==before.quantity)
			assert(state.facing==before.facing and state.job_id==before.job_id)
			samples+=1
		print("Addressed at ",start," speech ",active," look ",gaze," stopped ",paused," lowered ",lowered)
		assert(resumed and paused>=15 and gaze>=17 and active>19 and lowered>.51)
	print("Frames ",samples," head speed ",peak," tip speed ",peak_tip," response ",first,"..",last," contact ",bites," lip error ",mouth)
	assert(peak<3.6 and peak_tip<1.1 and mouth<.003 and bites>12 and first<.7 and last<2.75)
	town.free()
	view.free()
	land.free()
	print("PASS paused scoop, finished bite, eye contact, speech, resume and unaffected registers")
	quit()
