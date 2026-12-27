extends SceneTree
const Catalog=preload("res://atlas/settlement_catalog.gd")
const Wildlife=preload("res://atlas/local_wildlife.gd")
const Journal=preload("res://atlas/field_journal.gd")
const Kind=preload("res://atlas/country_cervids.gd")
func _initialize():run.call_deferred()

func run():
	var counts:=[0,0,0]
	var roe:=["辽东","阳乐","高句骊"]
	var red:=["武威","敦煌","允吾","觻得","禄福","揟次","勇士","鹯阴"]
	for city in Catalog.CITIES:
		var kind:=Kind.settlement(city[0])
		assert(kind==Kind.at(city[2],"plain",city[1]))
		assert(kind==(Kind.ROE if city[0] in roe else (Kind.RED if city[0] in red else Kind.SIKA)))
		counts[kind]+=1
	print(Catalog.CITIES.size()," settlements ",counts)
	assert(counts==[146,3,8])
	var j:=Journal.new()
	for town in ["辽东","武威","洛阳"]:
		var kind:=Kind.settlement(town)
		var pop:=j.herd_for(town,190,0)
		var w:=Wildlife.new()
		root.add_child(w)
		w.build(419,town)
		w.sync_population(pop)
		var parent:Dictionary=w.animals[0]
		var calf:Dictionary=w.animals[2]
		var first:=Kind.tracking_name(parent,0)
		var adult_skin:Mesh=parent.rig.animal.mesh
		assert(not w.is_young(parent) and w.is_young(calf))
		assert(Kind.LABEL[kind] in first and "幼年" in Kind.tracking_name(calf,2))
		assert(w.endurance(parent)>w.endurance(calf))
		if kind==Kind.ROE:
			assert(parent.body.scale.y<.8 and parent.rig.last_style==1)
		var tint:Vector3=parent.rig.coat.get_shader_parameter("pelt_tone")
		for day in [60,360,760]:
			pop=j.herd_for(town,190,day)
			var before:=var_to_bytes(pop)
			w.sync_population(pop)
			assert(var_to_bytes(pop)==before)
			for a in pop.animals:
				if not a.alive:continue
				var actor:Dictionary=w.animals[a.id]
				assert(actor.rig.cervid==kind)
				assert(w.is_young(actor)==(w.Population.stage(pop,a)=="幼年"))
				assert(is_equal_approx(actor.body.scale.y,w.Population.size_factor(pop,a)*Kind.SCALE[kind]))
				if kind!=Kind.SIKA:assert((actor.rig.coat.get_shader_parameter("spots")>0.)==w.is_young(actor))
		assert(pop.animals.size()>18)
		var copy:=Journal.new()
		assert(copy.restore(j.snapshot(),24*760+10))
		var replay:=Wildlife.new()
		root.add_child(replay)
		replay.build(419,town)
		replay.sync_population(copy.herd_for(town,190,760))
		var restored:Dictionary=replay.animals[0]
		assert(Kind.tracking_name(restored,0)==first)
		assert(restored.rig.animal.mesh==adult_skin and restored.rig.coat.get_shader_parameter("pelt_tone")==tint)
		print(town," ",first," ",pop.animals.size()," registered")
		w.free()
		replay.free()
	print("PASS 157 settlements, age-correct roe, 760 days of regional skins, lineage and reload")
	quit()
