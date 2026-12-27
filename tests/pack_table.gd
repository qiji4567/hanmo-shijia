extends SceneTree
const Life=preload("res://atlas/local_wildlife.gd")

func _initialize():run.call_deferred()

func run():
	for town in ["洛阳","武威","辽东"]:
		var w:=Life.new()
		root.add_child(w)
		w.build(190,town)
		w.hour=17.75
		for index in [0,2]:
			var deer:Dictionary=w.animals[index]
			for hz:int in [15,24,60]:
				var dt:=1./float(hz)
				var yaw:=hz*.373
				w.carcass=deer
				deer.body.rotation=Vector3(0.,yaw,0.)
				deer.roll=0.
				deer.alive=false
				deer.fallen_at=Vector3(-49.,0.,89.)
				deer.meat_left=1.
				deer.erase("meal_side")
				w.pack_fullness=0.
				for i in 2:
					var body:Node3D=w.wolves[i].body
					body.position=deer.fallen_at+Vector3(1.-i*2.,0.,4.)
					body.rotation.y=-yaw
				var contacts:=[0,0]
				var peak:=0.
				for k in range(7*hz):
					w.pose_fallen_deer(deer,dt)
					var before:float=deer.meat_left
					w.animate_wolves(k*dt,dt)
					var eaters:=0
					for i in 2:
						var wolf:Dictionary=w.wolves[i]
						if wolf.activity!="低头分食鹿肉":continue
						assert(deer.roll>=1.42)
						var nose:Vector3=wolf.body.transform*wolf.rig.muzzle_point()
						var gap:=nose.distance_to(w.meal_point(i))
						peak=maxf(peak,gap)
						assert(gap<.112)
						contacts[i]+=1
						eaters+=1
					assert(absf(before-deer.meat_left-dt*.046*eaters)<.00001)
				print(town," ",index," at ",hz," Hz ",contacts," max ",peak)
				assert(contacts.min()>hz and absf(w.pack_fullness+deer.meat_left-1.)<.00001)
		w.free()
	print("PASS two independent feeding contacts, six body sizes, rotating targets and conservation at 15/24/60 Hz")
	quit()
