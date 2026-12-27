extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")

func _initialize():run.call_deferred()
func run():
	var actor:=Node3D.new()
	root.add_child(actor)
	var rig:=Rig.new()
	actor.add_child(rig)
	rig.build(true,false,.22)
	for hz:int in [15,24,60]:
		var dt:=1./hz
		var total:=0.
		var turning:=0.
		var peak:=0.
		var count:=0
		var depth:=0.
		var swing:=0.
		for side in [1.,-1.]:
			actor.rotation.y=0.
			actor.position=Vector3(-37.,0.,84.)
			rig.steer(Vector3.ZERO,0.)
			rig.pose(0.,0.,0.,0.,0.)
			var prev:={}
			for f in 3*hz:
				var direction:=Vector3.RIGHT.rotated(Vector3.UP,side*2.93)
				rig.steer(direction,dt)
				rig.pose(f*dt,dt,0.,0.,0.)
				for j in 4:
					var k:=13+j*4
					var foot:=actor.transform*rig.get_bone_global_pose(k)
					var pad:=foot*Vector3(.022,-.073,0.)
					var toe:=foot*Vector3(.087,-.073,.013)
					depth=minf(depth,minf(pad.y,toe.y))
					swing=maxf(swing,pad.y)
					if prev.has(j) and maxf(pad.y,prev[j].y)<.009 and absf(rig.foot_yaw)>.25:
						var delta:Vector3=pad-prev[j]
						delta.y=0.
						count+=1
						total+=delta.length()
						peak=maxf(peak,delta.length())
						turning+=dt
					prev[j]=pad
			assert(absf(angle_difference(actor.rotation.y,side*2.93))<.005)
		print(hz," Hz stance samples ",count," slide m/s ",total/turning," peak mm ",peak*1000.," depth ",depth," swing ",swing)
	actor.free()
	print("PASS planted pads in a standing turn")
	quit()
