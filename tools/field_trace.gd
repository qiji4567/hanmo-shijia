extends SceneTree
## Normal frame loop, with the campaign tick timed separately. Take one
## still only after the final interval to avoid synchronous camera readback.
const Hair=preload("res://atlas/guard_hair.gd")
var atlas
var place
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()
func run():
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.visit(0)
	atlas.automatic=true
	place=atlas.district
	place.fill_animal_menu()
	place.follow_animal(0)
	print(root.size," ",RenderingServer.get_video_adapter_name())
	await sample("门外鹿",180)
	place.select_view(7)
	await sample("林缘",120)
	place.select_view(8)
	await sample("草甸",120)
	if not out.is_empty():
		DirAccess.make_dir_recursive_absolute(out)
		RenderingServer.force_draw(true)
		assert(root.get_texture().get_image().save_png(out.path_join("草甸.png"))==OK)
	quit()

func sample(label:String,count:int):
	var draws:=Engine.get_frames_drawn()
	var frame:=PackedFloat64Array()
	var ticks:=PackedFloat64Array()
	var k:=Hair.library.size()
	var n:=get_node_count()
	for i in count+12:
		if i==12:draws=Engine.get_frames_drawn()
		var now:=Time.get_ticks_usec()
		atlas._process(atlas.get_process_delta_time())
		var work:float=(Time.get_ticks_usec()-now)*.001
		await process_frame
		var interval:float=(Time.get_ticks_usec()-now)*.001
		if i>=12:
			frame.append(interval)
			ticks.append(work)
		if interval>85. or work>55. or k!=Hair.library.size():
			print(label," ",i-12," frame %.2f tick %.2f "%[interval,work]," fur ",k," -> ",Hair.library.size()," crew ",place.traffic.parties.size()," node change ",get_node_count()-n)
		k=Hair.library.size()
		n=get_node_count()
	print(label," rendered ",Engine.get_frames_drawn()-draws," of ",count)
	var total:=0.
	for value in frame:total+=value
	frame.sort()
	ticks.sort()
	print(label," %d measured %.1f fps   frame median %.2f p95 %.2f max %.2f   tick median %.2f p95 %.2f max %.2f ms"%[
		count,1000.*count/total,frame[count/2],frame[ceili(.95*count)-1],frame[-1],ticks[count/2],ticks[ceili(.95*count)-1],ticks[-1]])
