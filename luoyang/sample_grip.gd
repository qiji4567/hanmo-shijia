extends RefCounted
## Work in the object's axes. The fruit and pot use ellipsoids, the
## horizontal scroll uses a cylindrical cross-section along local X.
static func distance_to_axis(p:Vector3,q:Vector3,radii:Vector3)->float:
	var a=p/radii
	var d=(q-p)/radii
	return (a+d*clampf(-a.dot(d)/maxf(.000001,d.length_squared()),0.,1.)).length()

static func curl(rig,wrist:Transform3D,kind:int,blend:float):
	var shape:Vector3=[Vector3(.063,.053,.063),Vector3(.068,.069,.068),Vector3(10.,.054,.054)][kind]
	for digit in 5:
		var b=rig.digit_base(1,digit)
		var length:float=rig.FINGER_LENGTH[digit]
		var start=wrist*rig.knuckle(digit,1)
		var thumb=digit==4
		var radii=shape+Vector3.ONE*(.011 if thumb else .009)
		var base_open=Quaternion.from_euler(Vector3((1.5-digit)*.052,0.,0.))
		var tip_open=Quaternion.IDENTITY
		var base_fold=Quaternion(Vector3.BACK,-.94)
		var tip_fold=Quaternion(Vector3.BACK,-1.38)
		if thumb:
			base_open=Quaternion(Vector3.DOWN,Vector3(-.08,.48,.88).normalized())
			base_fold=Quaternion(Vector3.DOWN,Vector3(-.95,-.29,.13).normalized())
			tip_fold=Quaternion(Vector3.RIGHT,1.17)
		var lo=0.
		var hi=1.
		# Limit the complete finger, not just the proximal link. Even a
		# straight distal link can hit the surface past the first tangent.
		for step in 9:
			var t=(hi+lo)*.5
			var first=base_open.slerp(base_fold,t)
			var last=tip_open.slerp(tip_fold,t)
			var joint=start+wrist.basis*(first*(Vector3.DOWN*length*.52))
			var end=joint+wrist.basis*(first*last*(Vector3.DOWN*length*.48))
			if minf(distance_to_axis(start,joint,radii),distance_to_axis(joint,end,radii))<1.:hi=t
			else:lo=t
		rig.set_bone_pose_rotation(b,rig.get_bone_pose_rotation(b).slerp(base_open.slerp(base_fold,lo),blend))
		rig.set_bone_pose_rotation(b+1,rig.get_bone_pose_rotation(b+1).slerp(tip_open.slerp(tip_fold,lo),blend))
