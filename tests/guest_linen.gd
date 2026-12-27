extends SceneTree
const Folk=preload("res://atlas/townsfolk.gd")
const Land=preload("res://atlas/district_land.gd")
const Sheet=preload("res://atlas/guest_linen.gd")
const Grip=preload("res://atlas/linen_handling.gd")
const Layers=preload("res://tests/resident_layers.gd")
func _initialize():run.call_deferred()

func run():
	var room=Node3D.new()
	root.add_child(room)
	var land=Land.new()
	var layout=preload("res://atlas/city_layout.gd").make(5,true)
	land.build(536,100.,layout,"成都")
	preload("res://atlas/shop_joinery.gd").new().furnish(room,land,layout.sites)
	var town=Folk.new()
	room.add_child(town)
	town.build("成都",land,5,536,layout)
	var view=Camera3D.new()
	room.add_child(view)
	view.current=true
	var r=town.assignments[30]
	var row=town.people[30]
	var actor=row[0]
	view.position=r.work_position+Vector3(-1.,1.35,1.16)
	town.set_observer(r.work_position,6.,30)
	var rate=1.+.055*sin(r.profile.voice)
	var start=Grip.PERIOD*2./rate-r.phase
	var worst=.0
	var air=.0
	var support=0
	var big_sag=.0
	var stretch=.0
	var penetration=.0
	var deepest=[]
	var seam_gap=.0
	var picked=0
	var released=0
	var drift=.0
	var previous=Vector3.INF
	for hz in [24,60]:
		var time=Time.get_ticks_usec()
		for k in ceili(Grip.PERIOD/rate*hz*1.25):
			var t=start+float(k)/hz
			town.animate(t,10.)
			var state=town.states[30]
			assert(state.action=="收换布巾" and state.position==actor.position)
			var task=actor.get_meta("housekeeping")
			var work=task.folding
			var cloth=work.linen
			assert(task.active and cloth.visible and work.held==((work.beat>=.48) and work.beat<4.46))
			assert(cloth.get_bone_count()==63)
			if task.miss>worst:
				worst=task.miss
				if worst>.003 and k%4==0:print("MISS ",work.beat," ",worst," hands ",task.hand_goals," shoulders ",row[4][0].position," ",row[4][1].position)
			if work.held:
				picked+=1
				assert(cloth.points[0].distance_to(task.hand_goals[0])<.0001)
				assert(cloth.points[8].distance_to(task.hand_goals[1])<.0001)
			else:
				released+=1
				support=maxi(support,cloth.contact)
			if previous.is_finite() and k>0:drift=maxf(drift,previous.distance_to(task.hand_goals[1])*hz)
			previous=task.hand_goals[1]
			var min_y=INF
			for i in cloth.points.size():
				var p=cloth.points[i]
				if p.z<cloth.lip and cloth.top-p.y>penetration:
					penetration=cloth.top-p.y
					deepest=[hz,k,work.beat,p,cloth.lip,"nodes"]
				min_y=minf(min_y,p.y)
				if i%9!=8:stretch=maxf(stretch,p.distance_to(cloth.points[i+1])/(Sheet.WIDTH/8.)-1.)
				if i<54:stretch=maxf(stretch,p.distance_to(cloth.points[i+9])/(Sheet.DROP/6.)-1.)
			if work.raising>.9:
				big_sag=maxf(big_sag,cloth.sag)
				air=maxf(air,min_y-cloth.top)
			if k%2==0:
				var panel=Layers.deform(cloth.get_node("Flax"),Transform3D.IDENTITY)
				var trim=Layers.deform(cloth.get_node("Selvage"),Transform3D.IDENTITY)
				for i in panel.size():seam_gap=maxf(seam_gap,panel[i].distance_to(trim[i]))
				for p in panel:
					if p.z<cloth.lip and cloth.top-p.y>penetration:
						penetration=cloth.top-p.y
						deepest=[hz,k,work.beat,p,cloth.lip,"skin"]
			if k%hz==0:print("at ",work.beat," sag ",cloth.sag," table ",cloth.contact," min height ",min_y-cloth.top," wrist ",task.miss)
		print(hz," Hz took ",(Time.get_ticks_usec()-time)*.000001," seconds")
		town.animate(start+10.,17.)
		assert(not actor.get_meta("housekeeping").active)
	print("Deepest sample ",deepest)
	print("Wrist error ",worst," peak air ",air," contact ",support," sag ",big_sag," seam ",seam_gap," inside ",penetration," stretch ",stretch," speed ",drift)
	town.animate(start+2.,10.)
	var task=actor.get_meta("housekeeping")
	assert(task.active and task.folding.held and task.folding.linen.visible)
	view.position+=Vector3.LEFT*65.
	town.animate(start+2.13,10.)
	assert(not task.active and not task.folding.linen.visible)
	land.free()
	room.free()
	assert(picked>160 and released>60 and support>16 and air>.12 and big_sag>.045)
	assert(worst<.0015 and seam_gap<.0001 and penetration<.002 and stretch<.25 and drift<3.7)
	print("PASS two pinned corners, free hem, shared trim, tabletop, lift, re-entry and release")
	quit()
