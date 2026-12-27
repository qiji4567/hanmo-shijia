extends SceneTree
const Draft=preload("res://atlas/draft_rig.gd")

func _initialize():run.call_deferred()
func run():
	for ass in [false,true]:
		var rig:=Draft.new()
		root.add_child(rig)
		rig.fit(ass,.38)
		var data:=rig.animal.mesh.surface_get_arrays(0)
		var rest:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var tag:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
		var uvs:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
		var weights:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
		var ids:PackedInt32Array=data[Mesh.ARRAY_BONES]
		var strands:=0
		var bent:=0
		var multi:=0
		var depth:=0.
		for start in tag.size():
			if tag[start].y>-.5 or uvs[start]!=Vector2.ZERO:continue
			var links:=0
			var total:=0.
			for b in 4:
				var w:=weights[4*start+b]
				if w>.001:links+=1
				total+=w
				for j in 12:
					assert(ids[(start+j)*4+b]==b+1 and weights[(start+j)*4+b]==w)
			assert(absf(total-1.)<.0001)
			if links>2:multi+=1
			var base:=(rest[start]+rest[start+1])*.5
			var tip:=(rest[start+10]+rest[start+11])*.5
			var mid:=(rest[start+6]+rest[start+7])*.5
			if mid.distance_to(base.lerp(tip,.6))>.006:bent+=1
			assert(rest[start+10].distance_to(rest[start+11])<.0003)
			depth+=tip.y-base.y
			strands+=1
		depth/=maxi(1,strands)
		print("donkey ",ass," locks ",strands," curved ",bent," cross-joint ",multi," mean tip height ",depth)
		assert(strands>270 and bent>strands*.8 and multi>35)
		assert(depth>.072 if ass else depth<-.078)
		rig.pull(0.,0.,false,"宿歇")
		assert(rig.mane_lag==Vector2.ZERO)
		var peak:=0.
		for i in 70:
			rig.pull(1./24.,0.,false,"饮水")
			peak=maxf(peak,rig.mane_lag.length())
			assert(rig.mane_lag.is_equal_approx(rig.coat.get_shader_parameter("mane_lag")))
		assert(peak>.07 and peak<.171 and rig.mane_lag.length()<.02)
		rig.pull(1./24.,9.,true,"挽车")
		assert(rig.mane_lag==Vector2.ZERO)
		rig.free()
	print("PASS tapered crest, shared skin weights, opposing mane growth, delayed tips, route reset")
	quit()
