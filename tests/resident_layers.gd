extends SceneTree
const Folk=preload("res://atlas/townsfolk.gd")
const Land=preload("res://atlas/district_land.gd")
const Wardrobe=preload("res://atlas/wardrobe.gd")
const Body=preload("res://atlas/resident_head.gd")
const Stride=preload("res://atlas/resident_stride.gd")

# Apply the actual skin matrices and weight arrays before testing the sewn
# triangles. This catches vertices between the sparse collision samples.
static func deform(piece:MeshInstance3D,frame:Transform3D):
	var a=piece.mesh.surface_get_arrays(0)
	var rig=piece.get_node(piece.skeleton)
	var poses:Array[Transform3D]=[]
	for i in rig.get_bone_count():
		poses.append(frame*rig.get_bone_global_pose(i)*piece.skin.get_bind_pose(i))
	var input:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	if piece.get_blend_shape_count()>0:
		assert(piece.mesh.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_NORMALIZED)
		var shapes=piece.mesh.surface_get_blend_shape_arrays(0)
		var base=input.duplicate()
		for j in shapes.size():
			var weight=piece.get_blend_shape_value(j)
			var target=shapes[j][Mesh.ARRAY_VERTEX]
			for i in input.size():input[i]+=(target[i]-base[i])*weight
	var joints:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var vertices=PackedVector3Array()
	vertices.resize(input.size())
	for i in input.size():
		var p=Vector3.ZERO
		for k in 4:
			var w=weights[i*4+k]
			if w>.00001:p+=(poses[joints[i*4+k]]*input[i])*w
		vertices[i]=p
	return vertices

static func surface(mesh:MeshInstance3D):
	var a=mesh.mesh.surface_get_arrays(0)
	var v=deform(mesh,Transform3D.IDENTITY)
	var index:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var faces=PackedVector3Array()
	faces.resize(index.size())
	for j in index.size():faces[j]=v[index[j]]
	var shell=TriangleMesh.new()
	shell.create_from_faces(faces)
	return shell

static func overlap(row,cloth):
	var suit=row[0].get_node("Attire")
	var shell=surface(suit.get_child(0))
	var worst=0.
	var source
	var exposed=0
	var checks=0
	var least=INF
	for leg in row[3]:
		var frame=suit.transform.affine_inverse()*leg.transform
		var pants=deform(leg.get_node("Trousers"),frame)
		for v in pants:
			if v.y<cloth.bottom+.042 or v.y>.818:continue
			var dir=Vector3(v.x,0.,v.z).normalized()
			if dir.length_squared()<.5:continue
			var hit=shell.intersect_segment(Vector3(0.,v.y,0.),v+dir*.35)
			if not hit:continue
			checks+=1
			var distance=dir.dot(v-hit.position)
			least=minf(least,-distance)
			if distance>.0002:exposed+=1
			if distance>worst:
				worst=distance
				source=v
	return [worst,exposed,checks,source,least]

func _initialize():run.call_deferred()
func run():
	var land=Land.new()
	land.build(190,100.)
	var folk=Folk.new()
	root.add_child(folk)
	folk.build("洛阳",land)
	var row=folk.people[37]
	var agent=row[0]
	var profile=folk.assignments[37].profile
	var stride=Stride.new()
	agent.rotation=Vector3.ZERO
	agent.position=Vector3(0.,land.height_at(0.,0.),0.)
	stride.fit(row)
	var worst=0.
	var checks=0
	var exposed=0
	var frames=0
	for cut in [3,4,7,2,6,1,8,5,9]:
		Wardrobe.apply(agent,row[4],cut*1000+106)
		Body.shape_figure(agent,row[4],row[3],profile,row[5])
		var peak=0.
		var found=0
		var sample
		var low=INF
		for k in 30:
			agent.position.z=-k/30.
			agent.position.y=land.height_at(0.,agent.position.z)
			stride.drive(row,2.+k/30.,true,land)
			if k%2==1:continue
			var result=overlap(row,stride.drape)
			if result[0]>peak:
				sample=[k,result[3]]
				peak=result[0]
			found+=result[1]
			checks+=result[2]
			low=minf(low,result[4])
			frames+=1
		print("Cut ",cut," intersections ",found," peak ",peak," clearance ",low," sample ",sample)
		worst=maxf(worst,peak)
		exposed+=found
		stride.relax()
	print("Frames ",frames," probes ",checks," exposed ",exposed," peak ",worst)
	land.free()
	assert(worst<.0005 and checks>100000)
	print("PASS weighted trouser vertices against posed garment triangles")
	quit()
