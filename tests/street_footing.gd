extends SceneTree
const Stride=preload("res://atlas/resident_stride.gd")
func _initialize():run.call_deferred()

func scan(land,x:float,z:float):
	var bed=land.drawn_height_at(x,z)
	if absf(z+65.)<2.65 and absf(x-land.river_x(-65.))<39.:bed=maxf(bed,.08)
	for slab in land.street_surfaces:
		var p=slab.affine_inverse()*Vector3(x,0.,z)
		if absf(p.x)<=.5 and absf(p.z)<=.5:
			bed=maxf(bed,(slab*Vector3(p.x,.5,p.z)).y)
	return bed

func foot(gait,land):
	var peak=0.
	var count=0
	for j in 2:
		var rig=gait.rigs[j]
		var u=gait.last_step[j]
		if u<gait.contact and gait.strength>.98:
			var local=rig.get_bone_global_pose(3)*Vector3(0.,Stride.BALL.y*-1.-Stride.ANKLE,-.044)
			var world=rig.to_global(local)
			# During heel strike the toes should be clear of the ground.
			# Check the lower of the two actual contacts, including signed
			# penetration, throughout the entire stance.
			var heel=rig.to_global(rig.get_bone_global_pose(2)*Vector3(0.,-Stride.ANKLE,.077))
			var fore=world.y-land.street_height_at(world.x,world.z)
			var rear=heel.y-land.street_height_at(heel.x,heel.z)
			peak=maxf(peak,absf(minf(fore,rear)))
			count+=1
	return [peak,count]

func run():
	var game=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.automatic=false
	game.advance_time(1.73)
	game.visit(0)
	var d=game.district
	d.street()
	d.observe_resident(14)
	game._process(1./24.)
	var land=d.land
	var slabs=land.street_surfaces
	var probes=0
	var error=0.
	for j in range(0,slabs.size(),maxi(1,slabs.size()/41)):
		for f in [Vector3.ZERO,Vector3(.449,.5,.437),Vector3(-.488,.5,-.457)]:
			var p=slabs[j]*f
			error=maxf(error,absf(scan(land,p.x,p.z)-land.street_height_at(p.x,p.z)))
			probes+=1
	print("Luoyang ",slabs.size()," slabs, ",land.paving.bins.size()," bins, ",probes," probes, max deviation ",error)
	assert(error<.0001 and probes>=90)
	var actor=d.townsfolk.people[14][0]
	var rise=actor.position.y-land.height_at(actor.position.x,actor.position.z)
	assert(absf(rise-.025)<.001)
	var worst=0.
	var n=0
	game.automatic=true
	for k in 135:
		game._process(1./24.)
		if k<12:continue
		var gait=actor.get_meta("stride_driver")
		assert(gait.enabled)
		var sample=foot(gait,land)
		worst=maxf(worst,sample[0])
		n+=sample[1]
	print("Registered walker paving rise ",rise," foot supports ",n," sole error ",worst)
	assert(n>79 and worst<.001)
	d.start_walk(Vector3(-92.,.0,-33.))
	if not d.third_person:d.toggle_third_person()
	assert(absf(d.walker.position.y-.025)<.0001 and d.walker_body.visible)
	var spots=0
	var gap=0.
	for k in 80:
		d.walker.position.z+=1.23/24.
		d.walker.position.y=d.walk_height(d.walker.position.x,d.walker.position.z)
		game._process(1./24.)
		if k<15:continue
		var sample=foot(d.walker_body.gait,land)
		gap=maxf(gap,sample[0])
		spots+=sample[1]
	print("Third person supports ",spots," error ",gap," height ",d.walker.position.y)
	assert(spots>42 and gap<.001)
	d.leave()
	await process_frame
	game.free()
	print("PASS paved mesh height and planted toes for atlas residents and player")
	quit()
