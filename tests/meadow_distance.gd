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
	for i in 22:
		assert(tall[i*27+25].is_equal_approx(far[i*9+7]))
		assert(((tall[i*27]+tall[i*27+2])*.5).is_equal_approx((far[i*9]+far[i*9+2])*.5))
	print("PASS matching tips, origins, visibility, transforms and 88% fewer mid-distance meadow triangles")
	quit()
