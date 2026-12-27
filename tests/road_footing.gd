extends SceneTree
const Party=preload("res://atlas/road_party.gd")
class Grade:
	extends Node3D
	func surface_y(p:Vector2):return p.x*.03+p.y*.025
func _initialize():run.call_deferred()
func run():
	var road=Grade.new()
	root.add_child(road)
	var eye=Camera3D.new()
	road.add_child(eye)
	eye.current=true
	for kind in ["行人","驴车","马车"]:
		var p=Party.new()
		road.add_child(p)
		p.build(kind)
		p.set_process(false)
		var worst=0.
		var sample=0
		var prior=[Vector3.ZERO,Vector3.ZERO]
		var count=[0,0]
		var actual=0.
		var traveled=0.
		var prev_pos=Vector3.ZERO
		var prev_phase=0.
		for i in 144:
			var distance=i*1.11/24.
			var theta=distance*.128
			p.position=Vector3((1.-cos(theta))/.128,0.,sin(theta)/.128)
			p.position.y=road.surface_y(Vector2(p.position.x,p.position.z))
			p.rotation.y=theta
			# The map's distance mark moves faster than the projected path.
			p.pose(-285412.+distance*1.39,true,true,"挽车")
			eye.position=p.position+Vector3(2.,1.,2.)
			eye.look_at(p.position+Vector3.UP)
			p._process(1./24.)
			var b=p.detailed
			if i>0:
				var d=b.global_position-prev_pos
				traveled+=Vector2(d.x,d.z).length()
				actual+=fposmod(b.last_step[1]-prev_phase,2.)*.526*b.global_basis.z.length()
			prev_pos=b.global_position
			prev_phase=b.last_step[1]
			for j in 2:
				var u=b.last_step[j]
				var ankle=b.global_transform*b.rig.get_bone_global_pose(b.limbs[j]+6).origin
				if i>10 and u>.17 and u<.74 and b.support[j]:
					var q=ankle-prior[j]
					worst=maxf(worst,Vector2(q.x,q.z).length())
					sample+=1
				if ankle.y-p.position.y>.132 and prior[j].y-p.position.y<=.132:count[j]+=1
				prior[j]=ankle
		print(kind," planted ",sample," ankle drift mm ",worst*1000.," swings ",count)
		print("walked ",traveled," stride distance ",actual)
		assert(absf(actual-traveled)<.02)
		assert(sample>55 and worst<.003 and count[0]>=5 and count[1]>=5)
		p.free()
	print("PASS curved road walking and cart escorts with independent travel marks")
	quit()
