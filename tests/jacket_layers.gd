extends SceneTree
const Layers=preload("res://tests/resident_layers.gd")
const Wardrobe=preload("res://atlas/wardrobe.gd")
func _initialize():run.call_deferred()

static func surface(mesh):
	var a=mesh.surface_get_arrays(0)
	var vs=a[Mesh.ARRAY_VERTEX]
	var index=a[Mesh.ARRAY_INDEX]
	var faces=PackedVector3Array()
	for i in index:faces.append(vs[i])
	var skin=TriangleMesh.new()
	skin.create_from_faces(faces)
	return skin

func run():
	var cut=Wardrobe.cut_meshes(3)
	var outside=surface(cut.over_jacket)
	var found=0
	var low=INF
	for item in ["jacket","inner","lapel","collar"]:
		var peak=0.
		var probes=0
		var hits=0
		var min_gap=INF
		for v in cut[item].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if v.y<1.129 or v.y>1.39:continue
			var dir=Vector3(v.x,0.,v.z).normalized()
			var hit=outside.intersect_segment(Vector3.UP*v.y,v+dir*.07)
			if not hit:continue
			var space=dir.dot(hit.position-v)
			probes+=1
			if space<0.:hits+=1
			min_gap=minf(min_gap,space)
			peak=maxf(peak,-space)
		if item=="jacket":assert(probes>300)
		if item in ["lapel","collar"]:assert(probes>=33)
		if not probes:continue
		print(item," checks ",probes," intersections ",hits," worst ",peak," clearance ",min_gap)
		low=minf(low,min_gap)
		found+=hits
	assert(found==0 and low>.001)
	var land=preload("res://atlas/district_land.gd").new()
	land.build(190,100.)
	var town=preload("res://atlas/townsfolk.gd").new()
	root.add_child(town)
	town.build("洛阳",land)
	var camera=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	var row=town.people[37]
	var actor=row[0]
	var coat=actor.get_node("Attire")
	var checks=0
	var small=INF
	var overlaps=0
	for k in 144:
		camera.position=actor.position+Vector3(1.,1.43,-1.)
		town.animate(k/24.,14.25)
		if k%4!=2:continue
		var shell=Layers.surface(coat.get_node("ShortJacket"))
		var rig=coat.get_node("Drape")
		assert(coat.get_node("BoundLapel").skin==coat.get_node("ShortJacket").skin)
		for arm in row[4]:
			var band=arm.get_node("Attire/BoundSleeve")
			assert(band.get_node(band.skeleton)==arm.get_node("Attire") and band.skin!=null)
		for name in ["Undershirt","CrossCollar","Underlap"]:
			var mesh=coat.get_node(name)
			var points=Layers.deform(mesh,Transform3D.IDENTITY)
			var rest=mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for i in rest.size():
				if rest[i].y<1.135 or rest[i].y>1.389:continue
				var pt=points[i]
				var level=rest[i].y
				var back=smoothstep(rig.TOP,1.148,level)
				var chest=smoothstep(1.135,1.312,level)
				var pivot=Vector3.ZERO
				for j in 3:
					var bone=rig.get_bone_global_pose(j)*mesh.skin.get_bind_pose(j)
					pivot+=(bone*(Vector3.UP*level))*[1.-back,back-chest,chest][j]
				var tangent=(pt-pivot).normalized()
				var hit=shell.intersect_segment(pivot,pt+tangent*.061)
				if not hit:continue
				checks+=1
				var distance=tangent.dot(hit.position-pt)
				small=minf(small,distance)
				if distance<-.0002:overlaps+=1
	print("Pose checks ",checks," overlaps ",overlaps," least ",small)
	assert(checks>19000 and overlaps==0 and small>.001)
	camera.free()
	town.free()
	land.free()
	print("PASS outer jacket clears the shirt, facing and collar")
	quit()
