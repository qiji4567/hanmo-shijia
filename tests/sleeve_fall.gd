extends SceneTree
const S=preload("res://atlas/sleeve_fall.gd")
const W=preload("res://atlas/wardrobe.gd")
const Rig=preload("res://atlas/resident_workwear.gd")
const Fingers=preload("res://atlas/resident_fingers.gd")
const Layers=preload("res://tests/resident_layers.gd")
func _initialize():run.call_deferred()
func run():
	var actor=Node3D.new()
	root.add_child(actor)
	var arms=[]
	for j in 2:
		var arm=Node3D.new()
		actor.add_child(arm)
		arm.position=Vector3((j*2.-1.)*.175,1.318,.0)
		arms.append(arm)
		Rig.attach_arm(arm,2*j-1,Color.BISQUE,false)
		Fingers.fit(arm.get_meta("wrist"),2*j-1)
	var tests=0
	var clearance=INF
	var worst=[]
	var peak=0.
	var separation=.0
	var gap=.0
	var dropped=0.
	var bend=0
	var total=0
	for cut in 11:
		W.apply(actor,arms,W.encode(PackedInt32Array([cut%10,8,6,4,1])),cut==10)
		var old=Vector3.ZERO
		for frame in 97:
			var t=frame/24.
			var raise=smoothstep(.37,.78,t)*(1.-smoothstep(2.66,3.20,t))
			for j in 2:
				var arm=arms[j]
				arm.rotation=Vector3(.58*raise,.02*(2*j-1),(.17+.23*raise)*(2*j-1))
				arm.get_meta("elbow").rotation.x=.24+.92*raise
				arm.get_meta("wrist").rotation=Vector3(.64*raise*sin(t*4.),(j*2.-1.)*(1.+.84*cos(t*3.)),.2*raise)
			var before=Time.get_ticks_usec()
			W.sync_sleeves(arms,t,true)
			if frame>0:total+=Time.get_ticks_usec()-before
			var rig=arms[0].get_node("Attire")
			var cloth=rig.get_meta("fall")
			assert(rig.get_bone_count()==44 and rig.find_bone("Armhole")==42 and cloth.binding.get_node(cloth.binding.skeleton)==rig)
			assert(cloth.active and cloth.positions.size()==50 and cloth.binding.skin==cloth.pane.skin)
			if frame>0:gap=maxf(gap,old.distance_to(cloth.current))
			old=cloth.current
			bend+=cloth.contacts
			if t>1.5 and t<2.4:
				var delta=cloth.elbow.global_basis*cloth.current
				dropped=maxf(dropped,-delta.y)
			peak=maxf(peak,cloth.swing)
			if frame%8:continue
			for mesh in [cloth.pane,cloth.binding]:
				var points=Layers.deform(mesh,cloth.elbow.transform.affine_inverse())
				var initial=mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				for k in points.size():
					if initial[k].y>W.ELBOW_Y-S.ANCHOR:continue
					var pt=points[k]
					var radius=lerpf(.046,.027,smoothstep(.25,.84,-pt.y/S.WRIST))
					var error=Vector2(pt.x,pt.z).length()-radius
					if error<clearance:
						clearance=error
						worst=[cut,frame,pt,initial[k]]
					tests+=1
			var cuff=Layers.deform(cloth.binding,Transform3D.IDENTITY)
			var outer=Layers.deform(cloth.pane,Transform3D.IDENTITY)
			var border=cloth.pane.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var base=cloth.pane.mesh.get_aabb().position.y
			for k in border.size():
				if border[k].y>base+.0003:continue
				var distance=INF
				for point in cuff:distance=minf(distance,point.distance_squared_to(outer[k]))
				separation=maxf(separation,sqrt(distance))
		W.sync_sleeves(arms)
		for arm in arms:
			var rig=arm.get_node("Attire")
			assert(not rig.get_meta("fall").active)
			assert(rig.get_bone_pose_position(41)==Vector3.ZERO)
			assert(rig.get_bone_pose_rotation(1).is_equal_approx(arm.get_meta("elbow").quaternion))
	print("Cut and travel tests ",tests," clearance ",clearance," at ",worst," trim max ",separation)
	print("Swing ",peak," mean hem drop peak ",dropped," change per frame ",gap," contacts ",bend," pair cost usec ",total/(11*96))
	assert(clearance>.0 and separation<.006 and dropped>.009 and peak<.081 and gap<.035 and bend>20)
	actor.free()
	print("PASS moving sleeve and trim, gravity, damped response, forearm bounds, rest and far release")
	quit()
