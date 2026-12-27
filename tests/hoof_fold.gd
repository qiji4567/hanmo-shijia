extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")
const Kinds=preload("res://atlas/country_cervids.gd")

func _initialize():run.call_deferred()

# Recover the solid hoof vertices from the mesh, independently of the
# analytic pressure point used in the joint solver.
func toes(rig:Rig)->Array:
	var sets:=[[],[],[],[]]
	var data:=rig.animal.mesh.surface_get_arrays(0)
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var weights:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
	var bones:PackedInt32Array=data[Mesh.ARRAY_BONES]
	for i in points.size():
		var joint:=bones[i*4]
		var n:=joint-Rig.LEGS-3
		if n<0 or n>=16 or n%4!=0 or weights[i*4]<.999:continue
		sets[n>>2].append(points[i]-rig.points[joint])
	for group in sets:assert(group.size()>=180)
	return sets

func run():
	var samples:=0
	var min_gap:=INF
	var max_gap:=-INF
	var error:=0.
	var stagger:=0.
	for breed in 3:
		for young in [false,true]:
			var actor:=Node3D.new()
			root.add_child(actor)
			actor.scale=Vector3.ONE*Kinds.SCALE[breed]*(.71 if young else 1.)
			var rig:=Rig.new()
			actor.add_child(rig)
			rig.build(false,false,1.2,young,breed)
			var sets:=toes(rig)
			for f in 121:
				var rest:=1.-absf(f/60.-1.)
				actor.position.y=-.51*rest*actor.scale.y
				rig.pose(f/24.,1./24.,0.,rest,0.)
				var fore:=0.
				var grounded:=0
				for i in 4:
					var pose:=rig.get_bone_global_pose(Rig.LEGS+i*4+3)
					var gap:=INF
					for v:Vector3 in sets[i]:
						gap=minf(gap,(actor.transform*(pose*v)).y)
					var support:=(actor.transform*rig.sole_point(pose)).y
					error=maxf(error,absf(gap-support))
					min_gap=minf(min_gap,gap)
					max_gap=maxf(max_gap,gap)
					if i==0:fore=gap
					if i==1:stagger=maxf(stagger,absf(fore-gap))
					if absf(gap)<.002:grounded+=1
					if f%60==0:assert(absf(gap)<.002)
					samples+=1
				assert(grounded>=2)
			actor.free()
	print(samples," samples, mesh clearance ",min_gap," to ",max_gap," m; peak approximation error ",error," m, fore gap difference ",stagger)
	assert(min_gap>-.001 and max_gap<.049 and error<.002 and stagger>.016)
	print("PASS full kneel and rise, toe mesh and pressure, three breeds and two sizes")
	quit()
