extends SceneTree
const Field=preload("res://atlas/country_settlement.gd")
func _initialize():call_deferred("run")
func run():
	var field=Field.new()
	root.add_child(field)
	var points=PackedVector3Array([Vector3(-3.,2.,19.),Vector3(5.,2.,27.)])
	var mat=ShaderMaterial.new()
	mat.shader=Field.SURFACE
	var far=field._plant_cereal(points,mat)
	for rice in [false,true,false]:
		Field.dress_field(far,rice)
		var near=far.get_node("EarDetail")
		assert(far.get_child_count()==1 and near.material_override==mat)
		assert(far.visibility_range_begin==near.visibility_range_end)
		assert(near.custom_aabb.is_equal_approx(far.custom_aabb))
		assert(near.multimesh.mesh==Field.cereal_mesh(rice,true))
		assert(far.multimesh.mesh==Field.cereal_mesh(rice))
		for i in points.size():
			assert(far.custom_aabb.has_point(points[i]+Vector3.UP))
			assert(far.multimesh.get_instance_transform(i)==near.multimesh.get_instance_transform(i))
		var data=near.multimesh.mesh.surface_get_arrays(0)
		var kinds={}
		for i in data[Mesh.ARRAY_VERTEX].size():
			var v=data[Mesh.ARRAY_VERTEX][i]
			var slot=data[Mesh.ARRAY_TEX_UV2][i]
			assert(v.is_finite() and absf(v.y-slot.y)<.001)
			kinds[roundi(slot.x)]=true
		var tris=data[Mesh.ARRAY_INDEX].size()/3
		print("Rice ",rice," triangles ",tris," bounds ",near.custom_aabb)
		assert(tris>1000 and tris<3000 and kinds.has(7) and kinds.has(8) and kinds.has(9))
		field.hide()
		assert(not near.is_visible_in_tree())
		field.show()
	field.free()
	print("PASS crop stages share LOD transforms, growth weights, plant slots and material")
	quit()
