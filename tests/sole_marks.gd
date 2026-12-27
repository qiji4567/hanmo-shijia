extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")
const Marks=preload("res://atlas/meadow_tracks.gd")
func _initialize():run.call_deferred()

# Isolate one foot on a small ledge. Sweep its position over a full texel,
# including the corner where none of the old small disks reached a centre.
func run():
	var marks:=Marks.new(Rect2(-8.,-8.,16.,16.))
	for wolf in [true,false]:
		var actor:=Node3D.new()
		root.add_child(actor)
		var rig:=Rig.new()
		actor.add_child(rig)
		rig.build(wolf,false,.32,true)
		var member:={"rig":rig,"body":actor}
		var size:=.39 if wolf else .72
		actor.scale=Vector3.ONE*size
		actor.rotation.y=.71
		rig.pose(0.,0.,0.,0.,0.)
		var lowest:=INF
		var peak:=0.
		var count:=0
		for leg in 4:
			var foot:=rig.get_bone_global_pose(Rig.LEGS+Rig.JOINTS*leg+3)
			var sole:=actor.basis*(foot*rig.sole_center())
			for u in 5:
				for v in 5:
					var point:=Vector3(u/16.,0.,v/16.)
					var centre:=Vector2(point.x,point.z)
					var slope:=func(p:Vector2)->float:return 0. if p.distance_to(centre)<.004 else -1.
					var previous:=INF
					for height:float in [0.,.045,.1]:
						actor.position=point-sole+Vector3.UP*height*size
						member.erase("last_track")
						marks.clear()
						marks.trace(member,0.,Vector3.ZERO,0.,slope)
						var pressure:=0.
						for value:Vector2 in marks.cells.values():
							pressure=maxf(pressure,value.x)
							assert(value.y==0.)
						assert(pressure<previous)
						previous=pressure
						if height==0.:
							lowest=minf(lowest,pressure)
							peak=maxf(peak,pressure)
							count+=1
						if height>.09:assert(marks.cells.is_empty())
		print("wolf ",wolf," size ",size," contacts ",count," weakest ",lowest," strongest ",peak)
		assert(count==100 and lowest>.1 and peak<.85)
		actor.free()
	print("PASS juvenile toes, four rotating sole offsets, subpixel coverage and unloading")
	quit()
