extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")
func _initialize():run.call_deferred()

func run():
	for pup in [false,true]:
		var actor:=Node3D.new()
		root.add_child(actor)
		var rig:=Rig.new()
		actor.add_child(rig)
		rig.build(true,false,.17,pup)
		var peak:=0.
		var previous:=Vector3.ZERO
		for i in 101:
			var rest:=i*.01
			actor.position.y=-.39*rest
			rig.pose(i/60.,0.,0.,rest,0.)
			for j in 4:
				var k:=Rig.LEGS+Rig.JOINTS*j
				var foot:=actor.transform*rig.get_bone_global_pose(k+3)
				var pad:=foot*Vector3(.022,-.073,0.)
				var toe:=foot*Vector3(.087,-.073,.013)
				assert(absf(pad.y-toe.y)<.0005)
				assert(pad.y>=-.001 and pad.y<=.0325)
				if i==0 or i==100:assert(absf(pad.y)<.0005)
				if j<2:
					var elbow:=actor.transform*rig.get_bone_global_pose(k+1)
					assert(elbow.origin.y>.06)
					peak=maxf(peak,pad.y)
				if j==0:
					if i>0:assert(previous.distance_to(pad)<.009)
					previous=pad
		assert(peak>.03)
		actor.free()
	print("PASS foreleg clearance, flat rear pads, alternating reach and contact at 101 postures for adults and pups")
	quit()
