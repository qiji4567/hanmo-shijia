extends "res://tests/den_meal.gd"

func run():
	for fps in [15,24,60]:
		var w:=setup(Journal.new(),"邺")
		var rig=w.wolves[0].rig
		var body:Node3D=w.wolves[0].body
		var points:PackedVector3Array=w.morsel.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var nearest:=INF
		var landing:=INF
		var tilt:=0.
		var held:=0
		var widest:=0.
		var flight:=0
		for i in 3*fps:
			w.animate(float(i)/fps,1./fps)
			var pose:=w.morsel.transform
			var head:Transform3D=body.transform*rig.get_bone_global_pose(rig.HEAD)
			var jaw:float=-rig.get_bone_pose_rotation(rig.JAW).get_euler().z
			if not w.release.is_finite() or w.drop_age==0.:
				held+=1
				assert(jaw>.18 and jaw<.20)
				assert(pose.basis.x.dot(head.basis.z.normalized())>.999)
				tilt=maxf(tilt,absf(head.basis.x.y))
				var center:=head.affine_inverse()*(pose*Vector3(0.,.035,0.))
				assert(absf(center.z)<.001 and center.y<-.085 and center.y>-.11)
			elif not pose.origin.is_equal_approx(w.DEN_TABLE):
				flight+=1
				widest=maxf(widest,jaw)
				assert(is_equal_approx(pose.origin.y,w.release.y-4.905*w.drop_age*w.drop_age))
			else:
				assert(pose.basis.y.normalized().dot(Vector3.UP)>.999)
				for point in points:landing=minf(landing,(pose*point).y)
				break
			for point in points:
				var relative:=head.affine_inverse()*(pose*point)-Vector3(.377,-.019,0.)
				var radius:=(relative/Vector3(.037,.035,.056)).length()
				nearest=minf(nearest,radius)
		print(fps," Hz, carried ",held," frames, tilt ",tilt," flight ",flight," opening ",widest," min nose radii ",nearest," landed y ",landing)
		assert(held>fps/2 and tilt>.78 and flight>0 and widest>.25)
		assert(nearest>1. and absf(landing)<.001)
		w.free()
	print("PASS mandible grip, nose clearance, gravity, level landing")
	quit()
