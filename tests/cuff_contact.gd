extends SceneTree
func _initialize():call_deferred("run")
func run():
	for cut in 5:
		var body=load("res://luoyang/person.gd").new()
		root.add_child(body)
		body.build(cut,30+cut,false)
		var peak=0.
		var pressure=0.
		for k in 180:
			body.activity=["read","eat","weave"][k/60]
			body.pose(k/60.,k*.067,0.,0.)
			for sleeve in body.sleeves:
				peak=maxf(peak,sleeve.shift.length())
				pressure=maxf(pressure,sleeve.pressure)
				for layer in sleeve.materials:
					assert(layer.get_shader_parameter("sleeve_high").y>1.2)
					assert(layer.get_shader_parameter("sleeve_pressure")>=0.)
		print(cut," deflection ",peak," pressure ",pressure," contacts ",body.sleeves[0].contacts+body.sleeves[1].contacts)
		assert(peak<.056 and pressure>.04)
		body.free()
	print("PASS cuff limits, torso contact and per-material pressure")
	quit()
