extends SceneTree
const Party=preload("res://atlas/road_party.gd")
const Rig=preload("res://atlas/draft_rig.gd")

class Ridge:
	extends Node3D
	func surface_y(p:Vector2)->float:
		return 82.+.073*p.x-.039*p.y+.006*sin(p.x*17.+6.*p.y)

func _initialize(): run.call_deferred()
func run():
	var road:=Ridge.new()
	root.add_child(road)
	var samples:=0
	for kind in ["马车","驴车"]:
		var party:=Party.new()
		road.add_child(party)
		party.build(kind)
		for fps:int in [15,24,60]:
			var peak:=0.
			var vertical:=0.
			var count:=0
			var gap:=0.
			for heading:float in [.33,1.51,3.45,4.76]:
				var dir:=Vector2(sin(heading),cos(heading))
				party.rotation.y=heading
				var last:=[Vector3.INF,Vector3.INF,Vector3.INF,Vector3.INF]
				for frame in 3*fps:
					var distance:=1.18*frame/fps
					var p:=Vector2(11.,-8.)+dir*distance
					party.position=Vector3(p.x,road.surface_y(p),p.y)
					party.pose(distance,true,true,"挽车")
					party._update_equid(0. if frame==0 else 1./fps,1.)
					var rig:=party.draft
					for i in 4:
						var phase:=fposmod(rig.step+float([0.,.5,.73,.23][i]),1.)
						if phase<.04 or phase>.58:
							last[i]=Vector3.INF
							continue
						var foot:=rig.to_global(rig.get_bone_global_pose(Rig.LEGS+4*i+3)*Vector3(.074,-.156,0.))
						var height:=road.surface_y(Vector2(foot.x,foot.z))
						gap=maxf(gap,absf(foot.y-height))
						if last[i].is_finite():
							var delta:Vector3=foot-last[i]
							peak=maxf(peak,Vector2(delta.x,delta.z).length())
							vertical=maxf(vertical,absf(delta.y))
							count+=1
						last[i]=foot
			print(kind," ",fps," Hz ",count," samples horizontal ",peak," vertical ",vertical," gap ",gap)
			assert(count>235 and peak<.001 and vertical<.001 and gap<.001)
			samples+=count
		party.free()
	road.free()
	print("PASS ",samples," supporting steps on rolling road, four headings, horse and donkey")
	quit()
