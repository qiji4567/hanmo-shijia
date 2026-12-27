extends SceneTree
const Wildlife=preload("res://atlas/local_wildlife.gd")
const Journal=preload("res://atlas/field_journal.gd")

func _initialize():run.call_deferred()

func run():
	var w:=Wildlife.new()
	root.add_child(w)
	w.build(190)
	w.sync_population(Journal.new().herd_for("洛阳",190,0))
	w.hour=18.12
	var dam:Dictionary=w.animals[3]
	var calf:Dictionary=w.animals[4]
	var adult:Dictionary=w.animals[6]
	var base:=Vector3(70.,0.,85.)
	var tree:=base+Vector3(6.3,0.,.14)
	w.trunks.add(tree,.32)
	adult.body.position=base+Vector3(3.65,0.,-.08)
	for hz:int in [15,24,60]:
		var dt:=1./hz
		w.history.hour=hz
		w.history.entries.clear()
		dam.body.position=base
		calf.body.position=base+Vector3(9.,0.,0.)
		for member in [calf,dam]:
			member.velocity=Vector3.ZERO
			member.quiet=0.
			member.meeting=0.
			member.regroup=0.
			member.warning=0.
			member.activity="低头啃草"
			member.body.rotation.y=0.
			member.rig.steer(Vector3.ZERO,0.)
		w.reunite_families([dam,calf])
		assert(calf.kin<0)
		w.animate_deer(calf,0.,dt,base+Vector3(4.,0.,0.))
		assert(calf.regroup>20. and calf.activity=="转身逃开")
		w.quarry=adult
		calf.quiet=1.
		dam.quiet=1.
		w.reunite_families([dam,calf])
		assert(calf.kin<0)
		w.quarry={}
		calf.quiet=0.
		w.herd_update=0.
		var bark:=INF
		var torso:=INF
		var noses:=INF
		var encounter:=-1
		var t:=0.
		for frame in 10*hz:
			t+=dt
			w.social_step(dt)
			w.clearance.sample(w.animals)
			w.animate_deer(dam,t,dt,Vector3.INF,3)
			w.animate_deer(calf,t,dt,Vector3.INF,4)
			w.settle_family(4,dt)
			if t<.58:assert(calf.kin==-1)
			if calf.kin<0:continue
			var at:Vector3=calf.body.position
			bark=minf(bark,at.distance_to(tree))
			torso=minf(torso,at.distance_to(adult.body.position))
			if calf.activity=="贴近母鹿":
				if encounter<0:encounter=frame
				var nose:Vector3=calf.body.to_global(calf.rig.muzzle_point())
				noses=minf(noses,nose.distance_to(dam.body.to_global(dam.rig.muzzle_point())))
		print(hz," Hz meeting ",encounter," tree ",bark," adult ",torso," nose ",noses)
		assert(encounter>0 and bark>.848 and torso>.65*(adult.body.scale.y+calf.body.scale.y)-.001)
		assert(noses>.018 and noses<.24)
		for key in ["鹿/3","鹿/4"]:
			assert(w.history.entries.get(key,[]).size()==1)
		w.animate_deer(calf,11.,dt,calf.body.position+Vector3.RIGHT*3.)
		assert(calf.activity=="转身逃开" and calf.meeting==0. and not calf.rig.backing)
	dam.alive=false
	w.reunite_families([calf])
	assert(calf.regroup==0. and calf.kin==-1)
	w.free()
	print("PASS dusk search, hunter priority, trunk and bystander clearance, contact, renewed threat and maternal loss")
	quit()
