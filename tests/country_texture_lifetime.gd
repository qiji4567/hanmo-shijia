extends SceneTree
const Person=preload("res://luoyang/person.gd")
const Campaign=preload("res://atlas/atlas.tscn")

func _initialize():run.call_deferred()

func run():
	# Headless sessions normally skip loading visuals. Exercise the GPU
	# startup route explicitly, without having a street consume the results.
	var campaign=Campaign.instantiate()
	root.add_child(campaign)
	campaign.set_process(false)
	Person.queue_textures()
	var expected:={}
	for info in Person.TEXTURES.values():
		if info[1]!="":expected["res://luoyang/"+info[1]]=true
	assert(not expected.is_empty() and Person.requested==expected)
	Person.queue_textures()
	assert(Person.requested==expected)
	campaign.free()
	assert(Person.requested.is_empty() and Person.meshes.is_empty())
	assert(Person.take_queued_textures().is_empty())
	# Opening a new play session and entering a town must still build both
	# day and lantern materials, and every map must resolve to a texture.
	Person.queue_textures()
	assert(Person.requested==expected)
	Person.prepare()
	assert(Person.requested.is_empty() and not Person.meshes.is_empty())
	for lit in [true,false]:
		for key in Person.TEXTURES:
			if Person.TEXTURES[key][1]=="":continue
			var tex=Person.surfaces[lit][key].get_shader_parameter("tex")
			assert(tex is Texture2D and tex.resource_path=="res://luoyang/"+Person.TEXTURES[key][1])
	Person.queue_textures()
	assert(Person.requested.is_empty())
	print("PASS ",expected.size()," campaign texture requests drained without a street, reentry, daytime and lantern textures")
	quit()
