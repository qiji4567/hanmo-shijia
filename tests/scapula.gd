extends SceneTree
const Draft=preload("res://atlas/draft_rig.gd")
const Rig=preload("res://atlas/woodland_rig.gd")
func _initialize():run.call_deferred()

# Compare the centre line of the actual skin with the original bone corner.
func check_joints(rig:Rig,surface:Array)->void:
	var ids:PackedInt32Array=surface[Mesh.ARRAY_BONES]
	var points:PackedVector3Array=surface[Mesh.ARRAY_VERTEX]
	var sides:=14 if rig is Draft else 12
	for limb in 4:
		var bone:=Rig.LEGS+limb*4
		var first:=-1
		for i in points.size():
			if ids[i*4+1]==bone and ids[i*4]<2:
				first=i
				break
		assert(first>=0)
		for joint in [1,2]:
			var row:=7 if joint==1 else 13
			var line:=PackedVector3Array()
			for delta in [-1,0,1]:
				var centre:=Vector3.ZERO
				for col in sides:centre+=points[first+(row+delta)*sides+col]
				line.append(centre/sides)
			var bend:float=(rig.points[bone+joint]-rig.points[bone+joint-1]).angle_to(rig.points[bone+joint+1]-rig.points[bone+joint])
			var arc:float=(line[1]-line[0]).angle_to(line[2]-line[1])
			assert(line[1].distance_to(rig.points[bone+joint])<.025)
			assert(arc>0. and arc<.5*bend)

func inspect(rig:Rig,mesh:Mesh,hair:bool)->int:
	var data:=mesh.surface_get_arrays(0)
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var tags:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var ids:PackedInt32Array=data[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
	if not hair:check_joints(rig,data)
	if not hair and not rig is Draft:
		var bind:PackedFloat32Array=data[Mesh.ARRAY_CUSTOM0]
		assert(bind.size()==points.size()*3)
		for i in points.size():
			var v:=Vector3(bind[i*3],bind[i*3+1],bind[i*3+2])
			assert(v.is_equal_approx(points[i]))
	var counts:=[0,0,0,0]
	var total:=0
	for i in points.size():
		if absf(tags[i].y-(7. if hair else 2.))>.01:continue
		var weight:=0.
		for k in 4:
			var index:=i*4+k
			var amount:=weights[index]
			weight+=amount
			var bone:=ids[index]
			if amount<.003 or bone<Rig.LEGS or bone>=Rig.WITHERS:continue
			assert((bone-Rig.LEGS)%4==0 and amount<.21)
			var limb:=(bone-Rig.LEGS)>>2
			var point:=points[i]
			# Hair UV stores its follicle position, including bent tips.
			if hair:point=Vector3(uv[i].x,uv[i].y,tags[i].x)
			assert(point.z*rig.points[bone].z>0.)
			var shoulder_distance:=absf(point.x-rig.points[Rig.LEGS].x)
			var hip_distance:=absf(point.x-rig.points[Rig.LEGS+8].x)
			assert((hip_distance<shoulder_distance)==(limb>=2))
			counts[limb]+=1
			total+=1
		assert(absf(weight-1.)<.00015)
	assert(counts.min()>=9)
	if not hair:
		assert(counts[0]==counts[1] and counts[2]==counts[3])
	return total

func run():
	var shell:=0
	var coat:=0
	for breed in 4:
		for young in [false,true]:
			var body:=Node3D.new()
			root.add_child(body)
			var rig:=Rig.new()
			body.add_child(rig)
			rig.build(breed==3,false,.27,young,breed%3)
			shell+=inspect(rig,rig.animal.mesh,false)
			coat+=inspect(rig,rig.guard.mesh,true)
			body.free()
	for donkey in [false,true]:
		var body:=Node3D.new()
		root.add_child(body)
		var rig:=Draft.new()
		body.add_child(rig)
		rig.fit(donkey,.23)
		shell+=inspect(rig,rig.animal.mesh,false)
		coat+=inspect(rig,rig.guard.mesh,true)
		var excursion:=0.
		for frame in 120:
			rig.pull(1./60.,frame/50.,true,"挽车")
			var slide:=rig.get_bone_pose_position(10).x-rig.get_bone_pose_position(14).x
			excursion=maxf(excursion,absf(slide))
		assert(excursion>.06 and excursion<.2)
		print("Donkey ",donkey," shoulder travel ",excursion)
		rig.pull(0.,3.,false,"饮水")
		for i in [10,14]:
			assert(rig.get_bone_pose_position(i).is_equal_approx(rig.get_bone_rest(i).origin))
		body.free()
	print("PASS 10 skins, ",shell," trunk vertices and ",coat," guard vertices coupled to same-side shoulders and hips")
	quit()
