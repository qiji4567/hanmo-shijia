extends SceneTree
const Land=preload("res://atlas/country_land.gd")
const Shade=preload("res://atlas/paw_shade.gd")
const Rig=preload("res://atlas/woodland_rig.gd")
func _initialize():run.call_deferred()
func run():
	# An asymmetric four-corner cell distinguishes both triangle planes
	# from bilinear interpolation, including an off-centre camera origin.
	var land:=Land.new()
	var ring=Land.Ring.new()
	land.add_child(ring)
	ring.corner=Vector2(-150.,89.)
	ring.spacing=1.
	land.rings[1.]=ring
	land.finest_step=1.
	for z in Land.Ring.SIDE:
		for x in Land.Ring.SIDE:
			var h:=float(2*x+4*z+4*x*z)
			ring.points.append(Vector3(x-150.,h,z+89.))
			ring.levels.append(Vector2(0.,1.))
	assert(is_equal_approx(land.drawn_height_at(-149.75,89.25),1.5))
	assert(is_equal_approx(land.drawn_height_at(-149.25,89.75),6.5))
	assert(is_equal_approx(land.drawn_height_at(-149.50,89.50),3.))
	land.free()
	var shade:=Shade.new()
	root.add_child(shade)
	for wolf in [true,false]:
		var body:=Node3D.new()
		root.add_child(body)
		var rig:=Rig.new()
		body.add_child(rig)
		rig.build(wolf,false,.7)
		var member:={"body":body,"rig":rig}
		var group:=[[member]]
		rig.pose(0.,0.,0.,0.,0.)
		shade.refresh(group,Vector3.UP)
		assert(shade.used==5 and shade.visible)
		if DisplayServer.get_name()!="headless":
			var tr:=shade.multimesh.get_instance_transform(1)
			assert(absf(tr.origin.y-.006)<.001 and shade.multimesh.get_instance_color(1).a>.59)
		var low:=5
		for i in 72:
			rig.pose(i/24.,1./24.,5.,0.,0.)
			shade.refresh(group,Vector3.UP)
			low=mini(low,shade.used)
		assert(low<5)
		body.position.y=-.39 if wolf else -.51
		rig.pose(0.,0.,0.,1.,0.)
		shade.refresh(group,Vector3.RIGHT*23.)
		assert(shade.used>=3 and shade.visible)
		if DisplayServer.get_name()!="headless":
			var a:=shade.multimesh.get_instance_transform(1).origin
			var b:=shade.multimesh.get_instance_transform(2).origin
			assert(b.x-a.x>.42 and absf(a.y-.009)<.0001)
		shade.refresh(group,Vector3.UP*(Shade.RANGE+1.))
		assert(shade.used==0 and not shade.visible)
		member.alive=false
		member.fallen_at=Vector3.ZERO
		shade.refresh(group,Vector3.UP)
		assert(shade.used==1)
		body.free()
	shade.free()
	print("PASS triangle diagonal, four limb contacts, haunch and breast, gallop lift, fallen body and distance culling")
	quit()
