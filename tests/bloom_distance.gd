extends SceneTree
const Meadow=preload("res://atlas/meadow_floor.gd")
const Ecology=preload("res://atlas/country_ecology.gd")

func _initialize():run.call_deferred()

func ends(mesh:Mesh) -> Dictionary:
	var a:=mesh.surface_get_arrays(0)
	var coord:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var roots:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
	var pos:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var sockets:PackedFloat32Array=a[Mesh.ARRAY_CUSTOM0]
	var tips:={}
	for k in pos.size():
		if coord[k].y!=3.:continue
		var anchor:=Vector3(sockets[3*k],sockets[3*k+1],sockets[3*k+2])
		var root:=roots[k]
		if not tips.has(root):tips[root]=[]
		tips[root].append([anchor,pos[k]])
	return tips

func run():
	for key in [531,1732]:
		var near_mesh:=Meadow.new().blossoms(key)
		var far_mesh:=Meadow.new().middle_blossoms(key,near_mesh)
		assert(far_mesh.custom_aabb==near_mesh.get_aabb())
		var a:=ends(near_mesh)
		var b:=ends(far_mesh)
		assert(a.size()==4 and b.size()==4)
		for foot in a:
			assert(b.has(foot) and b[foot].size()==8)
			for tip in b[foot]:
				var closest:=INF
				for v in a[foot]:
					assert(v[0]==tip[0])
					closest=minf(closest,v[1].distance_to(tip[1]))
				assert(closest<.0012)
		var close_count:=near_mesh.get_faces().size()/3
		var mid_count:=far_mesh.get_faces().size()/3
		assert(mid_count*4<close_count)
		print("seed ",key," triangles ",close_count," / ",mid_count)
	var eco:=Ecology.new()
	root.add_child(eco)
	eco.build(preload("res://tests/country_ecology.gd").TestLand.new(),Vector2i.ZERO,190,null)
	var eye:=Camera3D.new()
	eco.add_child(eye)
	eye.make_current()
	eye.position=Vector3(5.,3.,5.)
	eco.present(.04,1,10.,{})
	var patch:Node3D=eco.grass_cells[Vector2i.ZERO]
	var near_node:MultiMeshInstance3D=patch.get_node("Blossoms")
	var far_node:MultiMeshInstance3D=patch.get_node("MiddleBlossoms")
	assert(near_node.visibility_range_end==far_node.visibility_range_begin)
	assert(near_node.visible and far_node.visible)
	assert(near_node.multimesh.instance_count==far_node.multimesh.instance_count)
	eco.present(.04,3,10.,{})
	assert(not near_node.visible and not far_node.visible)
	eco.free()
	print("PASS 32 petal tips, stalk hinges, matched visibility, seasonal hiding and flower mesh reduction")
	quit()
