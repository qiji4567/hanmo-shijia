extends SceneTree
const Nature=preload("res://atlas/local_nature.gd")
func _initialize():run.call_deferred()

func run():
	var elbow:Array[Vector3]=[Vector3.ZERO,Vector3.UP,Vector3.RIGHT+Vector3.UP]
	assert(Nature.willow_joint(elbow,0.)==elbow[0])
	assert(Nature.willow_joint(elbow,.5)==elbow[1])
	assert(Nature.willow_joint(elbow,.75)==elbow[1]+Vector3.RIGHT*.5)
	assert(Nature.willow_joint(elbow,1.)==elbow[2])
	var grove:=Nature.new()
	root.add_child(grove)
	for seed_id in [975,976]:
		var tree:=grove.willow(seed_id)
		var wood:Array=tree[0].surface_get_arrays(0)
		var data:Array=tree[2].surface_get_arrays(0)
		var sections:={}
		var bark:PackedVector3Array=wood[Mesh.ARRAY_VERTEX]
		var weights:PackedVector2Array=wood[Mesh.ARRAY_TEX_UV2]
		for i in bark.size():
			var key:=weights[i]
			if key.x<=0.:continue
			if not sections.has(key):sections[key]=[]
			sections[key].append(bark[i])
		var sockets:PackedFloat32Array=data[Mesh.ARRAY_CUSTOM0]
		var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
		var flex:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
		assert(points.size()>27000 and points.size()%15==0 and sockets.size()==4*points.size())
		var max_error:=0.
		var mounts:={}
		for key:Vector2 in sections:
			var total:=Vector3.ZERO
			for vertex:Vector3 in sections[key]:total+=vertex
			if not mounts.has(key.y):mounts[key.y]=[]
			mounts[key.y].append([key.x,total/sections[key].size()])
		for start in range(0,points.size(),15):
			var at:=Vector3(sockets[4*start],sockets[4*start+1],sockets[4*start+2])
			var tag:=flex[start]
			assert(at.distance_to(points[start+1])<.000001)
			var closest:=INF
			for a in mounts[tag.y]:
				for b in mounts[tag.y]:
					if tag.x<a[0] or tag.x>b[0] or a[0]>=b[0]:continue
					var mount:Vector3=a[1].lerp(b[1],inverse_lerp(a[0],b[0],tag.x))
					closest=minf(at.distance_to(mount),closest)
			max_error=maxf(closest,max_error)
			for j in 15:
				var i:=start+j
				assert(tag==flex[i] and uv[i].y==2.+floori(j/3)*.25)
				assert(points[i].distance_to(at)<.059)
				for k in 4:assert(sockets[4*start+k]==sockets[4*i+k])
			assert(points[start+3].distance_to(points[start+5])>points[start+12].distance_to(points[start+14])*25.)
		print("seed ",seed_id," leaves ",points.size()/15," peak petiole offset ",max_error)
		assert(max_error<.001)
	grove.free()
	print("PASS willow leaf roots on flexing real stem segments, individual sockets, taper and scale")
	quit()
