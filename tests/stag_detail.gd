extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")
const Deer=preload("res://atlas/country_cervids.gd")

func _initialize():run.call_deferred()

func run():
	var counts:=[]
	for kind:int in [Deer.SIKA,Deer.RED,Deer.RED]:
		var body:=Node3D.new()
		root.add_child(body)
		var rig:=Rig.new()
		body.add_child(rig)
		var male:=counts.size()!=2
		rig.build(false,male,.6,false,kind)
		var shell:=rig.animal.mesh.surface_get_arrays(0)
		var uv:PackedVector2Array=shell[Mesh.ARRAY_TEX_UV]
		var uv2:PackedVector2Array=shell[Mesh.ARRAY_TEX_UV2]
		var n:=0
		for j in uv.size():
			if absf(uv2[j].y-1.25)>.001:continue
			assert(absf(Vector2(uv[j].y,uv2[j].x).length()-.052)<.0001)
			if n%12!=0:assert(uv[j].x==uv[j-1].x)
			elif n%(12*20)!=0:assert(uv[j].x>uv[j-1].x)
			n+=1
		assert(n==4*12*20)
		var data:=rig.guard.mesh.surface_get_arrays(0)
		var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var colors:PackedColorArray=data[Mesh.ARRAY_COLOR]
		var i:=0
		var hairs:=0
		var long_hairs:=0
		while i<points.size():
			var p:=points[i].lerp(points[i+1],.5)
			if p.x>.36 and p.x<.59 and p.y>.97 and p.y<1.26:
				hairs+=1
				if p.distance_to(points[i+2])>.031:long_hairs+=1
			i+=5 if i+3<points.size() and colors[i+3].a>.1 else 3
		counts.append(hairs)
		print("kind ",kind," male ",male," collar ",hairs," long ",long_hairs)
		if kind==Deer.RED and male:assert(long_hairs>160)
		else:assert(long_hairs==0)
		body.free()
	assert(counts[1]>1.8*counts[0] and counts[1]>1.8*counts[2])
	print("PASS limb rings, joint direction and male red deer mane distribution")
	quit()
