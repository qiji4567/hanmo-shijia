extends SceneTree
const Watch=preload("res://atlas/road_awareness.gd")
const Party=preload("res://atlas/road_party.gd")
const Space=preload("res://atlas/pedestrian_space.gd")
func _initialize():run.call_deferred()

func run():
	var eye=Node3D.new()
	root.add_child(eye)
	for kind in ["马车","驴车","行人"]:
		var vehicle=Party.new()
		root.add_child(vehicle)
		vehicle.build(kind)
		var parties={"one":vehicle}
		for hz in [24,60]:
			for side in [-1.,1.]:
				var motion=Watch.new()
				var gap=1./hz
				var last=0.
				var max_turn=0.
				var max_speed=0.
				var max_shoulder=0.
				var peak_frame=0
				var shoulder_frame=0
				var pitch=0.
				for i in 7*hz:
					vehicle.position=Vector3(side*1.85,0.,-9.+i*gap*2.45)
					motion.watch(eye,parties,gap)
					var angle=-side*motion.yaw
					if angle>max_turn:
						max_turn=angle
						peak_frame=i
					if absf(motion.shoulder)>max_shoulder:
						max_shoulder=absf(motion.shoulder)
						shoulder_frame=i
					max_speed=maxf(max_speed,absf(motion.yaw-last)/gap)
					last=motion.yaw
					pitch=maxf(pitch,-motion.pitch)
					assert(angle>=-.0001 and eye.position==Vector3.ZERO)
				print(kind," ",hz," Hz ",side," gaze ",rad_to_deg(max_turn)," speed ",max_speed,
					" shoulder ",rad_to_deg(max_shoulder)," lag ",(shoulder_frame-peak_frame)*gap," down ",pitch)
				assert(max_turn>(.44 if kind=="行人" else .76) and max_turn<1.081)
				assert(max_speed<3.16 and absf(last)<.001)
				assert(shoulder_frame>peak_frame and max_shoulder>.09 and max_shoulder<.241)
				if kind=="驴车":assert(pitch>.065)
		vehicle.position=Vector3(1.68,0.,-1.2)
		var watch=Watch.new()
		for j in 120:watch.watch(eye,parties,1./24.)
		assert(absf(watch.yaw)<.001)
		watch.clear()
		vehicle.hide()
		watch.watch(eye,parties,1./24.)
		assert(watch.selected==0)
		vehicle.show()
		var p=Vector3(1.68,0.,1.6)
		var ahead=Vector3.FORWARD*5.
		var step=Space.clip(p,ahead,[],Space.traffic_space(p,ahead,parties))
		assert(step.length()<2.3 and vehicle.position==Vector3(1.68,0.,-1.2))
		vehicle.free()
	eye.free()
	print("PASS left and right glances, head leads shoulders, release, road clipping and no forced motion")
	quit()
