extends "res://tests/pup_bites.gd"

# Body segments include the pelvis, chest and base of the neck. During
# the bite the head folds back, so test only once the litter steps away.
func space(a:Node3D,b:Node3D)->float:
	var x:=a.basis.x
	var y:=b.basis.x
	var edge:=Geometry3D.get_closest_points_between_segments(
		a.position-.47*x,a.position+.63*x,b.position-.47*y,b.position+.63*y)
	return edge[0].distance_to(edge[1])-.176*(x.length()+y.length())

func run():
	for town in ["竹里村","邺"]:
		for fps:int in [15,24,60]:
			var w:=setup(Journal.new(),town)
			var dt:float=1./fps
			var finished:=-1
			var gap:=INF
			var faces:=INF
			var backed:={}
			var play:={}
			var prior:={}
			var debit:=w.pack_fullness
			for f in 16*fps:
				w.animate(f*dt,dt)
				if w.step_away>=0. and finished<0:finished=f
				if finished<0:continue
				var after:float=(f-finished)*dt
				for i in w.pups.size():
					var pup:Dictionary=w.pups[i]
					var node:Node3D=pup.body
					if pup.rig.backing:
						var delta:Vector3=node.position-prior[i]
						assert(delta.dot(node.basis.x)<.00001)
						if delta.length()>.001 and not backed.has(i):backed[i]=f-finished
					prior[i]=node.position
					if after>2. and pup.activity=="在窝口追逐嬉闹":play[i]=true
					if after<=.6:
						for j in i:
							faces=minf(faces,head_gap(pup,w.pups[j]))
					if after>=.21:
						for j in i:
							gap=minf(gap,space(node,w.pups[j].body))
				if after>=2.5:break
			print(town," fps ",fps," exit ",finished," head ",faces," gap ",gap," backed ",backed," play ",play.size())
			assert(is_finite(gap) and gap>.08 and faces>=0.)
			assert(backed.values().max()>backed.values().min())
			assert(finished>0 and backed.size()==w.pups.size() and play.size()==backed.size())
			assert(is_equal_approx(w.pack_fullness,debit-.034*w.pups.size()))
			w.free()
	print("PASS backstep, pivot clearance, return to play and one charge")
	quit()
