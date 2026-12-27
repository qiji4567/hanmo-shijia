extends SceneTree
const Coil=preload("res://atlas/resident_coil.gd")
const Head=preload("res://atlas/resident_head.gd")
const Wear=preload("res://atlas/wardrobe.gd")

func _initialize():
	run.call_deferred()

func verify_flow(model:Mesh,stride:int):
	var arrays=model.surface_get_arrays(0)
	var points=arrays[Mesh.ARRAY_VERTEX]
	var custom=arrays[Mesh.ARRAY_CUSTOM0]
	var normals=arrays[Mesh.ARRAY_NORMAL]
	assert(custom.size()==points.size()*4)
	var residual=0.
	var gap=0.
	for i in points.size():
		var axis=Vector3(custom[4*i],custom[4*i+1],custom[4*i+2])*2.-Vector3.ONE
		assert(absf(axis.length()-1.)<.0001 and custom[4*i+3]==1.)
		assert(points[i].is_finite() and normals[i].is_finite())
		residual=maxf(residual,absf(axis.dot(normals[i])))
		if i%stride==0:gap=maxf(gap,points[i].distance_to(points[i+stride-1]))
	assert(residual<.002 and gap<.00001)
	return points.size()

func run():
	var count=0
	var attached=0
	var details=0
	for hair in 4:
		var coil=Coil.mesh(hair)
		assert(not coil is SphereMesh)
		details+=verify_flow(coil,Coil.SIDES+1)
		var turn=0.
		var hollow=0.
		for j in 24:
			var a=(j+.5)/24.
			var point=Coil.sample(a,.62,hair)
			var root_base=Coil.sample(a,.30,hair)
			turn+=absf(Vector2(point.x,point.z).angle_to(Vector2(root_base.x,root_base.z)))/24.
			hollow=maxf(hollow,Coil.sample(a,.81,hair).y-Coil.sample(a,1.,hair).y)
		print("Style ",hair," winding radians ",turn," tuck ",hollow)
		assert(turn>.78 and hollow>.052)
		for age in [3,8,14,19,32,51,72,85]:
			for variant in 2:
				var figure=Node3D.new()
				root.add_child(figure)
				var skull=Node3D.new()
				figure.add_child(skull)
				Head.build(skull,{"name":"蒋苗","age":age,"variant":variant,"tone":3,"hair":hair,"voice":1},Color("#bc8665"),null)
				var hair_cap=skull.get_node("Hair")
				if not variant:details+=verify_flow(hair_cap.mesh,97)
				if age>=15:
					var bun=skull.get_node("Topknot")
					assert(bun.mesh==coil and skull.has_node("BunTie"))
					var base=skull.get_node("BunTie").position
					var distance=INF
					for p in hair_cap.mesh.surface_get_arrays(0)[0]:distance=minf(distance,p.distance_to(base))
					assert(distance<.033)
					attached+=1
				assert(skull.get_node("Flyaways").mesh.get_faces().size()>330)
				figure.free()
				count+=1
	Head.set_wind(Vector2(3.2,-4.1))
	Head.set_wet(.83)
	for mat in Head.hair_materials.values():
		assert(mat.get_shader_parameter("weather_wind").is_equal_approx(Vector2(3.2,-4.1)))
		assert(is_equal_approx(mat.get_shader_parameter("wetness"),.83))
	print("Profiles ",count," scalp and coil samples ",details," attached ",attached)
	print("PASS hair direction, root continuity, gathered winding, attached knots and rain on four styles")
	quit()
