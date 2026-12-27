extends SceneTree
const Ecology=preload("res://atlas/country_ecology.gd")
const Mosaic=preload("res://tests/country_ecology.gd")

func _initialize():run.call_deferred()

func run():
	var eco:=Ecology.new()
	root.add_child(eco)
	eco.build(Mosaic.TestLand.new(),Vector2i.ZERO,190,null)
	var coarse:Array=eco.shapes.reeds.surface_get_arrays(0)
	var near:Array=eco.shapes.panicles.surface_get_arrays(0)
	var anchors:={}
	for uv:Vector2 in coarse[Mesh.ARRAY_TEX_UV2]: anchors[uv]=1
	assert(anchors.size()==11)
	var rings:={}
	var centers:PackedFloat32Array=coarse[Mesh.ARRAY_CUSTOM0]
	for i in coarse[Mesh.ARRAY_VERTEX].size():
		var tag:=centers[4*i+3]
		assert(tag==2. or tag==3.)
		if tag==3.:continue
		var joint:=Vector3(centers[i*4],centers[i*4+1],centers[i*4+2])
		if not rings.has(joint):rings[joint]={}
		rings[joint][coarse[Mesh.ARRAY_VERTEX][i]]=true
	assert(rings.size()==11*7)
	for points:Dictionary in rings.values():assert(points.size()==3)
	var heads:=0
	var awns:=0
	var leaves:=0
	var joints:={}
	var sprays:={}
	var custom:PackedFloat32Array=near[Mesh.ARRAY_CUSTOM0]
	assert(custom.size()==4*near[Mesh.ARRAY_VERTEX].size())
	for i in near[Mesh.ARRAY_VERTEX].size():
		assert(anchors.has(near[Mesh.ARRAY_TEX_UV2][i]))
		var v:float=near[Mesh.ARRAY_TEX_UV][i].y
		var point:Vector3=near[Mesh.ARRAY_VERTEX][i]
		var base:=Vector3(custom[4*i],custom[4*i+1],custom[4*i+2])
		var tag:=custom[4*i+3]
		if tag==-1.:
			assert(rings.has(base))
			joints[base]=1
			if v<.06:assert(point.distance_to(base)<.021)
			if v>.999:leaves+=1
		else:
			assert(tag<=-2. and tag> -3.)
			assert(rings.has(base) and rings.has(base+Vector3(.025,.21,.015)))
			var start:=base+Vector3(.025,.21,.015)*(-tag-2.)
			if v==4.:
				assert(point.distance_to(start)<.00001)
				sprays[start]=1
			if v>4.9:heads+=1
			elif v>4.8:awns+=1
	assert(heads==11*29 and awns==heads*2 and sprays.size()==heads)
	assert(joints.size()==44 and leaves==88)
	var count:=0
	for group in eco.reed_sites.values(): count+=group.size()
	assert(count==eco.field_plants.plants["芦苇"].size() and count>0)
	var camera:=Camera3D.new()
	eco.add_child(camera)
	camera.make_current()
	var key:Vector2i=eco.reed_sites.keys()[0]
	camera.position=eco.reed_sites[key][0].origin+Vector3.UP
	eco.present(.04,0,9.,{})
	var detail:=false
	for child in eco.grass_cells[key].get_children():
		if child.multimesh.mesh==eco.shapes.panicles:
			assert(child.multimesh.instance_count==eco.reed_sites[key].size())
			detail=true
	assert(detail)
	camera.position.y+=40.
	eco.present(.04,0,9.,{})
	assert(eco.grass_cells.is_empty())
	eco.free()
	print("PASS 11 roots, 44 joints, 88 leaves, 319 sprays, 638 awns, near mesh identity and release")
	quit()
