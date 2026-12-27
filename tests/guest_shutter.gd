extends SceneTree
const Folk=preload("res://atlas/townsfolk.gd")
const Places=preload("res://atlas/settlement_catalog.gd")
const Layout=preload("res://atlas/city_layout.gd")
const Floor=preload("res://tests/hall_staff.gd").Floor
const Shutter=preload("res://atlas/guest_shutter.gd")
const Wrist=preload("res://atlas/resident_meal.gd")
const Fingers=preload("res://atlas/resident_fingers.gd")

func _initialize():run.call_deferred()
func run():
	var view=Camera3D.new()
	root.add_child(view)
	view.current=true
	var tested=0
	var peak=.0
	var widest=.0
	var changed=0
	var structures=0
	for i in Places.CITIES.size():
		var site=Places.CITIES[i]
		var rank=site[3]
		if rank<Places.Rank.TOWN:continue
		var layout=Layout.make(rank,Places.fortified(site[0]))
		var town=Folk.new()
		root.add_child(town)
		var land=Floor.new()
		town.add_child(land)
		town.land=land
		town.world_seed=190+i*173
		town.settlement_name=site[0]
		town.core_count=[8,12,17,22,28,34,42][rank]
		town.city_layout=layout
		town.settlement_rank=rank
		var index=town.core_count-4
		var r=town.assign_resident(index,layout)
		assert(r.job.role=="洒扫人")
		for side in [1.,-1.]:
			for trim in [.0,.01]:
				var area=.0
				var z=Shutter.Z if side>.0 else Shutter.OTHER_Z
				var hole=Rect2(z-Shutter.W*.5,Shutter.Y-Shutter.H*.5,Shutter.W,Shutter.H)
				for wall in Shutter.panels(r.site.size.y,4.635,trim,side):
					assert(wall.has_area() and not wall.intersects(hole.grow(-.0001)))
					area+=wall.get_area()
				assert(absf(area+hole.get_area()-(r.site.size.y-.90-2.*trim)*4.635)<.0001)
		structures+=1
		if r.job.stage!=0:
			town.free()
			continue
		preload("res://atlas/shop_joinery.gd").new().furnish(town,land,[r.site])
		var sash=land.get_meta("guest_shutter")
		assert(r.fixture=="shutter" and sash.handles.size()==2)
		town.prepare_figure_materials()
		var state=Folk.snapshot(index,r)
		var row=town.dress_actor(index,r)
		var actor=row[0]
		view.position=r.work_position+Vector3(-1.,1.35,1.16)
		var error=.0
		var previous=Vector2.ZERO
		var speed=.0
		var held=0
		var hz=60 if tested%5==0 else 24
		for k in 6*hz:
			town.evaluate_resident(r,state,row,k/float(hz),10.,view)
			var task=actor.get_meta("housekeeping")
			assert(task.airing and task.active and actor.visible and actor.position==state.position and state.action==r.job.action)
			if task.window.held:held+=1
			error=maxf(error,task.miss)
			for j in 2:
				var moved=sash.fractions[j]-previous[j]
				assert(moved>=-.0001)
				if moved>.0001:
					assert(task.window.grasp[j]>.999)
					speed=maxf(speed,moved*hz*Shutter.THROW)
					var p=actor.to_global(Wrist.wrist_pose(row[4][j])*Fingers.GRIP)
					error=maxf(error,p.distance_to(sash.handles[j].global_position))
					changed+=1
			previous=sash.fractions
		var label=[site[0],r.profile.name,held,hz,error,speed]
		print(label)
		assert(sash.fractions==Vector2.ONE and held>=hz and speed<.46)
		assert(not actor.get_meta("housekeeping").window.active)
		widest=maxf(widest,speed)
		peak=maxf(peak,error)
		tested+=1
		town.free()
	print("Buildings ",structures," assignments ",tested," moving hand samples ",changed," peak drift ",peak," peak slide ",widest)
	assert(structures==150 and tested==30 and peak<.001)
	print("PASS room apertures, seeded shift, two-handed grip before motion, bounded travel, release and no looping")
	quit()
