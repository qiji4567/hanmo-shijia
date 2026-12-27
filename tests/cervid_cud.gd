extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")
const Ecology=preload("res://atlas/country_ecology.gd")
const Fauna=preload("res://atlas/country_fauna.gd")
const Mosaic=preload("res://tests/country_ecology.gd")
func _initialize():run.call_deferred()

func run():
	var body:=Node3D.new()
	root.add_child(body)
	for breed in 4:
		var rig:=Rig.new()
		body.add_child(rig)
		rig.build(breed==3,false,.0,false,breed%3)
		for young in [false,true]:
			rig.set_appearance(false,young)
			var peak:=0.
			var pause:=0
			var left:=0.
			var right:=0.
			var previous:=Quaternion.IDENTITY
			for i in range(16*24):
				rig.pose(i/24.,1./24.,0.,1.,0.)
				var jaw:=rig.get_bone_pose_rotation(rig.JAW)
				if i>0:assert(jaw.angle_to(previous)<.045)
				previous=jaw
				assert(rig.grinding*rig.swallow==0.)
				peak=maxf(peak,rig.swallow)
				if absf(jaw.z)<.0001:pause+=1
				left=minf(left,jaw.get_euler().y)
				right=maxf(right,jaw.get_euler().y)
			print(breed," juvenile ",young," lateral ",left," to ",right," swallow ",peak," pause ",pause)
			if breed==3:assert(peak==0. and left==0. and right==0.)
			else:assert(peak>.98 and pause>=20 and left<-.055 and right>.055)
			for pose in [[0.,0.,true],[0.,1.,false],[2.,0.,false]]:
				rig.pose(2.,0.,pose[0],.7 if pose[0]>0. else 1.,0.,pose[1],pose[2])
				assert(rig.grinding==0. and rig.swallow==0.)
				assert(rig.get_bone_pose_rotation(rig.JAW).y==0.)
		rig.free()
	body.free()
	var eco:=Ecology.new()
	root.add_child(eco)
	eco.fauna=Fauna.new()
	eco.build(Mosaic.TestLand.new(),Vector2i.ZERO,190,null)
	eco.present(0.,0,10.,{},10.,false)
	for rate in [1./3600.,1./20.,.5]:
		var before:=eco.pose_time
		var start:=eco.last_world_hour
		for i in 24:eco.present(1./24.,0,10.,{},start+rate*(i+1)/24.,false)
		assert(is_equal_approx(eco.pose_time-before,1.))
		assert(is_equal_approx(eco.elapsed,(start+rate)*20.))
		print(rate," world hours per second, pose delta ",eco.pose_time-before)
	var frozen:=eco.pose_time
	eco.present(.1,0,10.,{},eco.last_world_hour,false)
	assert(eco.pose_time==frozen)
	eco.present(.1,0,12.,{},12.,false)
	assert(eco.pose_time==240.)
	eco.free()
	print("PASS left/right cud, swallow, interruptions, wolves, three clock rates, pause and skip")
	quit()
