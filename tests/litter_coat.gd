extends SceneTree
const Wildlife=preload("res://atlas/local_wildlife.gd")
const Journal=preload("res://atlas/field_journal.gd")
func _initialize():run.call_deferred()
func run():
	var book:=Journal.new()
	var w:=Wildlife.new()
	root.add_child(w)
	w.build(190)
	var pop:=book.herd_for("邺",190,60)
	var original:=var_to_bytes(pop)
	w.sync_population(pop)
	var pup=w.pups[0].rig
	var other=w.pups[1].rig
	var hair=pup.guard.mesh
	var pattern=pup.coat.get_shader_parameter("wolf_family")
	var current:Vector2=pup.coat.get_shader_parameter("puppy_coat")
	assert(current.x>.9 and current.y>.9)
	assert(hair==other.guard.mesh and pup.coat!=other.coat)
	var before:=Vector2.ONE
	for day in 211:
		pup.set_litter_age(day/210.)
		var coat:Vector2=pup.coat.get_shader_parameter("puppy_coat")
		assert(coat.x<=before.x and coat.y<=before.y and coat.x>=0. and coat.y>=0.)
		assert(other.coat.get_shader_parameter("puppy_coat")==current)
		assert(pup.guard.mesh==hair and pup.coat.get_shader_parameter("wolf_family")==pattern)
		if day==91:assert(coat.x>.4 and coat.y==0.)
		before=coat
	assert(before==Vector2.ZERO)
	w.sync_population(pop)
	assert(pup.coat.get_shader_parameter("puppy_coat")==current)
	for member in [w.wolves[0],w.animals[2]]:
		member.rig.set_litter_age(.1)
		assert(member.rig.coat.get_shader_parameter("puppy_coat")==Vector2.ZERO)
	assert(original==var_to_bytes(pop))
	var restored:=Journal.new()
	assert(restored.restore(book.snapshot(),1450))
	w.sync_population(restored.deer_populations["邺"])
	assert(w.pups[0].rig.coat.get_shader_parameter("puppy_coat")==current)
	w.free()
	print("PASS 211 coat samples, earlier iris change, littermate isolation, stable guard mesh, saved age")
	quit()
