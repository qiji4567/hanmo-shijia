extends SceneTree
const Blades=preload("res://atlas/meadow_floor.gd")
const Nature=preload("res://atlas/local_nature.gd")
const Country=preload("res://atlas/country_ecology.gd")

func _initialize(): run.call_deferred()

# Read original vertices. get_faces() rounds each coordinate for collision use.
func vertices(mesh:ArrayMesh) -> PackedVector3Array:
	var a:=mesh.surface_get_arrays(0)
	var output:=PackedVector3Array()
	for id in a[Mesh.ARRAY_INDEX]: output.append(a[Mesh.ARRAY_VERTEX][id])
	return output

func run():
	for low in [true,false]:
		var close:=Blades.new().tuft(850,low)
		var middle:=Blades.new().middle(850,low,close)
		var a:=vertices(close)
		var b:=vertices(middle)
		assert(a.size()==b.size()*9 and b.size()>0)
		assert(close.get_aabb()==middle.custom_aabb)
		for i in range(0,b.size(),3):
			# Same tip, ground point and orientation. Only curvature and width change.
			assert(b[i+1].is_equal_approx(a[i*9+25]))
			assert(((b[i]+b[i+2])*.5).is_equal_approx((a[i*9]+a[i*9+2])*.5))
		var n:=Nature.new()
		root.add_child(n)
		var marks:=[Transform3D(Basis.IDENTITY,Vector3(2.,0.,3.)),Transform3D(Basis(Vector3.UP,.77),Vector3(1.,0.,2.))]
		n.scatter(close,n.meadow,marks,0.,34.,false,n,12.,middle,17.)
		assert(n.get_child_count()==2)
		var outer:MultiMeshInstance3D=n.get_child(0)
		var inner:MultiMeshInstance3D=n.get_child(1)
		assert(outer.visibility_range_begin==inner.visibility_range_end and inner.visibility_range_end_margin==0.)
		assert(outer.multimesh.mesh==middle and inner.multimesh.mesh==close)
		assert(outer.multimesh.instance_count==marks.size())
		assert(outer.multimesh.buffer==inner.multimesh.buffer)
		n.free()
	Country.make_library()
	assert(Country.shapes.middle_grass.get_faces().size()*9==Country.shapes.sward.get_faces().size())
	var tall:=vertices(Country.shapes.near_tussock)
	var far:=vertices(Country.shapes.grass)
	assert(Country.shapes.near_tussock.get_aabb()==Country.shapes.grass.custom_aabb)
	assert(tall.size()==22*27 and far.size()==22*9)
	var fine_data:Array=Country.shapes.near_tussock.surface_get_arrays(0)
	var far_data:Array=Country.shapes.grass.surface_get_arrays(0)
	var mid_data:Array=Country.shapes.middle_tussock.surface_get_arrays(0)
	assert(Country.shapes.middle_tussock.custom_aabb==Country.shapes.near_tussock.get_aabb())
	assert(mid_data[Mesh.ARRAY_INDEX].size()==22*9 and mid_data[Mesh.ARRAY_VERTEX].size()==22*5)
	var open_blades:=0
	var upright_blades:=0
	for i in 22:
		assert(tall[i*27+25].is_equal_approx(far[i*9+7]))
		assert(((tall[i*27]+tall[i*27+2])*.5).is_equal_approx((far[i*9]+far[i*9+2])*.5))
		var foot:Vector2=fine_data[Mesh.ARRAY_TEX_UV2][fine_data[Mesh.ARRAY_INDEX][i*27]]
		assert(foot.length()>.01)
		var tip:=tall[i*27+25]
		var spread:=Vector2(tip.x,tip.z).distance_to(foot)/tip.y
		if foot.length()>.15:
			assert(spread>1.)
			open_blades+=1
		if foot.length()<.055:
			assert(spread<.86)
			upright_blades+=1
		for vertex in 9:
			var at:int=mid_data[Mesh.ARRAY_INDEX][i*9+vertex]
			var original:int=fine_data[Mesh.ARRAY_INDEX][i*27+[0,13,2,2,13,17,13,25,17][vertex]]
			for k in 4:
				assert(mid_data[Mesh.ARRAY_CUSTOM0][4*at+k]==fine_data[Mesh.ARRAY_CUSTOM0][4*original+k])
			var arc:float=mid_data[Mesh.ARRAY_CUSTOM0][4*at+3]-Blades.MIDRIB_TAG
			assert(arc>=0. and (arc==0.)==(mid_data[Mesh.ARRAY_TEX_UV][at].y<.051))
			for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
				assert(mid_data[channel][at].is_equal_approx(fine_data[channel][original]))
			assert(mid_data[Mesh.ARRAY_NORMAL][at].dot(fine_data[Mesh.ARRAY_NORMAL][original])>.9999)
			assert(far_data[Mesh.ARRAY_TEX_UV2][far_data[Mesh.ARRAY_INDEX][i*9+vertex]]==foot)
	print("outer blades ",open_blades," upright shoots ",upright_blades)
	assert(open_blades>0 and upright_blades>0)
	print("PASS matching tips, origins, visibility, transforms and 88% fewer mid-distance meadow triangles")
	quit()
