extends SceneTree
const Details=preload("res://atlas/street_details.gd")
const Produce=preload("res://atlas/market_produce.gd")
func _initialize():call_deferred("run")

func run():
	for place in ["洛阳","敦煌","竹里村","江浦镇"]:
		var district=Node3D.new()
		root.add_child(district)
		var details=Details.new()
		details.setup(district,place,2)
		var frame=Transform3D(Basis(Vector3.UP,PI),Vector3(3,0,8))
		details.stand(frame,posmod(-details.locality,3))
		var far=details.root.get_child(0)
		var near=details.root.get_node("OrchardStall")
		assert(far.mesh==Details.meshes.Stall0 and near.mesh!=far.mesh)
		assert(near.transform==far.transform and near.visibility_range_end==far.visibility_range_begin)
		assert(far.mesh.get_aabb().is_equal_approx(near.mesh.custom_aabb))
		var found=false
		for i in far.mesh.get_surface_count():
			if far.mesh.surface_get_material(i).resource_name=="pot":
				assert(near.get_surface_override_material(i)==Produce.skin())
				var a=near.mesh.surface_get_arrays(i)
				assert(a[Mesh.ARRAY_COLOR].size()==a[Mesh.ARRAY_VERTEX].size())
				assert(a[Mesh.ARRAY_INDEX].size()>54000)
				for v in a[Mesh.ARRAY_VERTEX]:
					assert(v.is_finite() and absf(v.x)<1.67 and v.y>.98 and v.y<1.4 and absf(v.z)<.34)
				found=true
			else:assert(near.get_surface_override_material(i)==far.get_surface_override_material(i))
		assert(found)
		district.free()
	assert(Produce.batches.size()==4)
	print("PASS matching fruit LOD ranges, basket bounds, original timber and four regions")
	quit()
