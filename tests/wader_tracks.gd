extends SceneTree
const Wader=preload("res://atlas/wader_rig.gd")
const Tracks=preload("res://atlas/meadow_tracks.gd")
const Shade=preload("res://atlas/paw_shade.gd")
func _initialize():run.call_deferred()

func press(field:Tracks,bird:Dictionary)->float:
	field.clear()
	field.trace_wader(bird,Vector3(4.,0.,3.))
	var peak:=0.
	for value in field.cells.values():
		assert(value.y==0.)
		peak=maxf(peak,value.x)
	return peak

func run():
	var body:=Node3D.new()
	root.add_child(body)
	var rig:=Wader.new()
	body.add_child(rig)
	var bird:={"body":body,"rig":rig}
	var field:=Tracks.new(Rect2(0.,0.,8.,8.))
	var shade:=Shade.new()
	root.add_child(shade)
	rig.build(.4)
	body.position=Vector3(.125,.32,.125)
	rig.pose(.0,0.,0.,false,false,0.,.32)
	shade.refresh([],Vector3.UP,Callable(),[bird])
	assert(shade.used==3)
	var toe:=press(field,bird)
	assert(toe>.2)
	var found:=false
	for f in 80:
		rig.pose(f/24.,1./24.,0.,true,false,0.,.32)
		if rig.dip<.97:continue
		press(field,bird)
		for key:Vector2i in field.cells:
			if (key.x+.5)/field.PIXELS>4.32:found=true
	assert(found)
	body.position.y=.68
	rig.pose(.0,0.,1.,false,false,1.,.32)
	rig.beat=0.
	assert(press(field,bird)==0.)
	rig.beat=PI
	var gust:=press(field,bird)
	assert(gust>.25)
	field.relax(2.,0)
	assert(field.cells.is_empty())
	body.position.y=2.
	assert(press(field,bird)==0.)
	shade.refresh([],Vector3.UP,Callable(),[bird])
	assert(shade.used==0)
	print("peak foot ",toe," gust ",gust)
	body.free()
	shade.free()
	print("PASS toe and bill pressure, airborne downstroke only, no grazing, recovery and shadows")
	quit()
