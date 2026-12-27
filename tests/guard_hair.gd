extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")
const Draft=preload("res://atlas/draft_rig.gd")

func _initialize(): run.call_deferred()

func check(rig:Rig):
	var mesh:Mesh=rig.guard.mesh
	var data:=mesh.surface_get_arrays(0)
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var zones:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var bones:PackedInt32Array=data[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
	assert(rig.guard.get_node(rig.guard.skeleton)==rig and rig.guard.skin==rig.skin)
	assert(rig.guard.visibility_range_end<6. and rig.guard.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert(rig.guard.material_override==rig.animal.material_override)
	var blended:=0
	var longest:=0.
	var ruff:=0
	var muzzle:=0
	var light_ends:=0
	var dark_ends:=0
	var shades:PackedColorArray=data[Mesh.ARRAY_COLOR]
	var i:=0
	var bent:=0
	while i<points.size():
		assert(zones[i].y in [6.,7.] and normals[i].is_normalized())
		var total:=0.
		var links:=0
		for k in 4:
			var n:=4*i+k
			if weights[n]>.001: links+=1
			assert(bones[n]>=0 and bones[n]<rig.get_bone_count())
			assert(bones[n]==bones[n+8] and weights[n]==weights[n+8])
			total+=weights[n]
		if links>1: blended+=1
		assert(absf(total-1.)<.00015)
		var root_point:Vector3=(points[i]+points[i+1])*.5
		var span:=root_point.distance_to(points[i+2])
		longest=maxf(longest,span)
		if rig.wolf:
			if root_point.x>.57 and root_point.x<.68 and absf(root_point.z)>.085 and span>.04:ruff+=1
			if root_point.x>.815 and span<.022:muzzle+=1
			if shades[i+2].r>shades[i].r+.04:light_ends+=1
			if shades[i+2].r<shades[i].r-.04:dark_ends+=1
		var curved:=i+3<points.size() and shades[i+3].a>.1
		if curved:
			bent+=1
			assert(absf(shades[i+3].a-.53)<.01 and shades[i+4].a==shades[i+3].a)
			for k in 4:
				for j in [3,4]:
					assert(bones[4*(i+j)+k]==bones[4*i+k])
					assert(weights[4*(i+j)+k]==weights[4*i+k])
			var mid:Vector3=(points[i+3]+points[i+4])*.5
			assert((mid-root_point.lerp(points[i+2],.53)).dot(normals[i])>.001)
		i+=5 if curved else 3
	assert(bent>0 and i==points.size())
	if rig.wolf:
		assert(ruff>70 and muzzle>70 and light_ends>500 and dark_ends>500)
	assert(blended>1000 and longest<.095)
	print("Bent strands ",bent," blended ",blended," longest ",longest)
	return longest

func run():
	var lengths:=[]
	for kind in ["鹿","狼","马","驴"]:
		var body:=Node3D.new()
		root.add_child(body)
		var rig:Rig=Draft.new() if kind in ["马","驴"] else Rig.new()
		body.add_child(rig)
		if rig is Draft: rig.fit(kind=="驴",.17)
		else: rig.build(kind=="狼",kind=="鹿",.17)
		lengths.append(check(rig))
		if kind=="狼":
			rig.set_appearance(false,true)
			check(rig)
		if kind=="鹿":
			var old:=rig.guard.mesh
			rig.set_appearance(false,true)
			assert(old!=rig.guard.mesh)
			rig.set_appearance(true)
			assert(old==rig.guard.mesh)
		body.free()
	assert(lengths[1]>lengths[0] and lengths[3]>lengths[2])
	print("PASS shared skinned guard hairs, regional lengths, density, normalized roots and distance cutoff")
	quit()
