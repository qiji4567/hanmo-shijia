extends SceneTree
const Eyes=preload("res://atlas/resident_eyes.gd")
const Wardrobe=preload("res://atlas/wardrobe.gd")
const Folk=preload("res://atlas/townsfolk.gd")
const Land=preload("res://atlas/district_land.gd")
func _initialize():run.call_deferred()

func run():
	var ground=Land.new()
	ground.build(190,100.)
	var town=Folk.new()
	root.add_child(town)
	town.build("洛阳",ground)
	var seeds={}
	var total=0
	var best=0.
	var longest=0.
	var youngest=INF
	var oldest=0
	var view=Camera3D.new()
	root.add_child(view)
	view.current=true
	for j in town.people.size():
		var actor=town.people[j][0]
		var profile=town.assignments[j].profile
		var head=actor.get_meta("head")
		var face=head.get_node("Face")
		var seed=face.get_meta("blink_seed")
		seeds[seed]=1
		assert(seed==Eyes.seed_for(profile))
		assert(head.position.y>=1.546 and head.position.y<1.60)
		youngest=minf(youngest,profile.age)
		oldest=maxi(oldest,profile.age)
		var peak=0.
		var opened=false
		var start=-1
		var count=0
		for i in 420:
			var t=i/24.
			var closed=Eyes.closure(t,seed)
			assert(closed>=0. and closed<=1.)
			if i%3==0:
				Eyes.present(face,t,.47)
				var eye=Wardrobe.motion_value(face,&"lid_drop")
				assert(absf(eye-closed)<.0001)
				assert(absf(Wardrobe.motion_value(face,&"pursuit"))<=1.-closed+.001)
			if closed>.1 and start<0:start=i
			peak=maxf(peak,closed)
			if closed<=.1 and start>=0:
				if start>0:
					count+=1
					longest=maxf(longest,(i-start)/24.)
				start=-1
		total+=count
		best=maxf(peak,best)
		assert(count>=3 and peak>.96)
		if j==37:
			var phases=[]
			for k in 144:
				if Eyes.closure(k/24.,seed)>.3:phases.append(k)
			print("Profile ",profile.name," closure frames at 24 Hz ",phases)
	print("Actors ",town.people.size()," clocks ",seeds.size()," ages ",youngest,"..",oldest," blinks ",total," peak ",best," duration ",longest)
	assert(longest<.256 and seeds.size()>town.people.size()*.91)
	ground.free()
	town.free()
	view.free()
	print("PASS resident-specific eye timing, synchronized lids, bounded saccades and head height")
	quit()
