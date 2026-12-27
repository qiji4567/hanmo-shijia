extends SceneTree
const Blades=preload("res://atlas/meadow_floor.gd")
func _initialize():
	for rng_seed in [531,1732]:
		var mesh:=Blades.new().blossoms(rng_seed)
		var data:=mesh.surface_get_arrays(0)
		var p:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
		var roots:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
		var sockets:PackedFloat32Array=data[Mesh.ARRAY_CUSTOM0]
		var stems:={}
		var heads:={}
		var mates:={}
		assert(sockets.size()==p.size()*3)
		for k in p.size():
			var tip:=Vector3(sockets[3*k],sockets[3*k+1],sockets[3*k+2])
			var foot:=roots[k]
			if uv[k].y==0.:
				assert(tip==Vector3.ZERO)
				if not stems.has(foot):stems[foot]=[]
				stems[foot].append(p[k])
			if uv[k].y<0. or uv[k].y>=2.:
				assert(tip.y>.13 and tip.y<.33 and p[k].distance_to(tip)<.035)
				assert(heads.get(foot,tip)==tip)
				heads[foot]=tip
				if uv[k].y<0. or uv[k].y==4.:
					mates[p[k]]=mates.get(p[k],0) | (1 if uv[k].y<0. else 2)
		assert(heads.size()==4 and mates.values().count(3)>=32)
		for root_id in heads:
			var tip:Vector3=heads[root_id]
			var ends=stems[root_id].filter(func(v):return is_equal_approx(v.y,tip.y))
			var center:=Vector3.ZERO
			for endpoint:Vector3 in ends:center+=endpoint
			assert(ends.size()==4 and (center*.25).distance_to(tip)<.00001)
	print("PASS both meadow seeds, shared calyx and disc rim, stalk end, all petals and four separate pivots")
	quit()
