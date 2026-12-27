extends SceneTree
## Run the local, seeded job rig on a level indoor floor. Building, wardrobe,
## name and age come from the campaign catalog. Test the full atlas separately.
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
		if r.job.stage not in [1,2,3]:
			town.free()
			continue
		town.prepare_figure_materials()
		var state=Folk.snapshot(index,r)
		var row=town.dress_actor(index,r)
		var actor=row[0]
		view.position=r.work_position+Vector3(-1.,1.35,1.16)
		var peak=0.
		for k in 168:
			town.evaluate_resident(r,state,row,k/24.,10.,view)
			var task=actor.get_meta("housekeeping")
			assert(task.active and actor.visible and actor.position==state.position and state.action==r.job.action)
			peak=maxf(peak,task.miss)
		print(i," ",site[0]," ",index," ",r.profile.name," ",r.profile.age," ",r.job.action," miss ",peak)
		worst=maxf(worst,peak)
		checked+=1
		town.free()
	print("Assigned ",count," exercised ",checked," peak ",worst)
	land.free()
	assert(worst<.0015 and checked==97)
	print("PASS seeded cleaners across every ranked location with a sweeping, wiping or linen assignment")
	quit()
