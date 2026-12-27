extends SceneTree
const Ecology=preload("res://atlas/country_ecology.gd")
const Land=preload("res://tests/country_ecology.gd").TestLand

func _initialize():run.call_deferred()

func run():
	var eco:=Ecology.new()
	root.add_child(eco)
	var ground:=Land.new()
	eco.build(ground,Vector2i.ZERO,190,null)
	var mesh:Mesh=eco.shapes.young_grass
	var a:=mesh.surface_get_arrays(0)
	var order:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var roots:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
	var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	assert(order.size()==21*3*3)
	for i in range(0,order.size(),9):
		var foot:=roots[order[i]]
		for j in 9:assert(roots[order[i+j]]==foot)
		for j in [0,3,6]:
			var centre:Vector3=(points[order[i+j]]+points[order[i+j+2]])*.5
			assert(centre.is_equal_approx(Vector3(foot.x,-.005,foot.y)))
			assert(points[order[i+j+1]].y>.005 and points[order[i+j+1]].y<.12)
	var cam:=Camera3D.new()
	eco.add_child(cam)
	cam.make_current()
	cam.position=Vector3(8.,3.,8.)
	var before:=eco.random.state
	eco.present(.04,1,10.,{})
	var patch:Node3D=eco.grass_cells[Vector2i.ZERO]
	var count:=0
	var food:=0
	var flower_count:=0
	var tufts:={}
	var flowers:=[]
	for node:MultiMeshInstance3D in patch.get_children():
		var mm:=node.multimesh
		if mm.mesh==eco.shapes.blossom:
			flower_count=mm.instance_count
			if DisplayServer.get_name()!="headless":
				for i in flower_count:
					var spot:=mm.get_instance_transform(i).origin
					var where:=Vector2(spot.x,spot.z)
					if eco.beds.clear_at(where,.51):flowers.append(where)
		if mm.mesh in [eco.shapes.sward,eco.shapes.near_tussock]:food+=mm.instance_count
		if mm.mesh!=mesh:continue
		count+=mm.instance_count
		assert(node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if DisplayServer.get_name()=="headless":continue
		for i in mm.instance_count:
			var pt:=mm.get_instance_transform(i).origin
			var at:=Vector2(pt.x,pt.z)
			tufts[at]=true
			assert(absf(eco.hoof_height(at)-pt.y)<.001)
			assert(eco.beds.clear_at(at,.51) and eco.available(at))
			assert(mm.get_instance_custom_data(i).g*64.<8.5)
	assert(eco.random.state==before and count>0 and count<=256+flower_count)
	if DisplayServer.get_name()!="headless":
		assert(not flowers.is_empty() and count-flowers.size()<=256)
		for where in flowers:assert(tufts.has(where))
		print("Bloom fringes ",flowers.size())
	assert(food==eco.forage[Vector2i.ZERO].size())
	print("PASS rooted fans, ",count," clusters, ",food," unaltered forage sites, GPU ",DisplayServer.get_name()!="headless")
	eco.free()
	quit()
