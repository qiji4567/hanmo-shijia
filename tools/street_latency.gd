extends SceneTree
## Measure main-thread wall intervals, including draw synchronization.
## The render interval is not GPU time. No simulation or render settings change.
var scene
var pre:=0
var post:=0
var rows=[]

func _initialize():
	call_deferred("run")

func frame(label:String,begin:int):
	var ready=Time.get_ticks_usec()
	await process_frame
	var now=Time.get_ticks_usec()
	assert(pre>=ready and post>=pre and now>=post)
	rows.append([label,(ready-begin)*.001,(pre-ready)*.001,(post-pre)*.001,(now-post)*.001,(now-begin)*.001])
	return now

func run():
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	root.content_scale_size=Vector2i(1920,1080)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	root.size=Vector2i(1920,1080)
	RenderingServer.frame_pre_draw.connect(func():pre=Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func():post=Time.get_ticks_usec())
	scene=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(scene)
	for i in 12:await process_frame
	var index=scene.scenario.cities.find(scene.roads.sites["柳溪村"])
	print(Engine.get_version_info().string," ",RenderingServer.get_video_adapter_name()," ",root.get_texture().get_size())
	for pass_id in ["首次","再次"]:
		var now=Time.get_ticks_usec()
		scene.visit(index)
		now=await frame(pass_id+"进村",now)
		for i in 2:now=await frame(pass_id+"鸟瞰"+str(i+1),now)
		scene.district.select_view(0)
		scene.district.street()
		now=await frame(pass_id+"落地",now)
		for i in 3:now=await frame(pass_id+"街景"+str(i+1),now)
		scene.return_to_map()
		now=await frame(pass_id+"退出",now)
		for i in 3:await process_frame
	print("阶段（毫秒）  同步调用  绘制前  绘制区间  到下帧  合计")
	for row in rows:print("%s  %.2f  %.2f  %.2f  %.2f  %.2f" % row)
	assert(rows.size()==16 and scene.district==null)
	quit()
