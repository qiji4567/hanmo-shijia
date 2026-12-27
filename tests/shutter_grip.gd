extends SceneTree
const Fingers=preload("res://atlas/resident_fingers.gd")
const Layers=preload("res://tests/resident_layers.gd")
const Sash=preload("res://atlas/guest_shutter.gd")
func _initialize():run.call_deferred()
func run():
	var window=Sash.new()
	var room=Node3D.new()
	root.add_child(room)
	window.fit(room,13.5)
	var binding=window.leaves[0].get_node("Binding")
	assert(binding.position==window.handles[0].position)
	var surface=binding.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var r=.0
	var r_min=INF
	for point in surface:
		r=maxf(r,Vector2(point.x,point.z).length())
		r_min=minf(r_min,Vector2(point.x,point.z).length())
	assert(absf(r-Sash.WRAP_RADIUS)<.00001 and r_min>.020)
	print("Bound copper radius ",r_min,"..",r)
	for side in [-1,1]:
		var wrist=Node3D.new()
		wrist.add_child(MeshInstance3D.new())
		root.add_child(wrist)
		var rig=Fingers.fit(wrist,side)
		rig.close(1.)
		var a=rig.hand.mesh.surface_get_arrays(0)
		var points=Layers.deform(rig.hand,Transform3D.IDENTITY)
		var gaps=[INF,INF,INF,INF,INF,INF]
		var near=0
		var depth=INF
		var projections=[]
		for i in points.size():
			var group=5
			for k in 4:
				var bone=a[Mesh.ARRAY_BONES][i*4+k]
				if bone>0 and a[Mesh.ARRAY_WEIGHTS][i*4+k]>.45:group=int((bone-1)/3.)
			var q=points[i]-Fingers.GRIP
			var p=Vector2(q.y,q.z)
			projections.append(p)
			if absf(q.x)>.077:continue
			gaps[group]=minf(gaps[group],p.length()-r)
			if p.length()-r<.0015:near+=1
		var indices=a[Mesh.ARRAY_INDEX]
		for k in range(0,indices.size(),3):
			for j in 3:
				var x=projections[indices[k+j]]
				var y=projections[indices[k+(j+1)%3]]
				depth=minf(depth,Geometry2D.get_closest_point_to_segment(Vector2.ZERO,x,y).length()-r)
		print("Hand ",side," fingertips and palm ",gaps," sub 1.5 mm ",near," deepest edge ",depth)
		assert(gaps.max()<.00055 and gaps.min()>-.00035 and depth>-.0004 and near>10)
		wrist.free()
	room.free()
	print("PASS both hands, individual digit and palm contact against wrap, triangle edge clearance")
	quit()
