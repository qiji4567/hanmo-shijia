extends SceneTree
const Fields=preload("res://atlas/disaster_scenery.gd")
func height(x:float,z:float)->float:
	return Fields.bank_lift(Vector2(x,z),Vector2.ZERO)
func _initialize():call_deferred("run")
func run():
	for rural in [false,true]:
		var parent=Node3D.new()
		root.add_child(parent)
		var actor=load("res://luoyang/person.gd").new()
		parent.add_child(actor)
		var tool=Node3D.new()
		parent.add_child(tool)
		actor.build(0,13,false)
		actor.activity="carry_hoe"
		actor.uneven_ground=true
		actor.ground_height=height
		var raised:=0
		var worst:=INF
		var drift:=0.
		var angle:=0.
		var prev:=Vector3.ZERO
		for frame in 230:
			var z=6.+frame*1.34/60.
			parent.position=Vector3(1.,height(1.,z),z)
			actor.follow(frame/60.,parent.position,0.,Vector2.ZERO,true)
			actor.carry_hoe(tool,rural)
			if frame<30:continue
			var grip=Vector3(0.,-.49,-.34) if rural else Vector3(0.,0.,-.20)
			drift=maxf(drift,tool.to_global(grip).distance_to(actor.palm(0)))
			worst=minf(worst,actor.carry_gap)
			if actor.carry_adjust>.001:raised+=1
			if frame>30:angle=maxf(angle,prev.angle_to(tool.global_basis.z))
			prev=tool.global_basis.z
		print("Country ",rural," raised ",raised," minimum gap ",worst," maximum grip drift ",drift," largest step ",angle)
		assert(raised>=1 and worst>.144 and drift<.001 and angle<.14)
		parent.free()
	print("PASS both hoe offsets, six blade probes, clearance, grip and rotation")
	quit()
