extends SceneTree
## godot --path . --script res://tools/benchmark_atlas.gd -- --minutes=30 --seed=190
## Wall-clock intervals at the start of rendered frames; the first entry also
## records the synchronous scene-build time. No graphics presets are changed.

const Atlas = preload("res://atlas/atlas.tscn")
const Preferences = preload("res://atlas/map_preferences.gd")

var minutes := 0.5
var map_seed := 190
var atlas
var frames := {}
var all_frames := PackedFloat64Array()
var last_frame_us := 0
var initial_draws := 0
var walked := 0.0
var first_entry_ms := 0.0
var first_entry := true

func _initialize() -> void:
	call_deferred("run")

func parse_options() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--minutes=") and arg.substr(10).is_valid_float():
			minutes = arg.substr(10).to_float()
		elif arg.begins_with("--seed=") and arg.substr(7).is_valid_int():
			map_seed = arg.substr(7).to_int()
		else:
			return false
	return is_finite(minutes) and minutes >= 0.1 and minutes <= 1440 and map_seed >= 1 and map_seed <= 999999

func record_sample(label: String, millis: float) -> void:
	if not frames.has(label):
		frames[label] = []
	frames[label].append(millis)
	all_frames.append(millis)

func next_frame(label: String, prior_hour: int = -1) -> void:
	await process_frame
	var now := Time.get_ticks_usec()
	if prior_hour >= 0 and atlas.climate.hours != prior_hour:
		label = "旋转跨整点"
	record_sample(label, (now - last_frame_us) / 1000.0)
	last_frame_us = now

func rotate(seconds: float) -> void:
	var start := last_frame_us
	var start_yaw: float = atlas.yaw
	while last_frame_us - start < seconds * 1000000:
		atlas.yaw = start_yaw + (last_frame_us - start) * 0.00000055
		await next_frame("全国旋转", atlas.climate.hours)

func walking_key(pressed: bool) -> void:
	# Feed the game's actual, user-configured physical key into this Godot process.
	var event := InputEventKey.new()
	event.physical_keycode = Preferences.keys.forward
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func walk(seconds: float) -> void:
	var town = atlas.district
	town.select_view(0)
	town.street()
	var start := last_frame_us
	var previous: Vector3 = town.walker.position
	walking_key(true)
	while last_frame_us - start < seconds * 1000000:
		# Pace along the approach road, away from buildings and scene boundaries.
		town.heading = PI if int((last_frame_us - start) / 3000000.0) % 2 == 0 else 0.0
		await next_frame("村口步行")
		walked += previous.distance_to(town.walker.position)
		previous = town.walker.position
	walking_key(false)

func summary(label: String, samples: PackedFloat64Array) -> void:
	if samples.is_empty():
		print(label, "　0 帧")
		return
	samples.sort()
	var p95 := samples[ceili(0.95 * samples.size()) - 1]
	print("%s　%d 帧　P95 %.2f ms　最长 %.2f ms" % [label, samples.size(), p95, samples[-1]])

func run() -> void:
	if not parse_options():
		printerr("参数应为 --minutes=0.1 至 1440 和 --seed=1 至 999999")
		quit(2)
		return
	if DisplayServer.get_name() == "headless":
		printerr("请在有显示输出的 Godot 窗口中运行此性能测量。")
		quit(2)
		return
	# Retina and desktop scaling can allocate more pixels than the requested window.
	# Fix the render target so results from different desktop scales are comparable.
	root.content_scale_size = Vector2i(1920, 1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.size = Vector2i(1920, 1080)
	atlas = Atlas.instantiate()
	root.add_child(atlas)
	if int(atlas.seed_input.value) != map_seed:
		atlas.seed_input.value = map_seed
		atlas.regenerate()
	atlas.jump(0)
	atlas.camera_update()
	for i in 4:
		await process_frame
	print("Godot %s　%s %s　%s　%s" % [Engine.get_version_info().string,
		OS.get_name(), OS.get_version(), OS.get_processor_name(), RenderingServer.get_video_adapter_name()])
	print("渲染 %s　窗口 %s　视口纹理 %s　3D 缩放 %.2f　MSAA %d　VSync %d　引擎限帧 %d" % [
		RenderingServer.get_current_rendering_method(), DisplayServer.window_get_size(), root.get_texture().get_size(),
		root.scaling_3d_scale, root.msaa_3d, DisplayServer.window_get_vsync_mode(), Engine.max_fps])
	print("种子 %d　至少 %.2f 分钟，在当前行程结束时停止　全国环视 → 柳溪村城门步行 → 驿路至洛阳 → 返回全国" % [map_seed, minutes])
	initial_draws = Engine.get_frames_drawn()
	var start := Time.get_ticks_usec()
	last_frame_us = start
	var duration := minutes * 60.0
	var phase_seconds := clampf(duration * 0.33, 3.0, 16.0)
	while last_frame_us - start < duration * 1000000:
		await rotate(phase_seconds)
		var before_visit := Time.get_ticks_usec()
		var village_index: int = atlas.scenario.cities.find(atlas.roads.sites["柳溪村"])
		atlas.visit(village_index)
		if first_entry:
			first_entry_ms = (Time.get_ticks_usec() - before_visit) / 1000.0
		await next_frame("首次进村" if first_entry else "再次进村")
		first_entry = false
		await walk(phase_seconds)
		atlas.start_journey("洛阳")
		while not atlas.trip.is_empty():
			await next_frame("驿路至洛阳")
		atlas.return_to_map()
		atlas.jump(0)
		await next_frame("返回全国")
	var draws := Engine.get_frames_drawn() - initial_draws
	print("实测 %.2f 秒　渲染 %d 帧　步行 %.1f 米　首次进村同步构建 %.2f ms" % [
		(last_frame_us - start) / 1000000.0, draws, walked, first_entry_ms])
	summary("全程", all_frames)
	for label in ["全国旋转", "旋转跨整点", "首次进村", "再次进村", "村口步行", "驿路至洛阳", "返回全国"]:
		summary(label, PackedFloat64Array(frames.get(label, [])))
	var full_hd := root.get_texture().get_size() == Vector2(1920, 1080)
	var valid := full_hd and draws > 0 and walked > 0.0 and frames.has("旋转跨整点")
	if not valid:
		printerr("请核对 1080p 渲染尺寸、有效绘制、行走和整点的采样数量。")
	quit(0 if valid else 1)
