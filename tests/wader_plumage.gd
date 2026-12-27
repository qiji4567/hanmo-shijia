extends SceneTree
const Wader=preload("res://atlas/wader_rig.gd")
func _initialize():run.call_deferred()
func run():
	var bird:=Wader.new()
	root.add_child(bird)
	bird.build(.2)
	var data:=bird.geometry.surface_get_arrays(0)
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var zones:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var fan_weights:=[0.,0.,0.,0.,0.,0.]
	var count:=[0,0,0,0,0]
	var sides:=[0,0,0]
	for i in uv.size():
		var z:=roundi(zones[i].y)
		assert(z>=0 and z<count.size())
		count[z]+=1
		if z==2:
			sides[roundi(uv[i].x)+1]+=1
			assert(uv[i].y>=0. and uv[i].y<=1.)
		else:
			var point:Vector3=data[Mesh.ARRAY_VERTEX][i]
			assert(Vector3(uv[i].x,uv[i].y,zones[i].x).is_equal_approx(point))
		var weight:=0.
		for k in 4:
			assert(data[Mesh.ARRAY_BONES][i*4+k]<bird.get_bone_count())
			var joint:int=data[Mesh.ARRAY_BONES][i*4+k]
			var w:float=data[Mesh.ARRAY_WEIGHTS][i*4+k]
			if Wader.FAN_L<=joint and joint<Wader.GRIP_L and w>0.:
				assert(z==2 and absf(zones[i].x)>.393)
				assert((joint<Wader.FAN_R)==(zones[i].x<0.))
				fan_weights[joint-Wader.FAN_L]+=w
			weight+=w
		assert(absf(weight-1.)<.0001)
	for v in sides:assert(v>400)
	for n in count:assert(n>20)
	print("zones ",count," vanes and shaft ",sides)
	for i in 3:
		assert(fan_weights[i]>5. and absf(fan_weights[i]-fan_weights[i+3])<.02)
	for hz in [15,24,60]:
		var peak:=0.
		for frame in 2*hz:
			bird.pose(float(frame)/hz,1./hz,1.,false,false,1.)
			for i in 3:
				var a:=bird.get_bone_pose_rotation(Wader.FAN_L+i)
				var b:=bird.get_bone_pose_rotation(Wader.FAN_R+i)
				assert(absf(a.x+b.x)<.00001 and absf(a.y+b.y)<.00001)
				peak=maxf(peak,a.angle_to(bird.get_bone_pose_rotation(Wader.FAN_L)))
		assert(peak>.15 and peak<.55)
		print(hz," Hz angular separation ",peak)
	bird.pose(0.,0.,0.,false,false)
	for i in 6:assert(bird.get_bone_pose_rotation(Wader.FAN_L+i).is_equal_approx(Quaternion.IDENTITY))
	print("outer weights ",fan_weights)
	bird.free()
	print("PASS five plumage regions, shaft, vanes, rest coordinates and skin bindings")
	quit()
