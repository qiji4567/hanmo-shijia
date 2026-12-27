extends SceneTree
const Traffic=preload("res://atlas/street_greetings.gd")
func height_at(x,z):return .012*x+.02*z
func _initialize():run.call_deferred()
func run():
	var cases=0
	for rate in [24,60]:
		for speed in [Vector3(0.,0.,.92),Vector3(0.,0.,-.70),Vector3(-.81,0.,0.)]:
			var role="脚夫" if speed.z<0. else "乡人" if speed.z>0. else "行商"
			var rows=[]
			for i in 2:
				var actor=Node3D.new()
				root.add_child(actor)
				var v=Vector3(.81,0.,0.) if i==0 else speed
				rows.append({"row":[actor,null,null,null,null,"行商" if i==0 else role],"stage":"duty","lane_velocity":v,"walking":true})
			for delay in [-.68,-.10,0.,.33,1.85]:
				var nearest=INF
				var prev=[Vector3.ZERO,Vector3.ZERO]
				for frame in range(8*rate+1):
					for i in 2:
						var r=rows[i]
						var pos=r.lane_velocity*(frame/float(rate)-4.)+Vector3(0.,0.,i*delay)
						r.position=pos
						var actor=r.row[0]
						actor.position=pos+Vector3.UP*height_at(pos.x,pos.z)
						actor.rotation.y=atan2(-r.lane_velocity.x,-r.lane_velocity.z)
					Traffic.give_way(rows,self)
					for i in 2:
						var r=rows[i]
						var actor=r.row[0]
						var p=actor.position
						assert(absf((p-r.position).dot(r.lane_velocity))<.0001)
						assert(absf(p.y-height_at(p.x,p.z))<.0001)
						if frame>0:assert(p.distance_to(prev[i])*rate<1.23)
						prev[i]=p
					nearest=minf(nearest,prev[0].distance_to(prev[1]))
				assert(nearest>(1.029 if role=="脚夫" else .859))
				assert(absf(prev[0].z)<.001)
				cases+=1
			for r in rows:r.row[0].free()
	print("PASS ",cases," crossing cases, opposite lanes, load clearance, ground, continuous speed and return")
	quit()
