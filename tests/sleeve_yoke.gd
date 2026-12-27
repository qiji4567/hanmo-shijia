extends SceneTree
const Wear=preload("res://atlas/wardrobe.gd")
const Body=preload("res://atlas/resident_head.gd")
const Rig=preload("res://atlas/resident_workwear.gd")
const Drape=preload("res://atlas/resident_drape.gd")
const Layers=preload("res://tests/resident_layers.gd")
const Yoke=preload("res://atlas/sleeve_yoke.gd")
func _initialize():run.call_deferred()

func run():
	var inspector=preload("res://tests/hand_surface.gd").new()
	var crossings=0
	var hips=Node3D.new()
	root.add_child(hips)
	var arms=[]
	for j in 2:
		var arm=Node3D.new()
		hips.add_child(arm)
		arm.position=Yoke.SOCKET*Vector3(j*2.-1.,1.,1.)
		Rig.attach_arm(arm,2*j-1,Color.BISQUE,false)
		arms.append(arm)
	var points=0
	var layers=0
	var high=0.
	var max_drift=0.
	var prior_error=0.
	var place=[]
	var least=INF
	var mixed=0
	for cut in 12:
		hips.set_meta("kitchen_sleeves",cut==11)
		hips.set_meta("outfit",1)
		Wear.apply(hips,arms,Wear.encode(PackedInt32Array([cut%10,3,0,1,1])),cut==10)
		Body.shape_figure(hips,arms,[],{"form":cut%5,"variant":cut%2,"age":32},"洒扫人")
		var shirt=hips.get_node("Attire")
		var cloth=Drape.fit(hips)
		cloth.awake=true
		var cut_data=Wear.cut_meshes(cut if cut<=10 else 1)
		for k in 16:
			var t=k/15.
			var bend=Vector3(-.20*sin(PI*t),-.15*t,.03*t)
			var chest=cloth.posture(bend*.41,bend*.23,bend*.36,.0022*t)[1]
			for j in 2:
				var s=2.*j-1.
				var upper=arms[j]
				upper.position=chest*(Yoke.SOCKET*Vector3(s,1.,1.))+Vector3(0.,.003,-.028)*t
				upper.rotation=Vector3(1.61*t,.10*s*t,s*(.18+t*.66))
				upper.get_meta("elbow").rotation.x=.21+t*1.21
			Wear.sync_sleeves(arms,t,true)
			for j in 2:
				var arm=arms[j]
				var rig=arm.get_node("Attire")
				var yoke=rig.get_meta("yoke")
				assert(yoke.active and rig.get_bone_count()==(4 if cut==11 else 44))
				var back=(chest*shirt.transform).affine_inverse()
				var mount=back*arm.transform
				var socket=Yoke.SOCKET*Vector3(2.*j-1.,1.,1.)
				high=maxf(high,yoke.lift)
				for mesh in rig.get_children():
					if mesh.mesh.get_aabb().end.y<.0:continue
					var input=mesh.mesh.surface_get_arrays(0)
					var coords=input[Mesh.ARRAY_VERTEX]
					var weights=input[Mesh.ARRAY_WEIGHTS]
					var deformed=Layers.deform(mesh,mount)
					var top=mesh.mesh.get_aabb().end.y
					if cut in [0,3,5,10,11] and k in [0,6,10,13,15]:
						var sector=PackedInt32Array()
						var ind=input[Mesh.ARRAY_INDEX]
						for a in range(0,ind.size(),3):
							if coords[ind[a]].y<-.195:continue
							for b in 3:sector.append(ind[a+b])
						var hits=inspector.check_folds(deformed,sector)
						if hits:print("Clash ",cut," ",j," k ",k," hits ",hits)
						crossings+=hits
					for i in coords.size():
						if coords[i].y<-.16:continue
						var p=deformed[i]
						assert(p.is_finite())
						var total=.0
						for b in 4:total+=weights[4*i+b]
						assert(absf(total-1.)<.0001)
						if weights[4*i+1]>.06 and weights[4*i+1]<.94:mixed+=1
						if coords[i].y<top-.0003:continue
						var expected=socket+coords[i]
						var distance=p.distance_to(expected)
						max_drift=maxf(distance,max_drift)
						prior_error=maxf(prior_error,(mount*coords[i]).distance_to(expected))
						# Compare the ends of all of the shoulder seams to
						# the inside of the matching upper garment.
						var r=Wear.torso_radii(p.y,cut_data.torso)
						var clearance=(1.-Vector2(p.x/r.x,p.z/r.y).length())*r.x
						if clearance<least:
							place=[cut,k,j,p,r]
							least=clearance
						points+=1
					layers+=1
		Wear.sync_sleeves(arms)
		for arm in arms:
			var rig=arm.get_node("Attire")
			var yoke=rig.get_meta("yoke")
			assert(not yoke.active and rig.get_bone_pose(yoke.cap).is_equal_approx(Transform3D.IDENTITY))
	print("Seam ",points," sleeves ",layers," mixed ",mixed," lift ",high," shoulder drift ",max_drift," unanchored ",prior_error)
	print("Minimum internal clearance ",least," at ",place)
	print("Non adjacent ",inspector.inspected," hits ",crossings)
	inspector.free()
	hips.free()
	assert(crossings==0)
	assert(high>.90 and mixed>1000 and max_drift<.004 and least>.001)
	print("PASS armhole follows clothing across all sleeve cuts, rotatable cap and far release")
	quit()
