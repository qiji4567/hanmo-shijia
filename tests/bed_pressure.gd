extends SceneTree
const Nature=preload("res://atlas/local_nature.gd")
const Rig=preload("res://atlas/woodland_rig.gd")
const Marks=preload("res://atlas/meadow_tracks.gd")
const Wildlife=preload("res://atlas/local_wildlife.gd")

func _initialize():run.call_deferred()

func inspect(field:Marks,body:Node3D,centre:Vector3)->float:
	var along:=0.
	var across:=0.
	var total:=0.
	var axis:=Vector2(body.basis.x.x,body.basis.x.z).normalized()
	for pixel:Vector2i in field.cells:
		var point:=field.area.position+(Vector2(pixel)+Vector2(.5,.5))/field.PIXELS
		var delta:=point-Vector2(centre.x,centre.z)
		var weight:Vector2=field.cells[pixel]
		assert(weight.y==0.)
		along+=weight.x*pow(delta.dot(axis),2.)
		across+=weight.x*pow(delta.cross(axis),2.)
		total+=weight.x
	assert(total>0. and along>1.55*across)
	return total

func run():
	var field:=Marks.new(Rect2(-4.,-4.,8.,8.))
	var scene:=Wildlife.new()
	root.add_child(scene)
	var count:=0
	for wolf in [false,true]:
		var actor:=Node3D.new()
		scene.add_child(actor)
		var rig:=Rig.new()
		actor.add_child(rig)
		rig.build(wolf,false,.48)
		var member:={"body":actor,"rig":rig,"alive":true}
		var offset:=Vector3(-13.,0.,22.)
		for angle in 16:
			actor.rotation=Vector3(0.,TAU*angle/16.,0.)
			actor.position=Vector3(.08,-.39 if wolf else -.51,.16)-offset
			rig.pose(.1,0.,0.,1.,0.)
			field.clear()
			field.trace(member,.1,offset)
			var center:=actor.position+offset-actor.basis.x*.083
			inspect(field,actor,center)
			count+=1
			field.relax(2.3,0)
			assert(field.cells.is_empty() and field.bends.is_empty())
			if wolf:continue
			member.alive=false
			member.fallen_at=actor.position+Vector3.UP*.51
			actor.position=member.fallen_at
			rig.pose(.1,0.,0.,0.,0.)
			member.roll=0.
			field.trace(member,.1,offset)
			var start:=field.cells.size()
			for i in 14:scene.pose_fallen_deer(member,1./24.)
			assert(member.roll>=1.43)
			field.clear()
			field.trace(member,.1,offset)
			inspect(field,actor,center)
			assert(field.cells.size()>start)
			count+=1
			member.alive=true
	# End of the ordinary Luoyang pursuit, on the previous border texel.
	var local:=Nature.new()
	var point:=Vector3(-60.80673,0.,125.8357)
	var tracks:=local.tracks
	var cell:=Vector2i((Vector2(point.x,point.z)-tracks.area.position)*Marks.PIXELS)
	tracks.stamp(point,.74,1.,0.,Vector2.ZERO,Vector2(.58,-.81).normalized(),1.55)
	assert(cell==Vector2i(68,319) and tracks.image.get_pixelv(cell).r>.7)
	assert(tracks.image.get_pixel(68,tracks.image.get_height()-1).r==0.)
	local.free()
	scene.free()
	print("PASS ",count," orientations of resting deer, wolf and fallen prey, footprint recovery without grazing")
	quit()
