extends SceneTree
## Run the main district with the normal render loop. Isolate shadow passes
## from visible geometry and time the atlas update before each submission.
var atlas
var d
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()

func run():
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	atlas.visit(0)
	d=atlas.district
	if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
	print(root.size," ",RenderingServer.get_video_adapter_name())
	for index in [8,7,-1]:
		var label:String={8:"草甸",7:"林缘",-1:"雄鹿"}[index]
		if index==-1:
			d.fill_animal_menu()
			d.follow_animal(0)
		else:d.select_view(index)
		await sample(label,0.)
		await sample(label,-1.)
		await sample(label,48. if index==-1 else 65.)
		await sample(label,0.,true)
	atlas.queue_free()
	await process_frame
	quit()

func sample(label:String,limit:float,repeat:=false):
	var frames:=PackedFloat64Array()
	var ticks:=PackedFloat64Array()
	d.lamp.shadow_enabled=limit>=0.
	for i in 36:
		var now:=Time.get_ticks_usec()
		atlas._process(1./24.)
		if limit>0.:d.lamp.directional_shadow_max_distance=limit
		var work:float=(Time.get_ticks_usec()-now)*.001
		await process_frame
		if i>=12:
			frames.append((Time.get_ticks_usec()-now)*.001)
			ticks.append(work)
	frames.sort()
	ticks.sort()
	var name:=label+("复测" if repeat else ("默认" if limit==0. else ("关影" if limit<0. else "近影")))
	var info:=[]
	for pass_type in [Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_TYPE_SHADOW]:
		info.append(root.get_render_info(pass_type,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		info.append(root.get_render_info(pass_type,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
	print("%s radius %.1f shadow %.1f frame %.2f p95 %.2f tick %.2f p95 %.2f visible/shadow draws and primitives "%[name,d.radius,d.lamp.directional_shadow_max_distance,frames[12],frames[22],ticks[12],ticks[22]],info)
	if not out.is_empty() and not repeat and limit>=0.:
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK)
