extends SceneTree
const Wildlife=preload("res://atlas/local_wildlife.gd")
const Journal=preload("res://atlas/field_journal.gd")

func _initialize():run.call_deferred()
func run():
	var j:=Journal.new()
	var w:=Wildlife.new()
	root.add_child(w)
	w.build(190)
	w.sync_population(j.herd_for("洛阳",190,60))
	assert(w.pups.size()>0)
	w.hour=13.
	w.animate(0.,0.)
	var group:Array=w.wolves+w.pups
	for member in group: assert(member.crouch==1.)
	w.hour=19.
	w.pack_fullness=.38
	var raised:={}
	for f in 312:
		var positions:=group.map(func(a):return a.body.position)
		w.animate(f/24.,1./24.)
		for i in group.size():
			var m:Dictionary=group[i]
			var delta:Vector3=m.body.position-positions[i]
			assert(absf(delta.y)<.046*m.body.scale.y)
			if m.crouch>.58:assert(Vector2(delta.x,delta.z).length()<.0001)
			if m.crouch<.01:raised[i]=true
	assert(raised.size()==group.size())
	w.pack_fullness=1.
	w.hour=13.
	for f in 330:w.animate(13.+f/24.,1./24.)
	for member in group:assert(member.crouch==1.)
	w.free()
	print("PASS pair and litter rise, planted resting paws, return and bed down")
	quit()
