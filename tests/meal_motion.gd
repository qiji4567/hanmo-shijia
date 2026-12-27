extends SceneTree
const Person=preload("res://luoyang/person.gd")
const Bowl=preload("res://atlas/meal_bowl.gd")
func _initialize():call_deferred("run")

func run():
	var gap:=0.
	var samples:=0
	for i in 5:
		var actor=Person.new()
		root.add_child(actor)
		actor.build(i,19+i,false)
		var straw=false
		for surface in actor.face.mesh.get_surface_count():
			if actor.face.get_surface_override_material(surface).get_shader_parameter("mode")==10:straw=true
		assert(straw==(i==0))
		var prop=MeshInstance3D.new()
		actor.add_child(prop)
		var original=CylinderMesh.new()
		prop.mesh=original
		var t:=0.
		for job in ["eat","drink",""]:
			var high:=0.
			var chew:=0.
			var look:=0.
			actor.activity=job
			for frame in 135:
				t+=1./24.
				actor.kneel=smoothstep(0.,.85,t) if job!="" else 1.-smoothstep(0.,20.,float(frame))
				actor.pose(t,0.,0.,0.)
				high=maxf(high,actor.sip)
				chew=maxf(chew,actor.jaw)
				look=maxf(look,actor.gaze.y)
				assert(is_equal_approx(actor.skin_layer.get_shader_parameter("jaw"),actor.jaw))
				if job!="":
					Bowl.hold(prop,actor)
					assert(prop.mesh==Bowl.models[job=="drink"])
					assert(prop.global_position.distance_to((actor.palm(0)+actor.palm(1))*.5)<.042)
				if actor.sip>.99999:
					var lip=actor.to_global(actor.lip_local())
					var edge=prop.to_global(Vector3(0.,.033,-.093))
					gap=maxf(gap,lip.distance_to(edge))
					samples+=1
				if actor.kneel>.99:
					var cloth=actor.fabric
					for k in range(cloth.N*cloth.ROWS,cloth.rest.size()):
						assert(actor.skirt.to_global(cloth.rest[k]+cloth.offsets[k]).y>.009)
			if job!="":assert(high>.99 and look>.14)
			if job=="eat":assert(chew>.72)
			else:assert(chew<.01)
			Bowl.restore(prop)
			assert(prop.mesh==original)
		actor.free()
	print("contact samples ",samples," maximum rim error ",gap)
	assert(samples>135 and gap<.003)
	print("PASS five adult outfits, seated hem, grain and water, mouth and glances, standing reset")
	quit()
