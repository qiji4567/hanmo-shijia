extends Node3D

signal closed
signal land_requested(location:Vector2, through_zoom:bool)
signal dive_requested(location:Vector2)
signal advance_requested

const Surface = preload("res://atlas/planet_surface.gd")
const Geography = preload("res://atlas/planet_geography.gd")
const Almanac = preload("res://atlas/almanac.gd")
const Weather = preload("res://atlas/world_weather.gd")
const MapCamera = preload("res://atlas/map_camera.gd")
const WEATHER_GRID := Vector2i(96,48)
const CIRCUMFERENCE := 40075.0
const RADIUS_KM := 6371.0
const INITIAL_RANGE := 2.85
const LAND_RANGE := 1.+MapCamera.MAX_ALTITUDE/(RADIUS_KM*1000.)
var globe = Surface.new()
var geo = Geography.new()
var camera := Camera3D.new()
var chart = preload("res://atlas/constellation_view.gd").new()
var space_environment:Environment
var sky_environment:Environment
var ui := CanvasLayer.new()
var menu := OptionButton.new()
var plate_switch := CheckButton.new()
var inspection_light:=CheckButton.new()
var weather_switch := CheckButton.new()
var weather_reading := Label.new()
var forecast_at:Callable
var storm_sites: Array[Vector2] = []
var land_weather_sites := {"微风":[],"绵绵细雨":[],"雪":[],"积雪中降雪":[],"暴风雪":[],"雷暴":[]}
var grid_hour := INF
var game_sun:=Vector3.UP
var travel := Button.new()
var speed := OptionButton.new()
var journey_bar := HBoxContainer.new()
var progress := HSlider.new()
var details := Label.new()
var reading := Label.new()
var summary := Label.new()
var labels := Control.new()
var scale_bar = preload("res://atlas/scale_bar.gd").new()
var plate_lines:MeshInstance3D
var travelled_line:=ImmediateMesh.new()
var route_paint:=StandardMaterial3D.new()
var origin := Vector2.ZERO
var origin_caption:="出发位置"
var focus := Vector2.ZERO
var camera_focus := Vector2.ZERO
var range_target := INITIAL_RANGE
var camera_range := INITIAL_RANGE
var calendar := 0.0
var font:Font
var selection := ""
var active_journey := false
var playing := false
var fraction := 0.0
var trace_km := 0.0
var redraw_in := 0.0
var landing_pending := false
var readout_pending := false
var readout_delay := 0.

func build(start:Vector2, hours:float, typeface:Font, traces:Array, walked_km:float, from_wheel:bool, altitude:float=0.) -> void:
	origin=start
	focus=start
	camera_focus=start
	calendar=hours
	font=typeface
	trace_km=walked_km
	add_child(globe)
	add_child(camera)
	space_environment=Surface.space_environment()
	camera.environment=space_environment
	camera.near=.001
	camera.far=100.
	camera.fov=54.
	camera.current=true
	update_sun()
	plate_lines=make_lines(geo.boundaries(),Color("#ffae68"),1.004)
	plate_lines.hide()
	make_lines(traces,Color("#ffd580"),1.006)
	var ring:=PackedVector2Array()
	for degree in range(-180,181,2): ring.append(Vector2(degree,0))
	var equator:=make_lines([ring],Color("#7adfd7"),1.006)
	equator.name="Equator"
	equator.hide()
	var completed:=MeshInstance3D.new()
	completed.mesh=travelled_line
	completed.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	route_paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	route_paint.albedo_color=Color("#ffda81")
	equator.add_child(completed)
	build_ui()
	camera_range=1.+altitude/(RADIUS_KM*1000.) if altitude>0. else (1.65 if from_wheel else INITIAL_RANGE)
	if from_wheel: range_target=1.+(camera_range-1.)/MapCamera.STEP
	update_camera()
	refresh()

func make_lines(paths:Array,color:Color,radius:float)->MeshInstance3D:
	var vertices:=PackedVector3Array()
	for path in paths:
		for i in range(1,path.size()):
			var a:Vector3=Surface.unit(path[i-1])
			var b:Vector3=Surface.unit(path[i])
			var count:=maxi(1,ceili(rad_to_deg(a.angle_to(b))/2.))
			var start:=a*radius
			for j in range(1,count+1):
				var end:=a.slerp(b,float(j)/count)*radius
				vertices.append(start)
				vertices.append(end)
				start=end
	var instance:=MeshInstance3D.new()
	if not vertices.is_empty():
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=vertices
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES,arrays)
		var paint:=StandardMaterial3D.new()
		paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color=color
		instance.mesh=mesh
		instance.material_override=paint
		instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance

func panel(body:Control,top:bool)->void:
	var frame:=PanelContainer.new()
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#101d27ec")
	style.set_corner_radius_all(5)
	for edge in [SIDE_TOP,SIDE_BOTTOM]: style.set_content_margin(edge,9)
	for edge in [SIDE_LEFT,SIDE_RIGHT]: style.set_content_margin(edge,14)
	frame.add_theme_stylebox_override("panel",style)
	var theme:=Theme.new()
	theme.default_font=font
	theme.default_font_size=15
	frame.theme=theme
	ui.add_child(frame)
	frame.add_child(body)
	if top:
		frame.position=Vector2(18,16)
	else:
		frame.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT,Control.PRESET_MODE_MINSIZE)
		frame.grow_vertical=Control.GROW_DIRECTION_BEGIN
		frame.offset_left=18
		frame.offset_bottom=-16

func button(row:Container,caption:String,action:Callable)->Button:
	var b:=Button.new()
	b.text=caption
	b.pressed.connect(action)
	row.add_child(b)
	return b

func build_ui()->void:
	add_child(ui)
	ui.add_child(labels)
	ui.add_child(chart)
	chart.setup(camera,font,func(_mode:int): update_camera(); refresh())
	labels.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	labels.mouse_filter=Control.MOUSE_FILTER_IGNORE
	labels.draw.connect(draw_labels)
	var top:=VBoxContainer.new()
	var title:=Label.new()
	title.text="天下舆图   /   地球"
	title.add_theme_font_size_override("font_size",22)
	top.add_child(title)
	var row:=HBoxContainer.new()
	top.add_child(row)
	menu.add_item("旅行起点",0)
	var kind:=""
	for i in geo.PLACES.size():
		var entry:Dictionary=geo.PLACES[i]
		if entry.kind!=kind:
			kind=entry.kind
			menu.add_separator(kind)
		menu.add_item(entry.name,i+1)
	menu.get_popup().max_size.y=460
	menu.fit_to_longest_item=false
	menu.custom_minimum_size.x=144
	menu.item_selected.connect(select_place)
	row.add_child(menu)
	plate_switch.text="构造板块"
	plate_switch.toggled.connect(func(on:bool): plate_lines.visible=on; labels.queue_redraw())
	row.add_child(plate_switch)
	inspection_light.text="观测补光"
	inspection_light.tooltip_text="照亮当前观察的半球，便于查看夜侧地貌"
	inspection_light.toggled.connect(func(_on): update_camera())
	row.add_child(inspection_light)
	button(row,"赤道环行",toggle_journey)
	button(row,"进入此地",func():land_requested.emit(focus,false))
	button(row,"500 公里俯瞰",func():land_requested.emit(focus,true))
	button(row,"俯冲到地面",func():dive_requested.emit(focus))
	button(row,"返回原处  M",closed.emit)
	var weather_bar := HBoxContainer.new()
	top.add_child(weather_bar)
	weather_switch.text="天气图层"
	weather_switch.toggled.connect(toggle_weather)
	weather_bar.add_child(weather_switch)
	button(weather_bar,"寻找海上风暴",find_ocean_storm)
	var land_weather := MenuButton.new()
	land_weather.text = "寻找陆地天气"
	var weather_menu := land_weather.get_popup()
	var examples := land_weather_sites.keys()
	for i in examples.size(): weather_menu.add_item(examples[i],i)
	weather_menu.id_pressed.connect(func(id:int): find_land_weather(examples[id]))
	weather_bar.add_child(land_weather)
	button(weather_bar,"推演 8 小时",advance_requested.emit)
	weather_bar.add_child(chart.selector)
	top.add_child(weather_reading)
	top.add_child(journey_bar)
	travel.pressed.connect(toggle_play)
	journey_bar.add_child(travel)
	for rate in [5,30,900]: speed.add_item("%d km/h"%rate,rate)
	speed.select(1)
	speed.item_selected.connect(func(_index): refresh())
	journey_bar.add_child(speed)
	progress.min_value=0
	progress.max_value=1
	progress.step=.0001
	progress.custom_minimum_size.x=170
	progress.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	progress.value_changed.connect(func(value:float): playing=false; set_fraction(value))
	journey_bar.add_child(progress)
	journey_bar.hide()
	panel(top,true)
	var bottom:=VBoxContainer.new()
	for item in [reading,details,summary]: bottom.add_child(item)
	reading.add_theme_font_size_override("font_size",18)
	details.add_theme_color_override("font_color",Color("#cee2e0"))
	summary.add_theme_font_size_override("font_size",13)
	summary.modulate=Color("#aec3be")
	panel(bottom,false)
	ui.add_child(scale_bar)
	scale_bar.font=font

func update_sun() -> void:
	var heavens:=Almanac.sample(calendar,0,0)
	var solar:Vector3 = heavens.sun_dir
	var lunar:Vector3 = heavens.moon_dir
	game_sun = Vector3(solar.x,-solar.z,solar.y)
	globe.set_sun_direction(game_sun)
	globe.set_moonlight(Vector3(lunar.x,-lunar.z,lunar.y),(1.-solar.dot(lunar))*.5)

func set_calendar(hours:float) -> void:
	calendar = hours
	update_sun()
	update_camera()
	if weather_switch.button_pressed: rebuild_weather()
	refresh()

func toggle_weather(enabled:bool) -> void:
	if enabled: rebuild_weather()
	globe.set_weather_visible(enabled)
	refresh()

func rebuild_weather() -> void:
	if is_equal_approx(grid_hour,calendar) or not forecast_at.is_valid(): return
	grid_hour = calendar
	storm_sites.clear()
	for sites in land_weather_sites.values(): sites.clear()
	var pixels := Image.create_empty(WEATHER_GRID.x,WEATHER_GRID.y,false,Image.FORMAT_RGB8)
	for y in WEATHER_GRID.y:
		for x in WEATHER_GRID.x:
			var point := Vector2(360.*(x+.5)/WEATHER_GRID.x-180.,90.-180.*(y+.5)/WEATHER_GRID.y)
			var forecast:Dictionary = forecast_at.call(point,calendar)
			var kind := Weather.precipitation_kind(forecast)
			var condition := Weather.caption(forecast)
			var storm := Weather.strength(forecast)
			var wet:float = forecast.precip if kind==2 else 0.
			var snow:float = maxf(forecast.snow*.72,forecast.precip if kind==4 else 0.)
			pixels.set_pixel(x,y,Color(wet,snow,storm))
			if not forecast.marine and kind==4 and forecast.snow>=.40:
				land_weather_sites["积雪中降雪"].append(point)
			if forecast.marine:
				if condition=="海上风暴": storm_sites.append(point)
			elif land_weather_sites.has(condition):
				land_weather_sites[condition].append(point)
			elif kind==0 and Weather.wind_caption(forecast.wind.length())=="微风":
				land_weather_sites["微风"].append(point)
	globe.set_weather_texture(ImageTexture.create_from_image(pixels))

func find_ocean_storm() -> void:
	rebuild_weather()
	focus_weather(storm_sites,"海上风暴")

func find_land_weather(condition:String) -> void:
	rebuild_weather()
	focus_weather(land_weather_sites[condition],condition)

func focus_weather(sites:Array,condition:String) -> void:
	if sites.is_empty():
		weather_reading.text = "当前时刻未找到%s　·　可推演 8 小时后再查找" % condition
		return
	var destination:Vector2 = sites[0]
	var start := Surface.unit(focus)
	var best := -2.
	for point in sites:
		var distance := start.dot(Surface.unit(point))
		if distance>best:
			best = distance
			destination = point
	end_journey()
	menu.select(0)
	selection = condition
	focus = destination
	weather_switch.button_pressed = true
	refresh()

func select_place(index:int)->void:
	end_journey()
	var id:=menu.get_item_id(index)
	selection="出发位置" if id==0 else str(geo.PLACES[id-1].name)
	focus=origin if id==0 else geo.PLACES[id-1].position
	refresh()

func end_journey()->void:
	active_journey=false
	playing=false
	journey_bar.hide()
	$Equator.hide()

func toggle_journey()->void:
	if active_journey:
		end_journey()
		selection=""
	else:
		clear_selection()
		active_journey=true
		playing=true
		journey_bar.show()
		$Equator.show()
		set_fraction(0)
	refresh()

func toggle_play()->void:
	if fraction>=1.: set_fraction(0.)
	playing=not playing
	refresh()

func set_fraction(value:float)->void:
	fraction=clampf(value,0,1)
	focus=Vector2(wrapf(fraction*360.,-180.,180.),0)
	if fraction>=1.: playing=false
	progress.set_value_no_signal(fraction)
	travelled_line.clear_surfaces()
	if fraction>.00001:
		travelled_line.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,route_paint)
		var steps:=ceili(fraction*180.)
		for i in steps+1:
			travelled_line.surface_add_vertex(Surface.unit(Vector2(360.*fraction*i/steps,0))*1.01)
		travelled_line.surface_end()
	refresh()

func refresh()->void:
	var here:Dictionary=geo.describe(focus,calendar)
	if forecast_at.is_valid():
		var forecast:Dictionary = forecast_at.call(focus,calendar)
		var wind:Vector2 = forecast.wind
		weather_reading.text = "%s · %s %.0f°C · %s %.1f m/s" % [forecast.climate,Weather.caption(forecast),forecast.temp,Weather.wind_caption(wind.length()),wind.length()]
		if weather_switch.button_pressed: weather_reading.text += " 　蓝雨 · 白雪 · 紫风暴"
	var bearing:=str(here.coordinates)
	reading.text="%s   ·   %s" % [here.region if selection.is_empty() or active_journey else selection,bearing]
	details.text="%s　·　%s　·　%s　·　昼长 %.1f 小时" % [here.plate,here.hemisphere,here.climate,here.daylight_hours]
	if active_journey:
		var rate:=speed.get_selected_id()
		var hours:=CIRCUMFERENCE*fraction/rate
		travel.text="暂停" if playing else ("再走一圈" if fraction>=1. else "继续")
		reading.text=("%s　%5.1f%%　｜　%.0f / 40,075 公里" % ["已回到起点" if fraction>=1. else "赤道向东",fraction*100,CIRCUMFERENCE*fraction])
		details.text="%s　%s　·　按 %d km/h 折算，已行路程需 %.1f 天，全程 %.1f 天（加速演示）"%[here.region,bearing,rate,hours/24.,CIRCUMFERENCE/rate/24.]
	elif not selection.is_empty() and menu.get_selected_id()>0:
		details.text+="　"+str(geo.PLACES[menu.get_selected_id()-1].detail)
	elif here.land:
		var continent:=str(here.region).get_slice(" · ",0)
		for entry in geo.PLACES:
			if entry.kind=="大洲" and entry.name==continent:
				details.text+="　%s%s。"%[continent,str(entry.detail).get_slice("。",0)]
				break
	if not active_journey:
		var distance_km:float=Surface.unit(origin).angle_to(Surface.unit(focus))*RADIUS_KM
		if distance_km>=1.:
			details.text+="　距出发地 %.0f 公里（球面最短距离），按游戏步速折合 %.1f 天。"%[distance_km,distance_km/(1.65*3.6*24.)]
	details.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	details.custom_minimum_size.x=minf(830.,get_viewport().get_visible_rect().size.x-160.)
	var walked:="%.0f 米"%(trace_km*1000.) if trace_km<1. else "%.2f 公里"%trace_km
	summary.text="地表约 5.10 亿 km²　陆地 1.49 亿　海洋 3.61 亿　｜　实地足迹 %s　｜　拖动转动 · 滚轮缩放 · 双击选点"%walked
	if chart.mode>0: summary.text=chart.caption()
	labels.queue_redraw()

func update_camera()->void:
	var normal:Vector3=Surface.unit(camera_focus)
	var east:=Vector3(cos(deg_to_rad(camera_focus.x)),0,-sin(deg_to_rad(camera_focus.x)))
	var north:=normal.cross(east)
	globe.set_sun_direction((normal*.8-east*.6+north*.3).normalized() if inspection_light.button_pressed else game_sun)
	camera.position=normal*camera_range
	camera.look_at(Vector3.ZERO,north)
	var viewing_sky:bool=chart.mode>0
	labels.visible=not viewing_sky
	scale_bar.visible=not viewing_sky
	if viewing_sky:
		if sky_environment==null:
			sky_environment=Environment.new()
			Almanac.install_sky(sky_environment)
		var observer:=Basis(east,normal,-north)
		var heavens:=Almanac.sample(calendar,camera_focus.y,camera_focus.x)
		camera.environment=sky_environment
		Almanac.set_sky_position(sky_environment,(camera_range-1.)*RADIUS_KM*1000.,observer)
		Almanac.show_sky(sky_environment,heavens,0.)
		chart.present(heavens)
		chart.aim_camera(observer)
		return
	camera.environment=space_environment
	var mpp:float=2.*(camera_range-1.)*tan(deg_to_rad(camera.fov)*.5)*RADIUS_KM/get_viewport().get_visible_rect().size.y
	var km:=pow(10.,floorf(log(mpp*100.)/log(10.)))
	if km*5.<=mpp*110.: km*=5.
	elif km*2.<=mpp*110.: km*=2.
	scale_bar.length_px=km/mpp
	scale_bar.reading="%.0f 公里"%km
	scale_bar.queue_redraw()
	labels.queue_redraw()

func project_visible(point:Vector2)->Vector2:
	var n:Vector3=Surface.unit(point)
	if n.dot(camera.position-n)<=.03: return Vector2.INF
	return camera.unproject_position(n*1.007)

func draw_labels()->void:
	var occupied:Array[Rect2]=[]
	var marks:Array=[[origin,origin_caption,Color("#ffd18a")]]
	if active_journey:
		marks=[[Vector2.ZERO,"几内亚湾 · 环行起点",Color("#ffd18a")]]
		if fraction>.001 and fraction<.999: marks.push_front([focus,"环行位置",Color("#eee9cb")])
	elif focus.distance_to(origin)>.005: marks.push_front([focus,"查看位置" if selection.is_empty() else selection,Color("#eee9cb")])
	for entry in geo.PLACES:
		if plate_switch.button_pressed:
			if entry.kind!="板块": continue
		elif entry.kind not in ["大洲","大洋"] and not (entry.kind=="岛屿" and camera_range<1.9): continue
		marks.append([entry.position,entry.name,Color("#cce3df")])
	for m in marks:
		var pixel:=project_visible(m[0])
		if not pixel.is_finite(): continue
		var width:=font.get_string_size(m[1],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		var pos:=pixel+Vector2(-width*.5,-9.)
		var rect:=Rect2(pos-Vector2(4,16),Vector2(width+8,24))
		if not labels.get_rect().encloses(rect): continue
		var overlaps:=false
		for other in occupied:
			if other.intersects(rect): overlaps=true; break
		if overlaps: continue
		occupied.append(rect)
		labels.draw_circle(pixel,2.3,m[2])
		labels.draw_string_outline(font,pos,m[1],HORIZONTAL_ALIGNMENT_LEFT,-1,14,4,Color("#0e1c28dc"))
		labels.draw_string(font,pos,m[1],HORIZONTAL_ALIGNMENT_LEFT,-1,14,m[2])

func pick(pixel:Vector2)->void:
	var eye:=camera.position
	var ray:=camera.project_ray_normal(pixel)
	var dot:=eye.dot(ray)
	var discriminant:=dot*dot-eye.length_squared()+1.
	if discriminant<0: return
	var n:=(eye+ray*(-dot-sqrt(discriminant))).normalized()
	end_journey()
	focus=Vector2(rad_to_deg(atan2(n.x,n.z)),rad_to_deg(asin(clampf(n.y,-1,1))))
	clear_selection()
	refresh()

func clear_selection()->void:
	selection=""
	menu.select(-1)
	menu.text="全球地名"

func _unhandled_input(event:InputEvent)->void:
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if chart.mode>0: chart.choose(0)
		else: closed.emit()
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				range_target=maxf(LAND_RANGE,1.+(range_target-1.)*MapCamera.STEP)
				landing_pending=range_target<=LAND_RANGE
				if landing_pending and active_journey: end_journey()
			MOUSE_BUTTON_WHEEL_DOWN:
				landing_pending=false
				range_target=minf(4.4,1.+(range_target-1.)/MapCamera.STEP)
			MOUSE_BUTTON_LEFT:
				if event.double_click: pick(event.position)
				else: return
			_: return
	elif event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_RIGHT and chart.mode>0:
		chart.drag(event.relative)
		chart.aim_camera(chart.observer_frame)
	elif event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		end_journey()
		clear_selection()
		var k:float=clampf((camera_range-1.)*.12,.035,.48)
		focus.x=wrapf(focus.x-event.relative.x*k/maxf(.25,cos(deg_to_rad(focus.y))),-180,180)
		focus.y=clampf(focus.y+event.relative.y*k,-89.99,89.99)
		readout_pending=true
	else: return
	get_viewport().set_input_as_handled()

func _process(dt:float)->void:
	readout_delay=maxf(0.,readout_delay-dt)
	if readout_pending and readout_delay<=0.:
		readout_pending=false
		readout_delay=.075
		refresh()
	if playing:
		redraw_in-=dt
		fraction=minf(1.,fraction+dt*float(speed.get_selected_id())/(36.*30.))
		focus=Vector2(wrapf(fraction*360.,-180.,180.),0)
		if redraw_in<=0. or fraction>=1.:
			set_fraction(fraction)
			redraw_in=.12
	var focus_offset:=Vector2(wrapf(camera_focus.x-focus.x,-180.,180.),camera_focus.y-focus.y)
	if landing_pending and camera_range<=LAND_RANGE+.002 and focus_offset.length()<.025:
		landing_pending=false
		land_requested.emit(focus,true)
		return
	var blend:=1.-exp(-12.*dt)
	if absf(wrapf(focus.x-camera_focus.x,-180.,180.))<.0001 and absf(focus.y-camera_focus.y)<.0001 and absf(range_target-camera_range)<.00001: return
	camera_focus.x=wrapf(camera_focus.x+wrapf(focus.x-camera_focus.x,-180.,180.)*blend,-180.,180.)
	camera_focus.y=lerpf(camera_focus.y,focus.y,blend)
	camera_range=1.+MapCamera.ease_distance(camera_range-1.,range_target-1.,blend)
	update_camera()
