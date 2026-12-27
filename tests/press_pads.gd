extends SceneTree
const Layers=preload("res://tests/resident_layers.gd")
const Fingers=preload("res://atlas/resident_fingers.gd")
const Job=preload("res://atlas/resident_housekeeping.gd")
const Towel=preload("res://atlas/linen_pad.gd")

# Sample the upper ply at the deformed fingertip, interpolating inside
# the actual triangles. The loose hem can slip several millimetres.
static func surface(points:PackedVector3Array,p:Vector3):
	var x=floori((p.x/Towel.HALF.x+1.)*12.)
	var z=floori((p.z/Towel.HALF.z+1.)*10.)
	for j in range(maxi(0,z-2),mini(20,z+3)):
		for i in range(maxi(0,x-2),mini(24,x+3)):
			var base=2*((21+j)*25+i)+1
			for half in 2:
				var a=points[base+52*half]
				var b=points[base+2]-a
				var c=points[base+50]-a
				var d=p-a
				var det=b.x*c.z-b.z*c.x
				if absf(det)<.000000001:continue
				var u=(d.x*c.z-d.z*c.x)/det
				var v=(d.z*b.x-d.x*b.z)/det
				if u>=-.0001 and v>=-.0001 and u+v<=1.0001:
					return a.y+b.y*u+c.y*v
	return .0

func _initialize():run.call_deferred()
func run():
	var towel=Towel.new()
	var room=Node3D.new()
	root.add_child(room)
	towel.fit(room)
	var total=0
	var peak=.0
	var low=INF
	var worst=[]
	for side in [-1,1]:
		var wrist=Node3D.new()
		wrist.add_child(MeshInstance3D.new())
		root.add_child(wrist)
		var rig=Fingers.fit(wrist,side)
		var arrays=rig.hand.mesh.surface_get_arrays(0)
		var farthest=[-INF,-INF,-INF,-INF,-INF,-INF]
		var nearest=[INF,INF,INF,INF,INF,INF]
		var first=Vector3.ZERO
		var movement=.0
		for k in 85:
			var t=k/24.
			var drive=cos(t*3.29)
			var pressure=.26+.68*drive*drive
			rig.press_flat(pressure,drive)
			var lift=.0
			var points=PackedVector3Array()
			if side>0:
				towel.rub(Vector3(.18*sin(t*3.29),.55,.04*cos(t*6.58)),-drive*.23,t,pressure)
				points=Layers.deform(towel.get_node("Linen"),Transform3D.IDENTITY)
				lift=Towel.HEIGHT-Towel.COMPRESS*pressure
			var hand=Layers.deform(rig.hand,Transform3D(Job.PALM,Vector3.UP*lift-Job.PALM*Job.PAD))
			var gaps=[INF,INF,INF,INF,INF,INF]
			for i in hand.size():
				var v=hand[i]
				if v.y>lift+.008:continue
				var f=floori(arrays[Mesh.ARRAY_TEX_UV][i].x)-2
				var gap=v.y-(surface(points,v) if side>0 else .0)
				gaps[f]=minf(gaps[f],gap)
				total+=1
				if gap<low:
					low=gap
					worst=[side,k,f,v,pressure]
			var tip=rig.get_bone_global_pose(10)*Vector3.DOWN*.035
			if k==0:first=tip
			movement=maxf(movement,tip.distance_to(first))
			for f in 6:
				nearest[f]=minf(nearest[f],gaps[f])
				farthest[f]=maxf(farthest[f],gaps[f])
			peak=maxf(peak,gaps.max())
		print("Side ",side," min ",nearest," max ",farthest," splay ",movement)
		assert(movement>.002)
		rig.close(.6)
		assert(rig.curl==.6)
		wrist.free()
	print("Samples ",total," worst ",worst," gap ",low," .. ",peak)
	room.free()
	assert(total>500 and low>-.0009 and peak<.001)
	print("PASS each pad and palm against the tabletop and the skinned upper linen ply")
	quit()
