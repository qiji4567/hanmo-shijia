extends SceneTree
const Rig=preload("res://atlas/draft_rig.gd")
const Hair=preload("res://atlas/guard_hair.gd")

func _initialize():run.call_deferred()

func run():
	var jobs:=Rig.start_coats()
	assert(jobs.size()==2)
	Rig.finish_coats(jobs)
	assert(jobs.is_empty() and Rig.start_coats().is_empty())
	for ass in [false,true]:
		var source:Mesh=Rig.shapes[ass]
		var coat:Mesh=Hair.library[source]
		var generated:=Hair.new().grow(source,"驴" if ass else "马")
		var reference:=generated.surface_get_arrays(0)
		var actual:=coat.surface_get_arrays(0)
		assert(actual==reference)
		var t:=Time.get_ticks_usec()
		for i in 6:
			var actor:=Rig.new()
			actor.fit(ass,i*.52)
			assert(actor.guard.mesh==coat and actor.animal.mesh==source)
			assert(actor.guard.skin==actor.skin)
			actor.free()
		print("donkey ",ass," vertices ",actual[Mesh.ARRAY_VERTEX].size()," cached build x6 %.2f ms"%[(Time.get_ticks_usec()-t)*.001])
	print("PASS horse and donkey worker comb matches all original skin arrays, repeated rigs share the meshes")
	quit()
