extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")
const Grass=preload("res://atlas/meadow_tracks.gd")
func _initialize():run.call_deferred()
func run():
	var marks:=Grass.new()
	var shift:=Vector3(3.,0.,66.)
	var body:=Node3D.new()
	root.add_child(body)
	var rig:=Rig.new()
	body.add_child(rig)
	rig.build(false,false,.75)
	var slope:=func(q:Vector2):return q.x*.06
	var worst:=1.
	for size in [.7,1.,1.21]:
		for angle in 8:
			body.scale=Vector3.ONE*size
			body.rotation.y=angle*PI*.25
			rig.pose(.18,0.,0.,0.,0.)
			marks.clear()
			marks.brush_head(body,rig,shift,0.,slope)
			assert(marks.cells.is_empty())
			rig.pose(.18,0.,0.,0.,1.,0.,false,slope)
			marks.brush_head(body,rig,shift,0.,slope)
			var peak:=0.
			for k in marks.cells:
				assert(marks.cells[k].y==0.)
				peak=maxf(peak,marks.cells[k].x)
			assert(peak>.35 and not marks.bends.is_empty())
			worst=minf(worst,peak)
			marks.relax(2.,0)
			assert(marks.cells.is_empty() and marks.bends.is_empty())
			marks.brush_head(body,rig,shift,0.,func(_q):return -1.)
			assert(marks.cells.is_empty())
	print("minimum peak ",worst)
	body.free()
	print("PASS raised heads, 24 slope poses, offset, no food debit, rebound and ravine edge")
	quit()
