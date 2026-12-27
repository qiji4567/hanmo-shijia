extends SceneTree
## Visit actual campaign entries in sequence. Assert the registered porter,
## the actor inspected by the camera and the weighted model are the same.
const Wardrobe=preload("res://atlas/wardrobe.gd")
const Jobs=preload("res://atlas/city_jobs.gd")
const Places=preload("res://atlas/settlement_catalog.gd")
var shifts={}
var eyes=0
var arms=0
var lodgings=0
var all_workers=0
var secondary=0

func inspect_work(d,i:int):
	var town=d.townsfolk
	var profile=town.assignments[i]
	var row=town.people[i]
	var actor=row[0]
	var job=profile.job
	# Both assistant and lead workers must have a chance to work with
	# the equipment. Avoid the changeover to demonstration or bookkeeping.
	var hour=fposmod(job.start+1.,24.)
	if i>0:hour=job.start+.41*fposmod(job.end-job.start,24.)/float(job.target)
	town.animate(1.7,hour)
	d.observe_resident(i)
	d.radius=2.08
	d.refresh_camera()
	for j in 7:town.animate(1.7+(j+1)/24.,hour)
	var state=town.resident_state(i)
	assert(state.name==profile.profile.name and state.job_id==job.id and state.status=="当值")
	assert(d.watched==i and actor.is_visible_in_tree() and actor.position==state.position)
	var face=actor.get_meta("head").get_node("Face")
	assert(face.has_meta("eyelids") and face.get_meta("eyelids").is_visible_in_tree())
	var neck=actor.get_meta("head").get_meta("nape")
	assert(neck.bridge and neck.bridge.enabled and neck.layers==0)
	assert(face.get_node(face.skeleton)==neck.bridge and face.skin.get_bind_count()==12)
	eyes+=1
	for arm in row[4]:
		var sleeve=arm.get_node("Attire")
		assert(sleeve.has_meta("fall") and sleeve.get_meta("fall").active)
		assert(sleeve.get_bone_count()==44 and sleeve.get_meta("yoke").active)
		arms+=1
	if i==0:return true
	assert(actor.has_meta("housekeeping"),str([d.town_name,i,job.action,profile.fixture]))
	var task=actor.get_meta("housekeeping")
	assert(task.active and job.role=="洒扫人" and state.action==job.action)
	match job.stage:
		0:
			assert(task.airing and is_instance_valid(profile.shutter))
			assert(profile.shutter.attendant==i and profile.shutter.staffed)
			var local=profile.shutter.to_local(actor.global_position)
			assert(absf(local.x)<.002 and absf(local.z-profile.shutter.STANCE)<.002)
			if profile.shutter!=d.shop_daylight.shutter:secondary+=1
		1:assert(task.sweeping and task.broom.is_visible_in_tree())
		2:assert(task.cloth.is_visible_in_tree())
		3:assert(task.folding.linen.is_visible_in_tree())
		4:assert(task.counting.current>=0 and task.counting.cups.size()==3)
	assert(task.miss<.0015)
	shifts[job.action]=shifts.get(job.action,0)+1
	return true

func inspect_register(d):
	var town=d.townsfolk
	if town.settlement_rank<Places.Rank.TOWN:return inspect_work(d,0)
	var count=0
	var windows=[]
	for k in town.core_count:
		var shift=town.assignments[k]
		if shift.job.role!="洒扫人":continue
		if not inspect_work(d,k):return false
		if shift.fixture=="shutter":
			assert(shift.shutter not in windows)
			windows.append(shift.shutter)
		count+=1
	assert(count>0)
	lodgings+=1
	all_workers+=count
	return true

func _initialize():run.call_deferred()

func run():
	var game=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(game)
	game.automatic=false
	var cities=game.scenario.cities
	var chosen=range(cities.size())
	if OS.has_environment("WORLD_LIST"):
		chosen=[]
		for token in OS.get_environment("WORLD_LIST").split(","):chosen.append(int(token))
	var by_rank={}
	var contacts=0
	var checked=0
	var carried={}
	for i in chosen:
		game.visit(i)
		var d=game.district
		d.street()
		if not d.third_person:d.toggle_third_person()
		await process_frame
		await process_frame
		var player=d.walker_body
		assert(d.camera.current and d.on_foot and d.town_name==cities[i][0])
		assert(player.is_visible_in_tree() and player.gait.enabled)
		assert(player.gait.drape.cut==Wardrobe.ROAD_CUT and player.gear.bag.visible)
		for leg in player.legs:assert(leg.get_node("LegWrap").skin and leg.get_node("Stride").get_bone_count()==4)
		var folk=d.townsfolk
		var record=folk.assignments[0]
		var row=folk.people[0]
		var actor=row[0]
		var path=record.duty_path
		var h=fposmod(record.job.start+1.,24.)
		var t=(path.length*.42+2.*(path.length+3.))/(.98+.075*record.job.duty_index)-record.phase
		assert(record.job.role=="脚夫" and path.length>.7)
		folk.animate(t,h)
		d.observe_resident(0)
		assert(not d.on_foot and not player.visible and d.watched==0)
		for k in 6:
			folk.animate(t+(k+1)/24.,h)
		assert(actor.is_visible_in_tree() and actor.get_meta("resident_index")==0)
		var state=folk.states[0]
		assert(state.name==record.profile.name and state.job_id==record.job.id and state.status=="当值")
		assert(state.position.distance_to(actor.position)<.001)
		var gait=actor.get_meta("stride_driver")
		assert(gait.enabled and gait.drape.awake and gait.rigs.size()==2 and gait.contacts>0)
		assert(gait.drape.get_bone_count()>=35 and gait.free_curls[0].get_bone_count()==16)
		assert(actor.get_node("ShoulderPole").is_visible_in_tree())
		for leg in row[3]:
			var shoe=leg.get_node("ClothShoe")
			assert(shoe.get_node(shoe.skeleton)==leg.get_node("Stride") and shoe.skin.get_bind_count()==4)
		contacts+=gait.contacts
		if OS.get_environment("WORLD_SHIFTS")=="1" and not inspect_register(d):
			push_error("Missing work animation at "+d.town_name)
			quit(2)
			return
		carried[record.job.product]=true
		by_rank[d.town_rank]=by_rank.get(d.town_rank,0)+1
		checked+=1
		print("VISIT ",i," ",d.town_name," rank ",d.town_rank," ",state.name," ",record.job.product,
			" stance ",gait.contacts," drape ",gait.drape.get_bone_count())
		d.leave()
		await process_frame
		await process_frame
		assert(game.district==null and game.cam.current)
	print("Checked ",checked," ranks ",by_rank," products ",carried.keys()," supports ",contacts)
	if OS.get_environment("WORLD_SHIFTS")=="1":
		print("Eyes ",eyes," joined necks ",eyes," fitted cuffs ",arms," housekeeping ",shifts)
		print("Guesthouses ",lodgings," workers ",all_workers," second window ",secondary)
		assert(eyes==checked-lodgings+all_workers and arms==2*eyes)
		if checked==cities.size():
			assert(lodgings==150 and all_workers==204 and secondary==3)
			assert(shifts.size()==5 and shifts.values().reduce(func(a,b):return a+b,0)==all_workers)
	assert(checked==chosen.size() and contacts>0)
	print("PASS main map street entry, fitted player, named porter, loaded hands, cloth, feet and exit")
	quit()
