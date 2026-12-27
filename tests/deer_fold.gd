extends SceneTree
const Ecology=preload("res://atlas/country_ecology.gd")
const Mosaic=preload("res://tests/country_ecology.gd")
const Wildlife=preload("res://atlas/local_wildlife.gd")
const Journal=preload("res://atlas/field_journal.gd")

func _initialize():run.call_deferred()
func run():
	var eco:=Ecology.new()
	root.add_child(eco)
	eco.build(Mosaic.TestLand.new(),Vector2i.ZERO,190,null)
	var cam:=Camera3D.new()
	eco.add_child(cam)
	cam.make_current()
	eco.present(0.,0,13.,{},13.,false)
	var deer:Dictionary=eco.herd[0]
	var body:Node3D=deer.body
	var w:=Wildlife.new()
	root.add_child(w)
	w.build(190)
	w.sync_population(Journal.new().herd_for("洛阳",190,0))
	w.wolves.clear()
	var local:Dictionary=w.animals[0]
	var town:Node3D=local.body
	var locked:=0
	for hz:int in [15,24,60]:
		var dt:=1./hz
		for near_view in [true,false]:
			deer.rig.visible=near_view
			var at:=Vector2(body.position.x,body.position.z)
			var goal:=at+Vector2.from_angle(-body.rotation.y+1.1)*3.
			eco.advance_deer(deer,at,body.rotation.y,0.,true,0.)
			for f in range(4*hz+1):
				var hour:=11.5+3.25*f/(4.*hz)
				var rest:=Wildlife.bedding(hour,0.)
				var yaw:=body.rotation.y
				var here:=Vector2(body.position.x,body.position.z)
				var next:=eco.advance_deer(deer,goal,yaw+1.1,dt,false,rest)
				body.position=Vector3(next.x,-.51*rest,next.y)
				w.hour=hour-.25*sin(local.phase)
				var prev:=town.transform
				w.animate_deer(local,f*dt,dt,Vector3.INF)
				if rest>=.32:
					assert(absf(angle_difference(body.rotation.y,yaw))<.00001 and here.distance_to(next)<.00001)
					assert(absf(angle_difference(town.rotation.y,prev.basis.get_euler().y))<.00001)
					assert(Vector2(town.position.x-prev.origin.x,town.position.z-prev.origin.z).length()<.00001)
					locked+=1
			assert(deer.pace>0.)
	w.free()
	eco.free()
	print("PASS ",locked," kneeling steps held through noon in country near/far and district, 15/24/60 Hz")
	quit()
