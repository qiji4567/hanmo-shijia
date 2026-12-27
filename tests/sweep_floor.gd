extends SceneTree
const Folk=preload("res://atlas/townsfolk.gd")
const Land=preload("res://atlas/district_land.gd")
const Layers=preload("res://tests/resident_layers.gd")
const Wrist=preload("res://atlas/resident_meal.gd")
const Fingers=preload("res://atlas/resident_fingers.gd")
const Layout=preload("res://atlas/city_layout.gd")
func _initialize():run.call_deferred()

func run():
	var land=Land.new()
	var layout=Layout.make(5,true)
	var seed_value=190+14*173
	land.build(seed_value,100.,layout,"晋阳")
	var interior=Node3D.new()
	root.add_child(interior)
	preload("res://atlas/shop_joinery.gd").new().furnish(interior,land,layout.sites)
	var town=Folk.new()
	root.add_child(town)
	town.build("晋阳",land,5,seed_value,layout)
	var camera=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	var record=town.assignments[30]
	var row=town.people[30]
	var actor=row[0]
	assert(record.job.stage==1 and record.fixture=="hall")
	camera.position=record.work_position+Vector3(-1.,1.35,1.16)
	town.set_observer(record.work_position,6.,30)
	var grip=0.
	var floor_y=INF
	var air=0.
	var worst=.0
	var pressed=0
	var swing=0.
	var last=[Vector3.INF,Vector3.INF]
	var gap=[.0,.0]
	var closest=.99
	var extension=.0
	var speed=.0
	var tip=.0
	for hz in [24,60]:
		for k in 4*hz:
			var t=k/float(hz)
			town.animate(t,10.)
			var state=town.resident_state(30)
			var task=actor.get_meta("housekeeping")
			var broom=task.broom
			assert(task.active and broom.is_visible_in_tree() and state.action==record.job.action and actor.position==state.position)
			for part in actor.get_meta("simple_broom"):assert(not part.visible)
			for j in 2:
				var shaft=broom.staff.transform*(Vector3.UP*broom.HANDS[j])
				var pose=Wrist.wrist_pose(row[4][j])
				var palm=pose*Fingers.GRIP
				closest=minf(closest,pose.origin.distance_to(row[4][j].position))
				extension=maxf(extension,pose.origin.distance_to(row[4][j].position))
				assert(absf(absf(pose.basis.x.normalized().dot(broom.staff.basis.y))-1.)<.001)
				var miss=palm.distance_to(shaft)
				if miss>gap[j]:
					gap[j]=miss
					if miss>.0007:print("wanted length ",(shaft-pose.basis*Fingers.GRIP-row[4][j].position).length()," frame ",k," side ",j," tip ",broom.tip," grip ",shaft," shoulder ",row[4][j].position," palm ",palm," off ",miss)
				if k>0:speed=maxf(speed,last[j].distance_to(palm)*hz)
				last[j]=palm
			grip=maxf(grip,task.miss)
			tip=maxf(tip,broom.drag.length())
			if k%3==0 and hz==24:
				var lowest=INF
				var samples=Layers.deform(broom.tufts,Transform3D.IDENTITY)
				for v in samples:lowest=minf(lowest,v.y)
				floor_y=minf(floor_y,lowest)
				air=maxf(air,lowest)
				if broom.pressure>.99:
					worst=maxf(worst,lowest)
					pressed+=1
			swing=maxf(swing,absf(broom.motion))
	print("Contact ",pressed," lowest ",floor_y," pressed max y ",worst," return y ",air," lateral bend ",tip)
	print("Grip errors ",gap," peak speed ",speed," arc ",swing)
	print("Shoulder reach ",closest,"..",extension)
	town.animate(8.,16.)
	assert(not actor.get_meta("housekeeping").broom.visible)
	land.free()
	assert(floor_y>-.0001 and worst<.006 and pressed>6 and air>.052)
	assert(closest>.14 and extension<.469)
	assert(grip<.001 and swing>.99 and speed<2.5 and tip>.032)
	print("PASS two-handed moving shaft, planted bristles, lift and end of shift at 24 and 60 Hz")
	quit()
