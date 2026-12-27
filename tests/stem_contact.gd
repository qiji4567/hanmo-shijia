extends SceneTree
const Marks=preload("res://atlas/meadow_tracks.gd")
const Blades=preload("res://atlas/meadow_floor.gd")
func _initialize():
	var field:=Marks.new()
	var centre:=Vector3(9.875,0.,56.375)
	var pixel:=Vector2i(351,41)
	for axis in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
		field.clear()
		field.passage(centre-axis*.9)
		field.passage(centre+axis*.9)
		assert(field.image.get_pixelv(pixel).r==0.)
		field.passage(centre-axis*.3)
		field.passage(centre)
		var ink:=field.image.get_pixelv(pixel)
		assert(ink.r>.90 and Vector2(ink.b*2.-1.,ink.a*2.-1.).dot(Vector2(axis.x,axis.z))>.96)
		field.relax(.7,0)
		assert(field.image.get_pixelv(pixel).r>.5)
		field.relax(1.5,0)
		assert(field.bends.is_empty() and field.cells.is_empty())
	field.stamp(centre,.5,.4,.8)
	field.relax(3.,0)
	assert(field.cropped(centre)>.7 and field.bends.is_empty())
	field.clear()
	assert(field.cropped(centre)==0. and not field.previous.is_finite())
	var flower:=Blades.new().blossoms(531)
	var arrays:=flower.surface_get_arrays(0)
	var roots:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
	var ids:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	assert(roots.size()==arrays[Mesh.ARRAY_VERTEX].size())
	var unique:={}
	for i in range(0,ids.size(),3):
		var foot:=roots[ids[i]]
		assert(foot==roots[ids[i+1]] and foot==roots[ids[i+2]])
		unique[foot]=true
	assert(unique.size()==4)
	print("PASS directional grass in four directions, jump, regrowth, clean move to next district and common flower roots")
	quit()
