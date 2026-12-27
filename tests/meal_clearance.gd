extends SceneTree
const Life=preload("res://atlas/local_wildlife.gd")

func _initialize():run.call_deferred()

func run():
	for hz:int in [15,24,60]:
		var life:=Life.new()
		root.add_child(life)
		life.build(190,"洛阳")
		life.hour=17.75
		var prey:Dictionary=life.animals[3]
		life.carcass=prey
		prey.body.rotation=Vector3(0.,hz*.31,0.)
		prey.roll=1.43
		prey.alive=false
		prey.fallen_at=Vector3(-48.,0.,88.)
		prey.meat_left=1.
		prey.meal_side=1.
		life.pose_fallen_deer(prey,0.)
		var obstacles:=[]
		for i in 2:
			var p:=life.meal_point(i)
			p.y=0.
			var side:Vector3=prey.body.basis.x.normalized().cross(Vector3.UP)*(1.-2.*i)
			var tree:=p+side*.98
			obstacles.append(tree)
			life.trunks.add(tree,.37)
			life.wolves[i].body.position=tree+side*2.3
		var counts:=[0,0]
		var dt:=1./hz
		for j in range(10*hz):
			life.animate_wolves(j*dt,dt)
			for i in 2:
				var wolf:Dictionary=life.wolves[i]
				for tree:Vector3 in obstacles:assert(wolf.body.position.distance_to(tree)>.85)
				if wolf.activity!="低头分食鹿肉":continue
				assert((wolf.body.transform*wolf.rig.muzzle_point()).distance_to(life.meal_point(i))<.112)
				counts[i]+=1
		print(hz," Hz received ",counts," remaining ",prey.meat_left)
		assert(counts.min()>hz*2)
		life.free()
	print("PASS both normal feeding stations blocked, rotated flanks, trunk separation and muzzle contact")
	quit()
