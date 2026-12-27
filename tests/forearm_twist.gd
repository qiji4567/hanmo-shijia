extends SceneTree
const Fingers=preload("res://atlas/resident_fingers.gd")
const Workwear=preload("res://atlas/resident_workwear.gd")
const W=preload("res://atlas/wardrobe.gd")
const Layers=preload("res://tests/resident_layers.gd")
const Twist=preload("res://atlas/forearm_twist.gd")
func _initialize():run.call_deferred()

func run():
	var samples=0
	var mixed=0
	var seam=0.
	var max_jump=0.
	var digits={}
	var narrow=INF
	var natural=0.
	for side in [-1,1]:
		var arm=Node3D.new()
		root.add_child(arm)
		Workwear.attach_arm(arm,side,Color("#bc886a"),side==-1)
		var elbow=arm.get_meta("elbow")
		var wrist=arm.get_meta("wrist")
		var rig=Fingers.fit(wrist,side)
		var radius=elbow.get_meta("wrist_twist")
		var forearm=elbow.get_node("Forearm")
		assert(forearm.skin.get_bind_count()==8 and forearm.get_node(forearm.skeleton)==radius)
		assert(rig.hand.material_override==forearm.material_override)
		assert(forearm.material_override.get_shader_parameter("floured")== (side==-1))
		var data=forearm.mesh.surface_get_arrays(0)
		var h=rig.hand.mesh.surface_get_arrays(0)
		var b=data[Mesh.ARRAY_VERTEX]
		var distal=[]
		var row=[]
		for uv in h[Mesh.ARRAY_TEX_UV]:
			if uv.x>=2.:digits[floori(uv.x)]=true
		for i in b.size():
			var p=b[i]
			if p.y<-.221:distal.append(i)
			if absf(p.y+Twist.REACH*.63)<.0001:row.append(i)
			var weight=data[Mesh.ARRAY_WEIGHTS][4*i+1]
			if weight>.02 and weight<.98:mixed+=1
		var old=Vector3.INF
		for k in 112:
			var t=k/111.
			wrist.basis=Basis(Vector3.RIGHT,.83*sin(t*TAU))*Basis(Vector3.UP,side*lerpf(-2.67,3.38,t))
			W.sync_sleeves([arm])
			var actual=Layers.deform(forearm,Transform3D.IDENTITY)
			for i in distal:
				var target=wrist.transform*(b[i]-wrist.position)
				seam=maxf(seam,target.distance_to(actual[i]))
				samples+=1
			var p=actual[row[0]]
			var peak=0.
			for idx in row:peak=maxf(peak,actual[idx].distance_to(p))
			narrow=minf(narrow,peak)
			if old.is_finite():max_jump=maxf(max_jump,old.distance_to(p))
			old=p
			natural=maxf(natural,radius.get_bone_pose_rotation(3).get_angle())
		arm.free()
	print("Mixed ",mixed," seam samples ",samples," gap ",seam," narrowest ",narrow," jump ",max_jump," twist ",natural," nail strips ",digits.keys())
	assert(samples>6000 and mixed>200 and digits.size()==5)
	assert(narrow>.05 and max_jump<.004 and natural>.62 and seam<.00001)
	print("PASS forearm pronation, volume, fixed seam, five digit UV strips, bare and floured material")
	quit()
