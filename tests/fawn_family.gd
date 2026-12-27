extends SceneTree
const Animals=preload("res://atlas/local_wildlife.gd")
const Journal=preload("res://atlas/field_journal.gd")

func _initialize(): run.call_deferred()

func run():
	var journal:=Journal.new()
	var pop:=journal.herd_for("洛阳",190,0)
	var animals:=Animals.new()
	root.add_child(animals)
	animals.build(419)
	animals.sync_population(pop)
	animals.bind_life_history(journal.town_history("洛阳"))
	animals.hour=10.
	animals.history.hour=10
	var dam:Dictionary=animals.animals[1]
	var calf:Dictionary=animals.animals[2]
	assert(calf.mother==1 and calf.rig.animal.mesh!=dam.rig.animal.mesh)
	assert(calf.rig.animal.mesh.get_aabb().end.x<dam.rig.animal.mesh.get_aabb().end.x-.045)
	var first:float=dam.body.position.distance_to(calf.body.position)
	var nearest:=INF
	var together:=false
	for i in 119:
		animals.animate(i/24.,1./24.)
		var gap:float=dam.body.position.distance_to(calf.body.position)
		var snout:Vector3=dam.body.transform*dam.rig.muzzle_point()
		var nose:Vector3=calf.body.transform*calf.rig.muzzle_point()
		nearest=minf(nearest,snout.distance_to(nose))
		if i%24==0: print(i," ",dam.activity," ",calf.activity," gap ",gap," noses ",nose-snout)
		assert(gap>1.24)
		if dam.activity=="低头嗅幼鹿" and calf.activity=="贴近母鹿": together=true
	print("Nose distance ",nearest)
	assert(nearest>.038 and nearest<.22)
	assert(together and first>dam.body.position.distance_to(calf.body.position))
	assert(journal.town_history("洛阳").has("鹿/2"))
	animals.animate(5.,.1,dam.body.position+Vector3.LEFT*3.)
	assert(calf.activity=="转身逃开" and dam.activity=="转身逃开")
	assert(animals.Population.kill(pop,1,0,"病亡"))
	animals.sync_population(pop)
	for i in 64: animals.animate(5.+i/24.,1./24.)
	assert(calf.kin==-1 and calf.activity not in ["小跑寻母","贴近母鹿"])
	assert(animals.Population.valid(pop))
	animals.free()
	print("PASS age-specific mesh, family recognition, meeting, journal, alarm interruption and maternal loss")
	quit()
