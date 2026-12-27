extends SceneTree
const Ecology=preload("res://atlas/country_ecology.gd")
const Mosaic=preload("res://tests/country_ecology.gd")
func _initialize():run.call_deferred()
func run():
	var eco:=Ecology.new()
	root.add_child(eco)
	eco.build(Mosaic.TestLand.new(),Vector2i.ZERO,190,null)
	var eye:=Camera3D.new()
	eco.add_child(eye)
	eye.position=Vector3(5.,3.,5.)
	eye.make_current()
	eco.present(.04,1,10.,{})
	var patch:Node3D=eco.grass_cells[Vector2i.ZERO]
	var gpu:=DisplayServer.get_name()!="headless"
	for k in 120:
		var band:=Ecology.fade_band(Vector3(k,0.,2.),Vector2(19.,31.))
		assert(band.g*64.<33. and band.r*64.>17. and band.b==.5)
	var counts:={}
	var bands:={}
	var distinct:={}
	for node:MultiMeshInstance3D in patch.get_children():
		var mesh:=node.multimesh
		if mesh.mesh==eco.shapes.panicles:continue
		assert(mesh.use_colors and mesh.use_custom_data)
		assert(mesh.instance_count>0)
		# Dummy rendering has no instance buffers. Validate actual GPU
		# readback in a separate run with the compatibility renderer.
		if not gpu:continue
		for i in mesh.instance_count:
			var at:=mesh.get_instance_transform(i).origin
			var band:=mesh.get_instance_custom_data(i)
			assert(mesh.get_instance_color(i)==Color.WHITE)
			assert(band.g>band.r and band.g*64.<33.)
			if mesh.mesh in [eco.shapes.blossom,eco.shapes.middle_blossom]:
				assert(patch.get_node("Blossoms").multimesh.buffer==patch.get_node("MiddleBlossoms").multimesh.buffer)
				continue
			if bands.has(at):assert(bands[at]==band)
			bands[at]=band
			counts[at]=int(counts.get(at,0))+1
			distinct[band.r]=true
	if gpu:
		assert(distinct.size()>8)
		assert(counts.values().count(2)>100)
	eco.free()
	print("PASS streaming edge falloff, GPU colour and paired mesh readback = ",gpu)
	quit()
