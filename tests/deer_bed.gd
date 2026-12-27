extends SceneTree
const Ecology=preload("res://atlas/country_ecology.gd")
const Mosaic=preload("res://tests/country_ecology.gd")
class PlaneLand:
	extends Mosaic.TestLand
	var slope:=Vector2.ZERO
	func height_at(x:float,z:float)->float:
		return 2.+Vector2(x,z).dot(slope)

func _initialize():run.call_deferred()
func run():
	var eco:=Ecology.new()
	root.add_child(eco)
	var land:=PlaneLand.new()
	eco.build(land,Vector2i.ZERO,190,null)
	var body:Node3D=eco.herd[0].body
	var pos:Vector2=eco.herd[0].home
	var original:=body.transform
	var samples:=0
	for size:float in [.51,.72,1.,1.23]:
		body.scale=Vector3.ONE*size
		for k in 12:
			body.rotation.y=k*TAU/12.
			var forward:=Vector2.from_angle(-body.rotation.y)
			var side:=Vector2(-forward.y,forward.x)
			for slope:float in [-.16,0.,.16]:
				land.slope=side*slope+forward*.053
				for rest:float in [0.,.3,.64,1.]:
					eco.align_deer(body,pos,rest)
					assert(absf(body.rotation.x+atan(slope))<.0001)
					assert(absf(body.rotation.z-atan(.053))<.0001)
					assert(absf(body.position.y+.51*size*rest-eco.height(pos))<.0001)
					samples+=1
	body.transform=original
	land.slope=Vector2(.04,.081)
	var cam:=Camera3D.new()
	eco.add_child(cam)
	cam.make_current()
	cam.position=Vector3(pos.x,eco.height(pos)+1.,pos.y)
	eco.present(.05,0,13.,{},13.,false)
	var member:Dictionary=eco.herd[0]
	assert(member.alert==0. and member.activity=="卧息反刍")
	var normal:=Vector3(-land.slope.x,1.,-land.slope.y).normalized()
	assert(body.basis.y.normalized().dot(normal)>.9999)
	eco.present(.05,0,13.,{},13.,true)
	assert(member.alert>0.)
	print("PASS ",samples," support planes across growth, yaw, slope and rest; spectator and walker distinct")
	eco.free()
	quit()
