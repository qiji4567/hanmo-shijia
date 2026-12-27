extends SceneTree
const Walker=preload("res://atlas/walker_body.gd")
const Layers=preload("res://tests/resident_layers.gd")
const Stride=preload("res://atlas/resident_stride.gd")
func _initialize():run.call_deferred()
func floor_y(x:float,z:float)->float:return .016*sin(x*2.)+.044*cos(z*1.2)
func run():
	for fps in [24,60]:
		var player=Walker.new()
		var carrier=Node3D.new()
		root.add_child(carrier)
		carrier.add_child(player)
		player.build()
		player.bind_ground(floor_y)
		var stride=player.gait
		var dt=1./fps
		var feet=[Vector3.INF,Vector3.INF]
		var slip=0.
		var high=0.
		var deep=0.
		var fly=0
		var land=0
		var worst=0.
		var samples=0
		var max_bend=0.
		var body=0.
		for k in 7*fps:
			var t=k*dt
			var moving=t>.25 and t<5.80
			var running=t>=2.3 and t<4.4
			if moving:carrier.position+=Vector3.FORWARD*dt*(4.5 if running else 1.45)
			carrier.position.y=floor_y(carrier.position.x,carrier.position.z)
			player.present(moving,dt,.0,running)
			var stance=0
			for j in 2:
				var rig=stride.rigs[j]
				var ankle=rig.get_bone_global_pose(2)
				var sole=rig.to_global(ankle*(Vector3.DOWN*Stride.ANKLE))
				var off=sole.y-floor_y(sole.x,sole.z)
				var u=fposmod(stride.phase+j,2.)
				var knee=rig.get_bone_pose_rotation(1).get_angle()
				max_bend=maxf(max_bend,knee)
				deep=maxf(deep,-off)
				high=maxf(high,off)
				if off<.03:stance+=1
				if u>.29*stride.contact and u<.60*stride.contact and stride.strength>.99:
					if feet[j].is_finite():slip=maxf(slip,sole.distance_to(feet[j]))
					feet[j]=sole
					land+=1
				else:feet[j]=Vector3.INF
			if stance==0 and running:fly+=1
			if fps==24 and moving:
				var probe=Layers.overlap(player.row,stride.drape)
				worst=maxf(worst,probe[0])
				samples+=probe[2]
			if moving:body=maxf(body,absf(stride.drape.get_bone_global_pose(2).basis.get_euler().y))
			if k==int(fps*6.3):assert(stride.strength==0.)
		print(fps," Hz flight ",fly," supports ",land," drift ",slip," lift ",high," depth ",deep,
			" bend ",rad_to_deg(max_bend)," body ",rad_to_deg(body)," reach ",stride.max_reach," restarts ",stride.restarts)
		if samples:print("Cloth checks ",samples," outside ",worst)
		assert(body>.05 and fly>2 and high>.19 and max_bend>1.06 and stride.restarts==1)
		assert(slip<.003 and deep<.004 and stride.max_reach<.679)
		assert(worst<.002)
		player.hide()
		assert(not stride.enabled)
		player.show()
		carrier.position=Vector3(-87.,0.,25.)
		carrier.position.y=floor_y(-87.,25.)
		player.present(true,dt,-.7,false)
		assert(stride.restarts==2)
		carrier.free()
	print("PASS controlled stride, sprint flight, planted stance, stop, camera release and cut")
	quit()
