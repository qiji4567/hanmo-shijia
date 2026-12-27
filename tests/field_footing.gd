extends SceneTree
const Field=preload("res://atlas/disaster_scenery.gd")
func surface(x:float,z:float):
	return Field.bank_lift(Vector2(x,z))
func _initialize():call_deferred("run")
func run():
	var carrier=Node3D.new()
	root.add_child(carrier)
	var body=load("res://luoyang/person.gd").new()
	carrier.add_child(body)
	body.build(3,5,false)
	body.ground_height=surface
	body.uneven_ground=true
	var samples=0
	var lowest=INF
	var low=1.
	var high=-1.
	for i in 6:
		body.phase=i*.56
		for k in 164:
			var x=Field.MILLET_PLOT.x-8.
			var z=Field.MILLET_PLOT.y-6.8-k*1.34/60.
			carrier.position=Vector3(x,surface(x,z),z)
			body.follow((i*164+k)/60.,carrier.position,0.,Vector2.ZERO,true)
			if absf(z-420.5)>.89:continue
			for n in range(40,50):
				var p=body.skirt.to_global(body.fabric.points[n])
				lowest=minf(lowest,p.y-surface(p.x,p.z))
			for j in 2:
				var u=fposmod(body.phase/PI+(1-j),2.)
				if u<.13 or u>.79:continue
				var ankle=body.global_transform*body.rig.get_bone_global_pose(body.limbs[j]+6)
				var gap=INF
				for dx in [-.043,.043]:
					for dz in [-.071,.05,.181]:
						var sole=ankle*Vector3(dx,-.08,dz)
						gap=minf(gap,sole.y-surface(sole.x,sole.z))
				low=minf(low,gap)
				high=maxf(high,gap)
				samples+=1
	print("hem clearance m ",lowest," ground hits ",body.fabric.ground_hits)
	assert(body.fabric.ground_hits>0 and lowest>.015)
	print("support clearance m ",low,"..",high," lift ",body.probe_peak," samples ",samples)
	assert(samples>240 and low>-.008 and high<.018 and body.probe_peak>.06)
	print("PASS six starting phases over the village field ridge")
	quit()
