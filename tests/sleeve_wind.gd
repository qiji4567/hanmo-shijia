extends SceneTree
const Walker=preload("res://atlas/walker_body.gd")
const W=preload("res://atlas/wardrobe.gd")
func _initialize():run.call_deferred()
func flat(_x,_z):return .0
func run():
	var drift=.0
	var peak=.0
	var rebound=.0
	var states=[]
	for rate in [24,60]:
		var body=Walker.new()
		root.add_child(body)
		body.build()
		body.bind_ground(flat)
		var series=[]
		var stop=Vector3.ZERO
		var last=Vector3.ZERO
		var dt=1./rate
		var ledge=.0
		for k in 6*rate:
			var t=k*dt
			var moving=t>=.50 and t<2.5
			var run_fast=t>=1.25 and t<2.5
			var wind=Vector2(5.4,-.83) if t>3.2 and t<4.1 else Vector2.ZERO
			W.set_wind(wind)
			W.set_wet(smoothstep(3.8,4.8,t))
			body.position.z-=dt*(4.5 if run_fast else 1.45) if moving else .0
			body.present(moving,dt,.0,run_fast)
			var sim=body.arms[1].get_node("Attire").get_meta("fall")
			assert(sim.active and sim.positions[25].is_finite())
			if k==roundi(2.5*rate):stop=sim.current
			if t>2.52 and t<3.2:rebound=maxf(rebound,stop.distance_to(sim.current))
			if t>5.5:ledge=maxf(ledge,last.distance_to(sim.current)/dt)
			peak=maxf(peak,sim.swing)
			last=sim.current
			if k%(rate/6)==0:series.append(last)
		print("Rate ",rate," response ",rebound," swing ",peak," quiet speed ",ledge)
		states.append(series)
		var rig=body.arms[1].get_node("Attire")
		body.position.x+=137.
		body.present(false,dt,.0,false)
		assert(rig.get_meta("fall").swing<.060)
		W.sync_sleeves(body.arms)
		assert(not rig.get_meta("fall").active)
		for i in range(2,42):
			assert(rig.get_bone_pose_position(i)==Vector3.ZERO and rig.get_bone_pose_rotation(i)==Quaternion.IDENTITY)
		body.free()
	for i in states[0].size():drift=maxf(drift,states[0][i].distance_to(states[1][i]))
	print("24 to 60 Hz maximum difference ",drift)
	assert(drift<.038 and rebound>.003 and peak<.079)
	W.set_wet(.0)
	W.set_wind(Vector2(1.6,.35))
	print("PASS dynamic cuffs under sprint, stop, wind and wet cloth, teleport reset and release")
	quit()
