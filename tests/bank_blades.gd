extends SceneTree
const Meadow=preload("res://atlas/meadow_floor.gd")
const Nature=preload("res://atlas/local_nature.gd")

func midribs(mesh:Mesh) -> PackedFloat32Array:
	var data:=mesh.surface_get_arrays(0)
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var roots:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var sections:PackedFloat32Array=data[Mesh.ARRAY_CUSTOM0]
	var lengths:=PackedFloat32Array()
	var excess:=0.
	assert(sections.size()==4*points.size())
	for i in points.size():
		var mid:=Vector3(sections[i*4],sections[i*4+1],sections[i*4+2])
		var arc:=sections[i*4+3]-Meadow.MIDRIB_TAG
		var start:=Vector3(roots[i].x,-.008,roots[i].y)
		var chord:=((mid-start)*Vector3(1.,Meadow.BANK_VERTICAL_SCALE,1.)).length()
		assert(chord<=arc+.00001 and points[i].distance_to(mid)<.016)
		if uv[i].y<.051:assert(arc==0. and mid==start)
		if uv[i].y>.999:
			assert(mid==points[i] and arc>0.)
			excess=maxf(excess,arc/chord-1.)
			lengths.append(arc)
	assert(lengths.size()==29 and excess>.05)
	print("arc / chord max ",1.+excess," tips ",lengths.size())
	return lengths

func ends(mesh:Mesh) -> PackedVector3Array:
	var data:=mesh.surface_get_arrays(0)
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var roots:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var coords:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var ids:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var result:=PackedVector3Array()
	for j in coords.size():
		assert(normals[j].is_normalized())
		if uv[j].y>.999:
			result.append(Vector3(roots[j].x,-.008,roots[j].y))
			result.append(coords[j])
	for k in range(0,ids.size(),3):
		assert(roots[ids[k]]==roots[ids[k+1]] and roots[ids[k]]==roots[ids[k+2]])
	assert(result.size()==58)
	return result

func _initialize():run.call_deferred()
func run():
	var close:=Meadow.new().sedges(12)
	var far:=Meadow.new().sedges(3)
	var old:=Meadow.new().tuft(831,false)
	assert(ends(close)==ends(far) and midribs(close)==midribs(far))
	assert(close.get_faces().size()==29*23*3 and far.get_faces().size()==29*5*3)
	far.custom_aabb=close.get_aabb()
	var nature:=Nature.new()
	root.add_child(nature)
	var at:=Vector3(495.1,-.84,-44.2)
	var pose:=nature.place(at,Vector3(2.,2.7,2.),.62)
	var grade:=Color(.61,.48,.23,1.)
	nature.scatter(close,nature.meadow,[pose],0.,155.,false,nature,16.,far,21.,{at:grade})
	var outer:MultiMeshInstance3D=nature.get_child(0)
	var inner:MultiMeshInstance3D=nature.get_child(1)
	assert(inner.visibility_range_end==outer.visibility_range_begin)
	assert(inner.multimesh.buffer==outer.multimesh.buffer)
	assert(inner.multimesh.use_custom_data and outer.multimesh.use_custom_data)
	# Dummy rendering has no instance buffer to read back.
	if DisplayServer.get_name()!="headless":
		# The compatibility renderer stores these channels as half floats.
		var packed:=inner.multimesh.get_instance_custom_data(0)
		for c in 4:assert(absf(packed[c]-grade[c])<.0005)
		assert(inner.multimesh.get_instance_transform(0).is_equal_approx(pose))
		assert(outer.multimesh.get_instance_color(0)==Color.WHITE)
		print("GPU confirmed slope, transform and neutral instance tint")
	for p in ends(close):
		if p.y>0.:continue
		var point:Vector3=pose*p
		var ground:=at.y+Vector2(.22,-.04).dot(Vector2(point.x-at.x,point.z-at.z))
		var lift:=Vector2(grade.r-.5,grade.g-.5).dot(Vector2(point.x-at.x,point.z-at.z))*2.
		assert(absf(point.y+lift-ground+.008*2.7)<.00001)
	print("triangles per clump, original ",old.get_faces().size()/3," close ",close.get_faces().size()/3," far ",far.get_faces().size()/3)
	nature.free()
	print("PASS shared 29 sedge roots and tips, bank grade data, LOD position and switch distance")
	quit()
