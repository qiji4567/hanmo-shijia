extends SceneTree
const Housing=preload("res://atlas/city_housing.gd")
const Entry=preload("res://atlas/ward_entry.gd")
const Fronts=preload("res://atlas/ward_fronts.gd")
const Layout=preload("res://atlas/city_layout.gd")
const Places=preload("res://atlas/settlement_catalog.gd")
var triangles:=0
var clearance:=INF
var hands:=0
var smallest:=INF

func _initialize():run.call_deferred()

func validate(mesh:ArrayMesh,gate:bool):
	var a=mesh.surface_get_arrays(0)
	var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	assert(p.size()==normals.size() and indices.size()>0)
	assert(indices.size() % 3 == 0)
	for i in range(indices.size()):
		assert(indices[i] >= 0 and indices[i] < p.size())
	for v in p.size():
		assert(p[v].is_finite() and absf(normals[v].length()-1.)<.001)
		var at=p[v]
		if at.z>5.24 and absf(at.x)<1.29 and at.y>.25:
			clearance=minf(clearance,at.y*.91)
	if gate:
		for c in a[Mesh.ARRAY_COLOR]:
			if c.a>.89 and c.a<.935:hands+=1
	for k in range(0,indices.size(),3):
		var i=indices[k]
		var n=(p[indices[k+2]]-p[i]).cross(p[indices[k+1]]-p[i])
		smallest=minf(smallest,n.length())
		assert(n.length()>.0000001 and n.normalized().dot(normals[i])>.999)
		triangles+=1

func sample(fronts,eye:Vector3):
	var expected={}
	var poses={}
	var got={}
	for key in fronts.cells:
		for p:Transform3D in fronts.cells[key]:
			if p.origin.distance_to(eye)<=Fronts.NEAR:expected[p.origin]=key.z
			poses[p.origin]=p
	fronts.present(eye)
	var gpu=DisplayServer.get_name()!="headless"
	for i in fronts.groups.size():
		var g=fronts.groups[i]
		var mm=g.multimesh
		assert(g.visible==(mm.visible_instance_count>0))
		var targets=expected.keys().filter(func(at):return expected[at]==i)
		assert(mm.visible_instance_count==targets.size())
		for k in mm.visible_instance_count:
			# The dummy renderer has no per-instance transform buffer.
			var pose=mm.get_instance_transform(k) if gpu else poses[targets[k]]
			var at=pose.origin
			assert(not got.has(at) and poses[at].is_equal_approx(pose))
			assert(g.custom_aabb.encloses(pose*mm.mesh.get_aabb()))
			got[at]=i
	assert(expected==got and got.size()==fronts.active)
	return got.size()

func run():
	var eyes=[Vector3(0.,1.65,.0),Vector3(138.,1.63,5.),Vector3(170.,1.72,8.),Vector3(-173.,1.49,-31.)]
	var covered=0
	var styles={}
	var addresses=0
	var fixtures=0
	for place in Places.CITIES:
		var rank=place[3]
		var belt=Places.climate_belt(place[0])
		var route=Layout.make(rank,Places.fortified(place[0]))
		for lot in route.lots:
			var off=lot.entrance-lot.building
			var local=off.rotated(lot.angle)
			assert(absf(local.x)<.001 and local.y>=lot.size.y*.5+1.99)
			addresses+=1
		styles[Vector2i(rank,belt)]=true
	for combo in styles:
		var seed=999+combo.x*108+combo.y
		var housing=Housing.new()
		root.add_child(housing)
		var lots=[]
		for row in 5:
			for i in 23:
				var mid=Vector2((i-11)*17.2,(row-2)*16.5)
				lots.append({"id":"home_%d"%lots.size(),"building":mid,"size":Vector2(12.,8.),"angle":row*PI*.5})
		housing.build({"sites":[],"lots":lots,"blocks":[]},null,seed,combo.x,combo.y)
		var tray=housing.fronts
		assert(tray.get_parent()==housing and tray.groups.size()==5)
		for stand in tray.groups:
			validate(stand.multimesh.mesh,true)
		for k in 5:
			var entry=Entry.new()
			entry.configure(k,combo.x,combo.y)
			validate(housing._model(k,true,entry),false)
			fixtures+=1
		for eye in eyes:
			var matched=sample(tray,eye)
			assert(matched>0)
			covered+=matched
		assert(sample(tray,Vector3(100.,290.,100.))==0)
		assert(sample(tray,eyes[0])>0)
		housing.free()
	print("Renderer ",DisplayServer.get_name()," registered plots ",addresses," settlements ",Places.CITIES.size()," rank/belt combinations ",styles.size()," variants ",fixtures)
	print("Rendered entries ",covered," triangle checks ",triangles," smallest cross ",smallest," clearance m ",clearance," metal vertices ",hands)
	assert(clearance>1.90 and hands>0 and covered>0)
	print("PASS gate clearances, oriented triangles, material tags, streamed blocks and camera return")
	quit()
