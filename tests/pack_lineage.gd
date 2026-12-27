extends SceneTree
const Wildlife=preload("res://atlas/local_wildlife.gd")
const Journal=preload("res://atlas/field_journal.gd")
const Coat=preload("res://atlas/coat_lineage.gd")

func _initialize():run.call_deferred()
func run():
	var j:=Journal.new()
	var regions:={}
	for town in ["辽东","武威","邺","竹里村","南海"]:
		var w:=Wildlife.new()
		root.add_child(w)
		w.build(190)
		var pop:=j.herd_for(town,190,60)
		var before:=var_to_bytes(pop)
		w.sync_population(pop)
		var line=w.lineage
		var a:=w.wolves[0].rig.coat as ShaderMaterial
		var b:=w.wolves[1].rig.coat as ShaderMaterial
		assert(a.get_shader_parameter("wolf_family")!=b.get_shader_parameter("wolf_family"))
		regions[line.region]=a.get_shader_parameter("pelt_tone")
		var first:Array=line.pack_pair(0,0)
		var second:Array=line.pack_pair(1,0)
		assert(first==line.pack_pair(0,12) and second==line.pack_pair(1,12))
		var changed:=false
		for i in 4:
			var pair:Array=line.pack_pair(i+2,0)
			assert(pair[0] in first and pair[1] in second)
			if pair!=line.pack_pair(i+2,1):changed=true
			if i<w.pups.size():
				assert(w.pups[i].rig.coat.get_shader_parameter("wolf_family").is_equal_approx(pair[0].lerp(pair[1],.5)))
		assert(changed and var_to_bytes(pop)==before)
		var restored:=Journal.new()
		assert(restored.restore(j.snapshot(),1450))
		var copy:=Coat.new()
		copy.refresh(restored.deer_populations[town])
		for i in 6:assert(copy.pack_pair(i,0)==line.pack_pair(i,0))
		w.free()
	assert(regions.size()==5)
	print("PASS five habitat coats, two parents, inherited wolf markings, yearly litters, restore and unchanged population")
	quit()
