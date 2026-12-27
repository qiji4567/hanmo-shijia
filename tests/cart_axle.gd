extends SceneTree
const Party=preload("res://atlas/road_party.gd")
const Gear=preload("res://atlas/cart_running_gear.gd")
class Surface:
	extends Node3D
	func surface_y(p:Vector2):return .03*p.x+.043*p.y+.087*sin(p.y*.8)
func _initialize():run.call_deferred()
func run():
	var road=Surface.new()
	root.add_child(road)
	for kind in ["马车","驴车"]:
		var actor=Party.new()
		road.add_child(actor)
		actor.build(kind)
		actor.set_process(false)
		var gear=actor.carriage
		var peak=0.
		var last=[Vector3.ZERO,Vector3.ZERO]
		var previous=[0.,0.]
		var actual=[0.,0.]
		var rolls=[0.,0.]
		for i in 168:
			var dist=minf(144.,i)*1.42/24.
			var angle=dist*.18
			actor.rotation.y=angle
			var p=Vector2(1.-cos(angle),sin(angle))/.18
			actor.position=Vector3(p.x,road.surface_y(p),p.y)
			actor.pose(-350100.+dist*1.6,i<=144,true)
			actor._update_equid(1./24.,1.)
			assert(gear.to_global(Gear.YOKE).distance_to(gear.get_parent().to_global(Gear.YOKE))<.0001)
			for j in 2:
				var wheel=actor.wheels[j]
				var centre=wheel.global_position
				var radius=Gear.RADIUS*wheel.global_basis.x.length()
				var gap=centre.y-road.surface_y(Vector2(centre.x,centre.z))-radius
				peak=maxf(peak,absf(gap))
				if i>0:
					var arc=angle_difference(previous[j],wheel.rotation.x)*radius
					if i>144:assert(absf(arc)<.00001)
					rolls[j]+=arc
					actual[j]+=centre.distance_to(last[j])
				previous[j]=wheel.rotation.x
				last[j]=centre
		print(kind," peak centre error mm ",1000.*peak," travel ",actual," rim arc ",rolls)
		assert(peak<.001 and actual[0]-actual[1]>1.3)
		for j in 2:assert(absf(rolls[j]-actual[j])<.002)
		actor._update_equid(.05,3000.)
		assert(gear.transform==Transform3D.IDENTITY)
		actor.free()
	print("PASS separate left and right rolling, yoke, road height, cart scale, parked and distant")
	quit()
