extends SceneTree
const Folk=preload("res://atlas/townsfolk.gd")
const Places=preload("res://atlas/settlement_catalog.gd")
const Layout=preload("res://atlas/city_layout.gd")
const Staff=preload("res://tests/hall_staff.gd")
const Layers=preload("res://tests/resident_layers.gd")
const Stations=preload("res://atlas/city_workstations.gd")
func _initialize():run.call_deferred()
func run():
	var land=Staff.Floor.new()
	var view=Camera3D.new()
	root.add_child(view)
	view.current=true
	var minimum=INF
	var edge=INF
	var worst=[]
	var checked=0
	var amount=0
	var near=0
	var reach=.0
	var inside=INF
	var narrow=[]
	var contact=0
	for i in Places.CITIES.size():
		var site=Places.CITIES[i]
		var rank=site[3]
		if rank<Places.Rank.TOWN:continue
		var layout=Layout.make(rank,Places.fortified(site[0]))
		var town=Folk.new()
		root.add_child(town)
		town.land=land
		town.world_seed=190+i*173
		town.settlement_name=site[0]
		town.core_count=[8,12,17,22,28,34,42][rank]
		town.city_layout=layout
		town.settlement_rank=rank
		var index=town.core_count-4
		var r=town.assign_resident(index,layout)
		if r.job.stage not in [2,3]:
			town.free()
			continue
		town.prepare_figure_materials()
		var state=Folk.snapshot(index,r)
		var row=town.dress_actor(index,r)
		var actor=row[0]
		view.position=r.work_position+Vector3(-1.,1.35,1.16)
		var local_min=INF
		var across=.78-Stations.GUEST_TABLE_SIZE.y*.5
		for k in 135:
			town.evaluate_resident(r,state,row,k/24.,10.,view)
			var task=actor.get_meta("housekeeping")
			reach=maxf(reach,task.miss)
			if k%13!=0:continue
			for j in 2:
				var rig=row[4][j].get_node("Attire")
				var cloth=rig.get_meta("fall")
				assert(cloth.active and rig.get_bone_count()==44 and rig.find_bone("Deltoid")==43)
				contact+=cloth.supported
				var frame=actor.global_transform.affine_inverse()*rig.global_transform
				var from_arm=cloth.elbow.transform.affine_inverse()*frame.affine_inverse()
				for piece in [cloth.pane,cloth.binding]:
					var points=Layers.deform(piece,frame)
					for v in points:
						var point=v*actor.scale
						var gap=point.y+actor.position.y-r.table_y
						var over=-point.z-across
						amount+=1
						if over<-.01:continue
						edge=minf(edge,gap)
						if over<.0:continue
						near+=1
						var local=from_arm*v
						var radius=lerpf(.046,.027,smoothstep(.25,.84,-local.y/.221))
						if local.y<-.067 and Vector2(local.x,local.z).length()-radius<inside:
							inside=Vector2(local.x,local.z).length()-radius
							narrow=[i,k,j,local,point,piece.name,cloth.up]
						local_min=minf(local_min,gap)
						if gap<minimum:
							minimum=gap
							worst=[i,k,j,point,actor.scale,piece.name]
		view.position+=Vector3(10.,0.,10.)
		town.evaluate_resident(r,state,row,135./24.,10.,view)
		for arm in row[4]:
			var rig=arm.get_node("Attire")
			assert(not rig.get_meta("fall").active and rig.get_bone_pose_position(9)==Vector3.ZERO)
		print(i," ",site[0]," ",r.job.action," ",local_min)
		checked+=1
		town.free()
	print("Table shifts ",checked," samples ",amount," over ",near," gap ",minimum," edge ",edge," wrist ",reach," worst ",worst)
	print("Forearm separation ",inside," at ",narrow," board corrections ",contact)
	land.free()
	assert(checked>=60 and near>500 and minimum>.0 and reach<.0015)
	assert(inside>.0 and contact>60)
	print("PASS supported cuffs on actual seeded apparel, palms and distance release")
	quit()
