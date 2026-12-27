extends SceneTree
## Run the local, seeded job rig on a level indoor floor. Building, wardrobe,
## name and age come from the campaign catalog. Test the full atlas separately.
const Meal=preload("res://atlas/resident_meal.gd")
const Ware=preload("res://atlas/guest_inventory.gd")
const Folk=preload("res://atlas/townsfolk.gd")
const Places=preload("res://atlas/settlement_catalog.gd")
const Layout=preload("res://atlas/city_layout.gd")
class Floor:
	extends Node3D
	var street_surfaces=[true]
	func height_at(_x:float,_z:float):return .0
	func street_height_at(_x:float,_z:float):return preload("res://atlas/shop_joinery.gd").FLOOR_HEIGHT

func _initialize():run.call_deferred()
func run():
	var land=Floor.new()
	var view=Camera3D.new()
	root.add_child(view)
	view.current=true
	var checked=0
	var count={}
	var worst=.0
	var drift=.0
	var highest=.0
	var step=.0
	var hand_speed=.0
	var total=0
	var bend=0.
	var slope=.0
	var turn=.0
	var jerk=[]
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
		assert(r.job.role=="洒扫人")
		count[r.job.action]=count.get(r.job.action,0)+1
		if r.job.stage !=4:
			town.free()
			continue
		town.prepare_figure_materials()
		var state=Folk.snapshot(index,r)
		var row=town.dress_actor(index,r)
		var actor=row[0]
		view.position=r.work_position+Vector3(-1.,1.35,1.16)
		var rack=r.inventory
		var jobs=[0,0,0]
		var old=[Vector3.INF,Vector3.INF]
		var prior_head=Quaternion.IDENTITY
		var parked=[Vector3.INF,Vector3.INF]
		var above=.0
		var peak=.0
		var rate=1.+.055*sin(r.profile.voice)
		var start=Ware.PERIOD*3./rate-r.phase
		while start<.0:start+=Ware.PERIOD*3./rate
		var ticks=ceili(24.*Ware.PERIOD*3./rate)
		for k in ticks:
			town.evaluate_resident(r,state,row,start+k/24.,10.,view)
			var task=actor.get_meta("housekeeping")
			var gait=actor.get_meta("stride_driver")
			assert(task.active and rack.current>=0 and actor.visible and actor.position==state.position)
			assert(state.action=="清点用具" and state.status=="当值" and rack.cups.size()==3)
			peak=maxf(peak,task.miss)
			bend=maxf(bend,rad_to_deg(rack.max_bend))
			var head=actor.get_meta("head")
			if k>0:turn=maxf(turn,prior_head.angle_to(head.quaternion)*24.)
			prior_head=head.quaternion
			for h in 3:
				var cup=rack.cups[h]
				var rise=cup.global_position.y-r.table_y
				if h==rack.current and rack.held:
					jobs[h]+=1
					above=maxf(above,rise)
					slope=maxf(slope,cup.basis.y.angle_to(Vector3.UP))
				else:assert(absf(rise)<.0002 and cup.transform.is_equal_approx(rack.seats[h]))
			for j in 2:
				var wrist=actor.global_transform*Meal.wrist_pose(row[4][j])
				if old[j].is_finite() and old[j].distance_to(wrist.origin)*24.>hand_speed:
					hand_speed=old[j].distance_to(wrist.origin)*24.
					jerk=[i,k,j,rack.phase]
				old[j]=wrist.origin
				var shoe=row[3][j].transform*(gait.rigs[j].get_bone_global_pose(2)*(Vector3.DOWN*gait.ANKLE))
				if parked[j].is_finite():step=maxf(step,parked[j].distance_to(shoe))
				else:parked[j]=shoe
				if rack.held:
					var p=rack.cups[rack.current].to_local(wrist.origin)
					var expected=rack.Cup.WRIST
					expected.x*=j*2.-1.
					drift=maxf(drift,p.distance_to(expected))
			total+=1
		print(i," ",site[0]," ",index," ",r.profile.name," ",r.profile.age," ",r.job.action," miss ",peak," lift ",above," cups ",jobs)
		assert(jobs.min()>65 and above>.35)
		worst=maxf(worst,peak)
		highest=maxf(highest,above)
		town.evaluate_resident(r,state,row,start+2.7/rate,10.,view)
		assert(rack.held)
		view.position+=Vector3(40.,.0,40.)
		town.evaluate_resident(r,state,row,start+2.8/rate,10.,view)
		assert(not rack.held and rack.current==-1)
		view.position=r.work_position
		town.evaluate_resident(r,state,row,start+2.9/rate,10.,view)
		assert(rack.held)
		town.evaluate_resident(r,state,row,start+3./rate,19.,view)
		assert(not rack.held and rack.current==-1 and state.status!="当值")
		for h in 3:assert(rack.cups[h].is_visible_in_tree() and rack.cups[h].transform==rack.seats[h])
		checked+=1
		town.free()
	print("Locations ",count," inventory workers ",checked," poses ",total," miss ",worst," offset ",drift)
	print("Height ",highest," inspection tilt ",rad_to_deg(slope)," wrist bend ",bend," foot slide ",step," hand m/s ",hand_speed)
	print("Peak hand speed at ",jerk," peak head turn rad/s ",turn)
	land.free()
	assert(worst<.0015 and drift<.0015 and checked==23)
	assert(bend<78. and step<.002 and slope>.25 and hand_speed<1.8)
	assert(turn<4.)
	print("PASS three ear cups per hall, grounded inspection and placement including interruptions and end of duty")
	quit()
