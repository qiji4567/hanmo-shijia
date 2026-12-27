extends SceneTree
const Person=preload("res://luoyang/person.gd")
func _initialize():
	Person.queue_textures()
	var size=Person.requested.size()
	Person.queue_textures()
	assert(size>7 and Person.requested.size()==size)
	Person.prepare()
	for key in Person.TEXTURES:
		if Person.TEXTURES[key][1]=="":continue
		var day=Person.surfaces[false][key].get_shader_parameter("tex")
		var night=Person.surfaces[true][key].get_shader_parameter("tex")
		assert(day is Texture2D and day==night)
		assert(day.resource_path=="res://luoyang/"+Person.TEXTURES[key][1])
	Person.queue_textures()
	assert(Person.requested.is_empty())
	print("PASS ",size," unique face and clothing textures, shared day/night, no duplicate request")
	quit()
