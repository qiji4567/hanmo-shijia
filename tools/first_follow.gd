extends SceneTree
## Wall time for real gameplay. Keep the original processing order.
## pre_draw follows the SceneTree updates. On the GL renderer post_draw
## includes driver submissions but is not an isolated GPU timer.
const Hair=preload("res://atlas/guard_hair.gd")
const Atlas=preload("res://atlas/atlas.tscn")
var start:=0
var before:=0
var after:=0
var frames:=0
var times:=PackedFloat64Array()
var submit:=PackedFloat64Array()
var work:=PackedFloat64Array()
var changes:=0
var previous:=0
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()

func pre(): before=Time.get_ticks_usec()
func post():
	after=Time.get_ticks_usec()
	frames+=1

func run():
	var t:=Time.get_ticks_usec()
	var a=Atlas.instantiate()
	root.add_child(a)
	var ready:=Time.get_ticks_usec()
	a.visit(0)
	var d=a.district
	a.automatic=true
	d.fill_animal_menu()
	d.follow_animal(0)
	print(root.size," ",RenderingServer.get_video_adapter_name())
	print("Atlas %.2f ms   district %.2f ms   fur %d"%[(ready-t)*.001,(Time.get_ticks_usec()-ready)*.001,Hair.library.size()])
	RenderingServer.frame_pre_draw.connect(pre)
	RenderingServer.frame_post_draw.connect(post)
	await process_frame
	for i in 84:
		var old:=frames
		var count:=get_node_count()
		previous=Hair.library.size()
		start=Time.get_ticks_usec()
		await process_frame
		var next:=Time.get_ticks_usec()
		var dt:=(next-start)*.001
		var cpu:=(before-start)*.001 if frames!=old else dt
		var render:=(after-before)*.001 if frames!=old else 0.
		if previous!=Hair.library.size():changes+=1
		if i<12 or dt>120. or previous!=Hair.library.size():
			print("f%02d total %7.2f   before draw %6.2f   render %7.2f   rest %5.2f   fur %d -> %d   nodes %+d"%[i,dt,cpu,render,dt-cpu-render,previous,Hair.library.size(),get_node_count()-count])
		if i>=12:
			times.append(dt)
			submit.append(render)
			work.append(cpu)
	print("hair changes ",changes," draws ",frames)
	for row in [["wall",times],["before draw",work],["render",submit]]:
		var data:PackedFloat64Array=row[1]
		data.sort()
		print("%s (ms) median %.2f p95 %.2f max %.2f"%[row[0],data[36],data[68],data[-1]])
	if not out.is_empty():
		DirAccess.make_dir_recursive_absolute(out)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(out.path_join("跟鹿.png"))==OK)
	quit()
