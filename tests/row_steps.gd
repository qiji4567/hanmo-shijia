extends SceneTree
const Street=preload("res://atlas/village_street.gd")
func _initialize():call_deferred("run")
func run():
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	var left=preload("res://tests/village_reap.gd").autumn(atlas.village_world)
	atlas.visit(24)
	var d=atlas.district
	d.select_view(1)
	d.street()
	var f=d.households
	var worker=f.residents.he_zhao
	for at in [0.,45.,95.]:
		var previous=[Vector3.INF,Vector3.INF]
		var peak=0.
		var lifts=[0,0]
		var drift=0.
		var samples=0
		var pivots=0
		var before=Vector3.ZERO
		var start_angle=0.
		var last_angle=0.
		var max_turn=0.
		for k in 192:
			var t=at+k/24.
			var pace=Street.row_motion(t,0)
			d.camera.position=Vector3(-38,2.,424.+pace.x+1.2)
			d.camera.look_at(Vector3(-40,1.4,424.+pace.x))
			if k==0:f.village_street.last_time=-1.
			f.animate(t)
			var b=worker.near_body
			assert(worker.in_row and b.row_steps and worker.high_detail)
			if k==0:start_angle=worker.rotation.y
			else:max_turn=maxf(max_turn,absf(wrapf(worker.rotation.y-last_angle,-PI,PI)))
			last_angle=worker.rotation.y
			if b.pivot!=0.:
				pivots+=1
				assert(b.activity=="carry_sickle")
				if pivots>1:assert(worker.position.distance_to(before)<.0003)
			before=worker.position
			for j in 2:
				var ankle=b.global_transform*b.rig.get_bone_global_pose(b.limbs[j]+6).origin
				var u=fposmod(b.phase/PI+(1-j),2.)
				var h=ankle.y-worker.position.y
				peak=maxf(peak,h)
				if h>.105 and previous[j].y-worker.position.y<=.105:lifts[j]+=1
				if k>18 and b.pivot==0. and b.motion>.98 and u>.16 and u<.74:
					var delta=ankle-previous[j]
					drift=maxf(drift,Vector2(delta.x,delta.z).length())
					samples+=1
				previous[j]=ankle
		print("row ",at," drift ",drift," samples ",samples," peak ",peak," lifts ",lifts," pivot frames ",pivots," yaw step ",max_turn)
		assert(lifts[0]>=2 and lifts[1]>=2 and peak>.11)
		assert(samples>=32 and drift<.003 and max_turn<.18)
		if at>0.:assert(pivots>=36 and cos(last_angle-start_angle)<-.99)
		assert(atlas.village_world.farm_view().ripe==left)
	print("PASS short strides and both directions of field turn")
	quit()
