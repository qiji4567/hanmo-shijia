extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")

func _initialize():run.call_deferred()

func run():
	for kind in [0,1,2]:
		var body:=Node3D.new()
		root.add_child(body)
		var rig:=Rig.new()
		body.add_child(rig)
		rig.build(false,true,.5,false,kind)
		var data:=rig.animal.mesh.surface_get_arrays(0)
		var zones:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
		var rings:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
		var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
		var bones:PackedInt32Array=data[Mesh.ARRAY_BONES]
		var weights:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
		var roots:=0
		var count:=0
		var length:=0.
		for i in zones.size():
			if zones[i].y>-.5:continue
			assert(bones[i*4]==Rig.HEAD and weights[i*4]>.999)
			assert(absf(rings[i].length()-1.)<.002 and normals[i].is_normalized())
			if zones[i].x==0. and rings[i].x>.999:roots+=1
			length=maxf(length,zones[i].x)
			count+=1
		print("breed ",kind," beams ",roots," longest ",length," vertices ",count)
		assert(roots==[8,6,12][kind] and count<1800 and length>.31)
		for young in [false,true]:
			rig.set_appearance(young,young)
			for tag:Vector2 in rig.animal.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
				assert(tag.y>=0.)
		body.free()
	print("PASS paired tines, head binding, fluting, smooth normals, juvenile and doe exclusions")
	quit()
