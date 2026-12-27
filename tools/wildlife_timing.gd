extends SceneTree
## Wall clock, normal gameplay. No fixed step or video writer. Do not change preferences.
const Atlas=preload("res://atlas/atlas.tscn")
var atlas
var d
var out:=OS.get_environment("HANMO_TIMING_SHOTS")

func _initialize(): run.call_deferred()

func view(label:String,frames:int):
	for i in 12: await process_frame
	var samples:=PackedFloat64Array()
	var t:=Time.get_ticks_usec()
	var prev:=t
	for i in frames:
		await process_frame
		var stamp:=Time.get_ticks_usec()
		samples.append((stamp-prev)*.001)
		prev=stamp
	samples.sort()
	print("%s   %d frames   %.1f fps   median %.1f ms   p95 %.1f ms   %d draws   %d primitives" % [
		label,frames,1.e6*frames/(prev-t),samples[frames/2],samples[ceili(.95*frames)-1],
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])

	if not out.is_empty():
		await RenderingServer.frame_post_draw
		var saved:=root.get_texture().get_image().save_png(out.path_join(label+".png"))
		assert(saved==OK)

func run():
	if not out.is_empty(): DirAccess.make_dir_recursive_absolute(out)
	atlas=Atlas.instantiate()
	root.add_child(atlas)
	atlas.visit(0)
	d=atlas.district
	atlas.automatic=true
	d.fill_animal_menu()
	d.follow_animal(0)
	print("Gameplay timing ",root.size," ",RenderingServer.get_video_adapter_name())
	await view("门外鹿",60)
	await view("门外鹿复测",60)
	d.select_view(7)
	await view("林缘",60)
	d.select_view(8)
	await view("草甸",60)
	if OS.has_environment("HANMO_WALLS"):
		for pair in [[0,"南门"],[1,"市街"],[4,"全城"],[7,"回到林缘"]]:
			d.select_view(pair[0])
			await view(pair[1],30)
	quit()
