extends SceneTree
const Rig=preload("res://atlas/draft_rig.gd")
func _initialize():run.call_deferred()

func anatomy(rig:Rig):
	var eye:=rig.points[rig.HEAD]+Vector3(.167,.012,.15 if rig.donkey else .141)
	var coat:=rig.guard.mesh.surface_get_arrays(0)
	var hair:PackedVector2Array=coat[Mesh.ARRAY_TEX_UV]
	var tags:PackedVector2Array=coat[Mesh.ARRAY_TEX_UV2]
	var hairs:=[0,0]
	for i in hair.size():
		if hair[i].x<.87 or absf(tags[i].x)<.081:continue
		var gap:=Vector2((hair[i].x-eye.x)*.69,hair[i].y-eye.y).length()
		assert(gap>.0389)
		if gap<.105:hairs[int(tags[i].x>0.)]+=1
	assert(mini(hairs[0],hairs[1])>90)
	var data:=rig.animal.mesh.surface_get_arrays(0)
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var tint:PackedColorArray=data[Mesh.ARRAY_COLOR]
	var zones:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var wings:=[0,0]
	var moved:=PackedVector3Array()
	for i in points.size():
		var p:=points[i]
		var z:=zones[i].y
		var side:=signf(p.z)
		if z>1.5 and z<2.5 and p.x>(1.105 if rig.donkey else 1.181):
			var offset:=Vector3(.52,-.76,-.44*side)*(z-2.)*3.1+Vector3(-.57,-.51,.51*side)*(2.*tint[i].a-1.)
			if offset.length()>.3:
				wings[int(p.z>0.)]+=1
				assert(data[Mesh.ARRAY_BONES][i*4]==rig.HEAD)
			p+=.0071*offset
		moved.append(p)
	assert(wings[0]==wings[1] and wings[0]>80)
	var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var flipped:=0
	for i in range(0,indices.size(),3):
		var a:=indices[i]
		var b:=indices[i+1]
		var c:=indices[i+2]
		if points[a].x<1.05:continue
		var n:=(points[b]-points[a]).cross(points[c]-points[a])
		var after:=(moved[b]-moved[a]).cross(moved[c]-moved[a])
		if n.dot(after)<0.:flipped+=1
	print("donkey ",rig.donkey," orbital vertices ",hairs," wings ",wings," inverted faces ",flipped)
	assert(flipped==0)

func run():
	for ass in [false,true]:
		var rig:=Rig.new()
		root.add_child(rig)
		rig.fit(ass,.14)
		anatomy(rig)
		for fps in [15,24,60]:
			var peaks:=[]
			for activity in ["挽车","宿歇","饮水"]:
				var moving:bool=activity=="挽车"
				rig.pull(0.,0.,moving,activity)
				var lo:=INF
				var hi:=0.
				for i in 5*fps:
					rig.pull(1./fps,1.4*i/fps if moving else 0.,moving,activity)
					assert(rig.nasal_flare==rig.coat.get_shader_parameter("nasal_flare"))
					lo=minf(lo,rig.nasal_flare)
					hi=maxf(hi,rig.nasal_flare)
				assert(hi>.0005 and hi<.0071 and lo>0. and lo<hi*.27)
				peaks.append(hi)
			assert(peaks[0]>peaks[1]*2. and peaks[1]>peaks[2])
		rig.free()
	print("PASS symmetric nasal wings, orbital roots, no face inversion at full breath, work / rest / drinking at 15 24 60 Hz")
	quit()
