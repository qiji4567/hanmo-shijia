extends SceneTree
const Person=preload("res://luoyang/person.gd")
func _initialize():run.call_deferred()
func run():
	for i in 5:
		var actor=Person.new()
		root.add_child(actor)
		actor.build(i,13*i,false)
		var lashes
		var brows
		var eye
		for j in actor.face.mesh.get_surface_count():
			var name=actor.face.mesh.surface_get_material(j).resource_name
			var m=actor.face.get_surface_override_material(j)
			if name=="eyelashes01":lashes=m
			if name.begins_with("eyebrow"):brows=m
			if name=="Eyes":eye=m
		assert(lashes!=null and brows!=null and eye!=null)
		assert(lashes.get_shader_parameter("lash_card")==true)
		assert(brows.get_shader_parameter("lash_card")==false)
		assert(eye.get_shader_parameter("lash_card")!=true)
		var closed=0
		var partial=0
		var first=0
		var width=0
		actor.activity="thread" if i%2 else "sift"
		for k in 200:
			actor.pose(k/24.,0.,0.,0.)
			var face=actor.expression
			for layer in [lashes,eye,actor.skin_layer,brows]:
				assert(layer.get_shader_parameter("expression")==face)
			if face.z>.9:closed+=1
			if face.z>.15 and face.z<.9:partial+=1
			if face.z>.1:
				first+=1
				width=maxi(width,first)
			else:first=0
		print(i," closed ",closed," partial ",partial," max frames ",width)
		assert(closed>=2 and partial>=2 and width<=6)
		actor.free()
	print("PASS five facial rigs, separate lashes, two blinks, lid timing and eye inputs")
	quit()
