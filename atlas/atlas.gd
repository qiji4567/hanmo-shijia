extends Node3D

const SEASONS = ["春", "夏", "秋", "冬"]
const SKIES = ["晴", "多云", "雨", "雾", "雪"]
const TURF = ["#76a65d","#437f4b","#a48e50","#aab5a1"]
const LEAF = ["#75a85a","#386941","#ba783d","#afbdad"]
const Places = preload("res://atlas/settlement_catalog.gd")
const Scenario = preload("res://framework/atlas_scenario.gd")
const HanScenario = preload("res://atlas/han_scenario.gd")

@export var scenario: Scenario = HanScenario.new()
@export_file("*.tscn") var campaign_scene: String

var report_indices: Array[int] = []
const SEASON_HOURS = 90.0 * 24.0
const HOURS_PER_SECOND = 0.5

var relief = preload("res://atlas/relief.gd").new()
var climate = preload("res://atlas/regional_weather.gd").new()
var ecology
var terrain := MeshInstance3D.new()
var markers := Node3D.new()
var labels: Array[Label3D] = []
var cam := Camera3D.new()
var light := DirectionalLight3D.new()
var env := Environment.new()
var atmosphere := WorldEnvironment.new()
var rain := CPUParticles3D.new()
var drop_material := ShaderMaterial.new()
var clouds := ShaderMaterial.new()
var analysis_layer := MeshInstance3D.new()
var focus := Vector3.ZERO
var distance := 123.0
var yaw := 0.0
var pitch := 1.04
# Inputs change the destination. Rendering follows it independently of the mouse event rate.
var view_focus := Vector3.ZERO
var view_distance := 123.0
var view_yaw := 0.0
var view_pitch := 1.04
var season := 0
var sky := -1
var time := 0.0
var atmosphere_time := 0.0
var calendar := 0.0
var automatic := true
var report_timer := 0.0
var report_labels: Array[Label] = []
var status := Label.new()
var seed_input := SpinBox.new()
var place_picker := OptionButton.new()
var cycle_button: Button
var overlay_button: Button
var habitat_button: Button
var habitat_key := HBoxContainer.new()
var habitats
var showing_habitats := false
const HabitatAtlas = preload("res://atlas/habitat_atlas.gd")
var title_font := SystemFont.new()
var district
var country
var country_hidden: Array[Node3D] = []
var district_index := 0
var atlas_ui := CanvasLayer.new()
var town_button: Button
var hidden_during_visit: Array[Node3D]=[]
var map_scale = preload("res://atlas/scale_bar.gd").new()
const RoadBook=preload("res://atlas/post_roads.gd")
var roads: RoadBook
var trip:Dictionary={}
var travelled:=0
var travel_ticks:=0.
var arrival_index:=0
var travel_ui:=CanvasLayer.new()
var travel_status:=Label.new()
var itinerary:=MeshInstance3D.new()

func _ready() -> void:
	var problem := scenario.validation_error() if scenario != null else "未设置地图配置"
	if not problem.is_empty():
		push_error("地图配置无效：" + problem + "；已使用汉末地图")
		scenario = HanScenario.new()
	for place in scenario.weather_stations:
		for i in scenario.cities.size():
			if scenario.cities[i][0] == place:
				report_indices.append(i)
				break
	title_font.font_names=PackedStringArray(["Microsoft YaHei","SimHei","PingFang SC","Noto Sans CJK SC"])
	add_child(terrain)
	add_child(markers)
	add_child(cam)
	cam.current=true
	cam.fov=54
	cam.far=600
	add_child(light)
	light.rotation_degrees=Vector3(-40,-43,0)
	light.light_color=Color("#fff1d6")
	light.light_energy=1.03
	light.shadow_enabled=true
	light.directional_shadow_max_distance=58
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#bfd1d3")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#c6d4dc")
	env.ambient_light_energy=.50
	env.fog_enabled=true
	env.fog_density=.001
	env.fog_light_color=Color("#aebfc2")
	atmosphere.environment=env
	add_child(atmosphere)
	add_child(rain)
	rain.emitting=false
	rain.amount=480
	rain.lifetime=2.6
	rain.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents=Vector3(9,1.7,8)
	rain.local_coords=false
	rain.spread=5
	var drop=QuadMesh.new()
	drop_material.shader=preload("res://atlas/precipitation.gdshader")
	drop.material=drop_material
	rain.mesh=drop
	clouds.shader=preload("res://atlas/cloud_sheet.gdshader")
	var cloud_layer=MeshInstance3D.new()
	var sheet=PlaneMesh.new()
	sheet.size=Vector2(168,96)
	cloud_layer.mesh=sheet
	cloud_layer.material_override=clouds
	cloud_layer.position.y=13.5
	cloud_layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cloud_layer)
	var overlay=ShaderMaterial.new()
	overlay.shader=preload("res://atlas/weather_overlay.gdshader")
	overlay.render_priority=2
	analysis_layer.material_override=overlay
	analysis_layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	analysis_layer.visible=false
	add_child(analysis_layer)
	hud()
	regenerate()
	camera_update()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--city="):
			for i in scenario.cities.size():
				if scenario.cities[i][0]==arg.trim_prefix("--city="): visit(i); break

func regenerate() -> void:
	roads=RoadBook.new(scenario.cities, scenario.routes, scenario.goods)
	var number=int(seed_input.value)
	terrain.mesh=relief.build(number)
	if habitats:
		habitats.free()
		habitats=null
	if showing_habitats: build_habitat_map()
	analysis_layer.mesh=terrain.mesh
	analysis_layer.position.y=.045
	climate.setup(relief,number,season)
	atmosphere_time=0.0
	calendar=0.0
	sky=-1
	relief.material.set_shader_parameter("weather_map",climate.texture)
	relief.material.set_shader_parameter("weather_ready",1.0)
	relief.material.set_shader_parameter("soil_map",climate.soil_texture)
	clouds.set_shader_parameter("weather_map",climate.texture)
	analysis_layer.material_override.set_shader_parameter("weather_map",climate.texture)
	if ecology:
		remove_child(ecology)
		ecology.queue_free()
	ecology=preload("res://atlas/ecology.gd").new()
	add_child(ecology)
	for city in scenario.cities:
		ecology.town_centres.append(relief.lonlat(city[1],city[2]))
	ecology.build(relief,number)
	ecology.canopy.set_shader_parameter("weather_map",climate.texture)
	ecology.canopy.set_shader_parameter("weather_ready",1.0)
	rebuild_cities()
	focus.y=relief.elevation(focus.x,focus.z)
	apply_season()
	camera_update()
	update_reports()

func rebuild_cities() -> void:
	labels.clear()
	for old in markers.get_children():
		markers.remove_child(old)
		old.queue_free()
	var towns=preload("res://atlas/settlements.gd").new()
	markers.add_child(towns)
	towns.build(scenario.cities,relief)
	for city in scenario.cities:
		var text=Label3D.new()
		text.font=title_font
		text.font_size=32
		text.fixed_size=true
		text.pixel_size=.00078
		text.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		text.no_depth_test=true
		text.render_priority=8
		text.outline_render_priority=7
		text.modulate=Color("#fff1cd")
		text.outline_modulate=Color("#1a2b28")
		markers.add_child(text)
		text.position=relief.lonlat(city[1],city[2])+Vector3.UP*.08
		labels.append(text)

func toolbar_button(bar:Container,title:String,fn:Callable) -> Button:
	var b=Button.new()
	b.text=title
	b.pressed.connect(fn)
	bar.add_child(b)
	return b

func hud() -> void:
	var layer=atlas_ui
	add_child(layer)
	layer.add_child(map_scale)
	map_scale.font=title_font
	var theme_local=Theme.new()
	theme_local.default_font=title_font
	theme_local.default_font_size=16
	add_child(travel_ui)
	travel_ui.hide()
	add_child(itinerary)
	itinerary.hide()
	itinerary.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var trip_panel:=PanelContainer.new()
	trip_panel.position=Vector2(16,14)
	trip_panel.theme=theme_local
	travel_ui.add_child(trip_panel)
	var trip_bar:=HBoxContainer.new()
	trip_panel.add_child(trip_bar)
	trip_bar.add_child(travel_status)
	toolbar_button(trip_bar,"折返出发地",finish_journey.bind(false))
	for variant in ["normal","hover","pressed"]:
		var chip=StyleBoxFlat.new()
		chip.bg_color=Color("#294442") if variant=="normal" else Color("#425e54")
		chip.set_corner_radius_all(3)
		chip.set_content_margin(SIDE_LEFT,9)
		chip.set_content_margin(SIDE_RIGHT,9)
		chip.set_content_margin(SIDE_TOP,5)
		chip.set_content_margin(SIDE_BOTTOM,5)
		theme_local.set_stylebox(variant,"Button",chip)
		theme_local.set_stylebox(variant,"OptionButton",chip)
	theme_local.set_color("font_color","Button",Color("#e3e7da"))
	var style=StyleBoxFlat.new()
	style.bg_color=Color("#162e30ee")
	style.border_color=Color("#637e71")
	style.border_width_bottom=1
	for edge in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: style.set_content_margin(edge,10)
	var box=PanelContainer.new()
	box.position=Vector2(14,12)
	layer.add_child(box)
	box.theme=theme_local
	box.add_theme_stylebox_override("panel",style)
	var stack=VBoxContainer.new()
	box.add_child(stack)
	stack.add_child(status)
	var bar=HBoxContainer.new()
	stack.add_child(bar)
	toolbar_button(bar,"换季",change_season)
	cycle_button=toolbar_button(bar,"暂停推演",toggle_clock)
	overlay_button=toolbar_button(bar,"显示天气图层",toggle_overlay)
	habitat_button=toolbar_button(bar,"生态分布",toggle_habitats)
	toolbar_button(bar,"推演 8 小时",manual_advance)
	bar.add_child(place_picker)
	place_picker.add_item("全国视角")
	for city in scenario.cities: place_picker.add_item("%s · %s" % [Places.LABELS[city[3]], city[0]])
	place_picker.item_selected.connect(jump)
	town_button=toolbar_button(bar,"游历"+str(scenario.cities[0][0]),visit_selected)
	toolbar_button(bar,"察看此地",func(): open_country(.023))
	bar.add_child(seed_input)
	seed_input.min_value=1
	seed_input.max_value=999999
	seed_input.value=190
	toolbar_button(bar,"生成",regenerate)
	toolbar_button(bar,"随机",func(): seed_input.value=randi_range(1,999999); regenerate())
	if not campaign_scene.is_empty():
		toolbar_button(bar,"势力经营",func(): get_tree().change_scene_to_file(campaign_scene))
	stack.add_child(habitat_key)
	habitat_key.add_theme_constant_override("separation",12)
	for kind in HabitatAtlas.COLORS:
		var entry:=HBoxContainer.new()
		var swatch:=ColorRect.new()
		swatch.color=HabitatAtlas.COLORS[kind]
		swatch.custom_minimum_size=Vector2(13,12)
		swatch.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		swatch.mouse_filter=Control.MOUSE_FILTER_IGNORE
		entry.add_child(swatch)
		var label:=Label.new()
		label.text=HabitatAtlas.LABELS[kind]
		entry.add_child(label)
		habitat_key.add_child(entry)
	habitat_key.hide()

	var bottom=PanelContainer.new()
	bottom.theme=theme_local
	bottom.add_theme_stylebox_override("panel",style)
	layer.add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bottom.offset_left=14
	bottom.offset_top=-83
	bottom.offset_bottom=-12
	var reports=VBoxContainer.new()
	bottom.add_child(reports)
	var heading=Label.new()
	heading.text="各地天候　　滚轮深入地面 · 双击地名游历 · 双击地表定位"
	heading.add_theme_font_size_override("font_size",14)
	heading.modulate=Color("#c7d6c4")
	reports.add_child(heading)
	var locations=HBoxContainer.new()
	reports.add_child(locations)
	for id in report_indices:
		var b=toolbar_button(locations,scenario.cities[id][0],jump.bind(id+1))
		b.flat=true
		var reading=Label.new()
		reading.add_theme_font_size_override("font_size",14)
		locations.add_child(reading)
		report_labels.append(reading)

func jump(index:int) -> void:
	place_picker.select(index)
	if index==0:
		focus=Vector3.ZERO
		distance=123
		yaw=0
		pitch=1.04
	else:
		var city=scenario.cities[index-1]
		focus=relief.lonlat(city[1],city[2])
		distance=6. if city[3]<Places.Rank.COUNTY else 16.
		pitch=.76
	update_reports()

func camera_update(weight:float=1.0) -> void:
	view_focus=view_focus.lerp(focus,weight)
	view_distance=lerpf(view_distance,distance,weight)
	view_yaw=lerp_angle(view_yaw,yaw,weight)
	view_pitch=lerpf(view_pitch,pitch,weight)
	var center:=view_focus
	center.y=maxf(center.y,relief.elevation(center.x,center.z))
	cam.position=center+Vector3(0,sin(view_pitch),cos(view_pitch)).rotated(Vector3.UP,view_yaw)*view_distance
	cam.position.y=maxf(cam.position.y,relief.elevation(cam.position.x,cam.position.z)+.5)
	cam.look_at(center)
	var lat=34.-center.z/2.4
	map_scale.measure(cam,center,Vector2(111320.*cos(deg_to_rad(lat))/2.8,111320./2.4))

func _unhandled_input(event:InputEvent) -> void:
	if district!=null or country!=null or not trip.is_empty(): return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT and event.double_click:
			var closest_label:=-1
			var closest_pixels:=22.
			for i in scenario.cities.size():
				var anchor=labels[i].global_position
				if not labels[i].visible or cam.is_position_behind(anchor): continue
				var pixels:=cam.unproject_position(anchor).distance_to(event.position)
				if pixels<closest_pixels:
					closest_pixels=pixels
					closest_label=i
			if closest_label>=0:
				visit(closest_label)
				get_viewport().set_input_as_handled()
				return
			inspect_land(event.position)
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:
			var hit = terrain_hit(event.position)
			if hit != null and place_picker.selected<=0 and view_distance<distance*1.6:
				focus=focus.lerp(hit,.18)
				focus.y=relief.elevation(focus.x,focus.z)
			distance*=.82
			if distance<=4.4: open_country(distance)
			get_viewport().set_input_as_handled()
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN: distance=minf(140,distance/.85)
	if event is InputEventMouseMotion:
		if event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			var pan=Vector3(-event.relative.x,0,-event.relative.y).rotated(Vector3.UP,yaw)*distance*.0015
			focus.x=clampf(focus.x+pan.x,-83,83)
			focus.z=clampf(focus.z+pan.z,-47,47)
			focus.y=relief.elevation(focus.x,focus.z)
			select_free_view()
		elif event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
			yaw-=event.relative.x*.008
			pitch=clampf(pitch+event.relative.y*.005,.42,1.45)

func inspect_land(screen_pos:Vector2) -> void:
	var hit = terrain_hit(screen_pos)
	if hit==null: return
	focus=hit
	distance=minf(distance,24.)
	select_free_view()
	update_reports()

func select_free_view() -> void:
	place_picker.select(-1)
	place_picker.text="自由视角"

func terrain_hit(screen_pos:Vector2) -> Variant:
	var origin=cam.project_ray_origin(screen_pos)
	var ray=cam.project_ray_normal(screen_pos)
	if ray.y>=-.01: return null
	var last=origin
	for step in 480:
		var p=origin+ray*float(step)*.5
		if abs(p.x)<=84 and abs(p.z)<=48 and p.y<=relief.elevation(p.x,p.z):
			for i in 6:
				var mid:Vector3=(last+p)*.5
				if mid.y>relief.elevation(mid.x,mid.z): last=mid
				else: p=mid
			return p
		last=p
	return null

func open_country(map_distance:float) -> void:
	if country!=null or district!=null or not trip.is_empty(): return
	for item in get_children():
		if item is Node3D and item.visible and item!=cam:
			country_hidden.append(item)
			item.hide()
	atlas_ui.hide()
	country=preload("res://atlas/country.gd").new()
	add_child(country)
	country.closed.connect(close_country)
	country.visit_requested.connect(visit_from_country)
	country.advance_requested.connect(manual_advance)
	country.season_requested.connect(change_season)
	country.pause_requested.connect(toggle_clock)
	country.build(relief,Vector2(focus.x,focus.z),map_distance,yaw,pitch,int(seed_input.value),title_font,scenario.cities)
	atmosphere.environment=country.atmosphere
	present_country(0.)

func present_country(dt:float) -> void:
	var p:Vector2=country.land.to_map(country.center)
	var w=climate.sample_at(p.x,p.y)
	country.present(dt,w,season,fposmod(atmosphere_time+10.,24.),automatic,SKIES[w.kind])

func visit_from_country(index:int) -> void:
	visit(index)
	if district!=null:
		if country.walking_into_town:
			var offset:Vector2=country.target-country.places.coordinates[index]
			district.target=Vector3(offset.x,2.,offset.y)
			district.heading=country.heading
			district.walk_at_focus()
		else:
			district.select_view(4)
			if country.zooming_into_town:
				var offset:Vector2=country.target-country.places.coordinates[index]
				district.target=Vector3(offset.x,district.land.height_at(offset.x,offset.y)+2.,offset.y)
				district.radius=clampf(country.radius*.74,15.,1800.)
				district.elevation=country.elevation
			district.heading=country.heading
			district.refresh_camera()

func zoom_out_of_district() -> void:
	continue_in_country(Vector2(district.target.x,district.target.z),false,2850.)

func district_boundary(offset:Vector2,walking:bool) -> void:
	continue_in_country(offset,walking,district.radius)

func continue_in_country(offset:Vector2,walking:bool,metres:float) -> void:
	var angle:float=district.heading
	var tilt:float=district.elevation
	return_to_map()
	if country==null:
		var city=scenario.cities[district_index]
		focus=relief.lonlat(city[1],city[2])
		open_country(.085)
	country.target=country.places.coordinates[district_index]+offset
	country.center=country.target
	country.radius=metres
	country.view_radius=metres
	country.heading=angle
	country.elevation=clampf(tilt,.12,1.48)
	country.on_foot=false
	country.sailing=false
	country.boat.hide()
	if walking: country.toggle_foot()
	country.update_help()
	present_country(0.)

func close_country() -> void:
	if country==null: return
	var p:Vector2=country.land.to_map(country.target)
	focus=Vector3(p.x,relief.elevation(p.x,p.y),p.y)
	distance=6.
	yaw=country.heading
	pitch=clampf(country.elevation,.42,1.45)
	select_free_view()
	country.active=false
	country.controls.hide()
	country.hide()
	country.queue_free()
	country=null
	for item in country_hidden: item.show()
	country_hidden.clear()
	atmosphere.environment=env
	cam.current=true
	atlas_ui.show()
	camera_update()
	update_reports()

func toggle_overlay() -> void:
	if showing_habitats: toggle_habitats()
	analysis_layer.visible=not analysis_layer.visible
	overlay_button.text="隐藏天气图层" if analysis_layer.visible else "显示天气图层"
	overlay_button.tooltip_text="蓝色为降水，浅白为积雪，灰黄为雾区。"
	update_reports()

func build_habitat_map() -> void:
	habitats=HabitatAtlas.new()
	add_child(habitats)
	habitats.build(relief,int(seed_input.value))
	relief.material.set_shader_parameter("show_habitats",true)

func toggle_habitats() -> void:
	if analysis_layer.visible:
		analysis_layer.hide()
		overlay_button.text="显示天气图层"
	showing_habitats=not showing_habitats
	if showing_habitats and habitats==null: build_habitat_map()
	relief.material.set_shader_parameter("show_habitats",showing_habitats)
	habitat_key.visible=showing_habitats
	habitat_button.text="收起生态分布" if showing_habitats else "生态分布"
	update_reports()

func toggle_clock() -> void:
	automatic=not automatic
	cycle_button.text="暂停推演" if automatic else "继续推演"

func apply_season() -> void:
	relief.material.set_shader_parameter("pasture",Color(TURF[season]))
	relief.material.set_shader_parameter("meadow",Color(TURF[season]).lightened(.33))
	relief.material.set_shader_parameter("winter",1.0 if season==3 else 0.0)
	ecology.canopy.set_shader_parameter("tint",Color(LEAF[season]))
	ecology.flowers.visible=season in [0,1]

func change_season() -> void:
	season=(season+1)%4
	calendar=0
	apply_season()
	climate.advance(0.,season)
	update_reports()

func manual_advance() -> void:
	for step in 8: advance_time(1.)
	update_reports()

func advance_time(dt:float) -> void:
	atmosphere_time+=dt
	calendar+=dt
	if calendar>=SEASON_HOURS:
		calendar-=SEASON_HOURS
		season=(season+1)%4
		apply_season()
	climate.advance(dt,season)

func update_reports() -> void:
	for i in scenario.cities.size():
		var is_city:bool=scenario.cities[i][3]>=Places.Rank.COUNTY
		var selected:=place_picker.selected==i+1
		var range_limit:=55. if is_city else 9.
		labels[i].visible=selected or view_distance<range_limit or scenario.cities[i][0] in scenario.overview_places
		if not labels[i].visible: continue
		var name_text:String="%s · %s" % [Places.LABELS[scenario.cities[i][3]], scenario.cities[i][0]] if selected else scenario.cities[i][0]
		if analysis_layer.visible:
			var p:=labels[i].position
			name_text+=" · "+SKIES[climate.sample_at(p.x,p.z).kind]
		labels[i].text=name_text
	for i in report_indices.size():
		var p=labels[report_indices[i]].position
		var w=climate.sample_at(p.x,p.z)
		report_labels[i].text="%s %d°　" % [SKIES[w.kind],roundi(w.temp)]
	town_button.text="游历"+str(scenario.cities[visit_destination()][0])
	var local=climate.sample_at(focus.x,focus.z)
	var place="地图中心"
	if place_picker.selected>0: place=scenario.cities[place_picker.selected-1][0]
	status.text="山河舆图　　%s · %02d 时　／　%s　 %s　%d°C　 湿度 %d%%　 风速 %.1f m/s" % [SEASONS[season],(climate.hours+10)%24,place,SKIES[local.kind],roundi(local.temp),roundi(local.humidity*100.),local.wind.length()]
	if analysis_layer.visible: status.text+="　　 蓝 · 降水　 白 · 积雪　 黄灰 · 雾"
	if showing_habitats:
		var biome:String=habitats.sample(Vector2(focus.x,focus.z))
		status.text+="　｜　此地 · "+str(HabitatAtlas.LABELS[biome])

func precipitation(local:Dictionary) -> void:
	var close_view=view_distance<43
	var new_sky:int=local.kind
	if sky!=new_sky:
		sky=new_sky
		var snow=sky==4
		rain.gravity=Vector3(0,-1.6 if snow else -14.,0)
		rain.initial_velocity_min=.9 if snow else 7.0
		rain.initial_velocity_max=1.7 if snow else 10.0
		rain.mesh.size=Vector2(.042,.046) if snow else Vector2(.022,.26)
		drop_material.set_shader_parameter("snow",snow)
		rain.restart()
	rain.emitting=close_view and sky in [2,4]
	var wind:Vector2=local.wind
	var slant=wind.normalized()*.25
	rain.direction=Vector3(slant.x,-1,slant.y).normalized()
	rain.position=view_focus+Vector3.UP*5.5
	var opacity=clampf(.22+local.precip*.52,.22,.74)
	drop_material.set_shader_parameter("opacity",opacity)
	drop_material.set_shader_parameter("lean",slant.dot(Vector2(cam.global_basis.x.x,cam.global_basis.x.z)))

func _process(dt:float) -> void:
	time+=dt
	if not trip.is_empty():
		progress_journey(dt)
		if district!=null: return
	elif automatic:
		advance_time(dt*HOURS_PER_SECOND)
	if district!=null:
		var city=scenario.cities[district_index]
		var pos=relief.lonlat(city[1],city[2])
		var w=climate.sample_at(pos.x,pos.z)
		district.set_road_conditions(w.kind,travel_day())
		district.present(dt,w,SEASONS[season],SKIES[w.kind],fposmod(atmosphere_time+10.,24.))
		return
	if country!=null:
		present_country(dt)
		return
	if not (view_focus.is_equal_approx(focus) and is_equal_approx(view_distance,distance) and absf(angle_difference(view_yaw,yaw))<.00001 and is_equal_approx(view_pitch,pitch)):
		camera_update(1.-exp(-13.*dt))
	var local=climate.sample_at(view_focus.x,view_focus.z)
	var near_weight=1.-smoothstep(22.,78.,view_distance)
	var veil:float=local.fog*near_weight
	env.fog_density=lerpf(env.fog_density,.0011+veil*.055,minf(1.,dt*2.))
	env.background_color=Color("#bfced2").lerp(Color("#899aa5"),near_weight*local.cloud*.62)
	var solar=0.5+0.5*cos((atmosphere_time+10.0-14.0)*TAU/24.)
	light.light_energy=.76+.30*solar-near_weight*local.cloud*.32
	light.light_color=Color("#e0d5c2").lerp(Color("#fff2db"),solar)
	clouds.set_shader_parameter("clock_hours",atmosphere_time)
	clouds.set_shader_parameter("opacity",lerpf(.50,.13,near_weight))
	precipitation(local)
	ecology.animate(time,dt,local.cloud)
	report_timer-=dt
	if report_timer<=0.:
		report_timer=.5
		update_reports()









func nearest_city(point:Vector3)->int:
	var best:=0
	for i in labels.size():
		if labels[i].position.distance_squared_to(point)<labels[best].position.distance_squared_to(point):
			best=i
	return best

func visit_selected()->void:
	visit(visit_destination())

func visit_destination()->int:
	if place_picker.selected<0: return nearest_city(focus)
	return maxi(0,place_picker.selected-1)

func visit(index:int,receipt:String="")->void:
	if district!=null or index<0 or index>=scenario.cities.size(): return
	district_index=index
	var city=scenario.cities[index]
	var pos=relief.lonlat(city[1],city[2])
	hidden_during_visit.clear()
	if country!=null:
		country.active=false
		country.controls.hide()
	for item in get_children():
		if item is Node3D and item.visible and item!=cam:
			hidden_during_visit.append(item)
			item.hide()
	atlas_ui.hide()
	district=preload("res://atlas/district.gd").new()
	add_child(district)
	district.closed.connect(return_to_map)
	district.zoomed_out.connect(zoom_out_of_district)
	district.crossed_boundary.connect(district_boundary)
	district.depart_requested.connect(start_journey)
	district.advance_requested.connect(manual_advance)
	district.season_requested.connect(change_season)
	district.build(city[0],int(seed_input.value)+index*173,relief.metres_at(pos.x,pos.z),title_font,city[3])
	if country!=null: district.return_button.text="返回郊野"
	atmosphere.environment=district.atmosphere
	var w=climate.sample_at(pos.x,pos.z)
	district.setup_roads(roads,w.kind,travel_day(),receipt)
	district.present(0,w,SEASONS[season],SKIES[w.kind],fposmod(atmosphere_time+10.,24.))

func travel_day()->int:
	return floori((atmosphere_time+10.)/24.)

func start_journey(destination:String)->void:
	if district==null or not trip.is_empty(): return
	var quote:Dictionary=roads.quote(district.town_name,destination,district.road_kind,travel_day())
	if quote.is_empty(): return
	arrival_index=scenario.cities.find(roads.sites[destination])
	trip=quote
	travelled=0
	travel_ticks=0.
	return_to_map()
	if country!=null: close_country()
	atlas_ui.hide()
	travel_ui.show()
	var start:=labels[district_index].position
	var end:=labels[arrival_index].position
	focus=start
	distance=clampf(2.8+start.distance_to(end)*1.25,2.8,75.)
	pitch=1.04
	draw_itinerary(start,end)
	camera_update()
	show_travel_progress()

func draw_itinerary(start:Vector3,end:Vector3)->void:
	var strip:=SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode=BaseMaterial3D.CULL_DISABLED
	ink.albedo_color=Color("#f8c36e")
	strip.set_material(ink)
	var lateral:=(end-start).cross(Vector3.UP).normalized()*distance*.0015
	var segments:=maxi(2,ceili(start.distance_to(end)/.12))
	for i in range(segments+1):
		var point:=start.lerp(end,float(i)/segments)
		for side in [-1.,1.]:
			var vertex:Vector3=point+lateral*side
			vertex.y=relief.elevation(vertex.x,vertex.z)+.042
			strip.add_vertex(vertex)
	itinerary.mesh=strip.commit()
	itinerary.show()

func show_travel_progress()->void:
	travel_status.text="%s → %s　已行 %d / %d 小时" % [trip.origin,trip.destination,travelled,trip.hours]

func progress_journey(dt:float)->void:
	# Spread long journeys over frames. Weather, snow and the calendar still advance hourly.
	travel_ticks+=dt*clampf(float(trip.hours)/2.,2.,60.)
	var steps:=mini(2,mini(floori(travel_ticks),int(trip.hours)-travelled))
	for step in steps: advance_time(1.)
	travel_ticks-=steps
	travelled+=steps
	if travelled>=trip.hours:
		finish_journey(true)
		return
	var progress:=clampf((travelled+minf(travel_ticks,1.))/float(trip.hours),0.,1.)
	focus=labels[district_index].position.lerp(labels[arrival_index].position,progress)
	focus.y=relief.elevation(focus.x,focus.z)
	camera_update()
	show_travel_progress()

func finish_journey(arrived:bool)->void:
	if trip.is_empty(): return
	var landing:=arrival_index if arrived else district_index
	var note:=roads.receive(trip) if arrived else "已折返%s，已过 %d 小时，乡货未交割。" % [trip.origin,travelled]
	trip={}
	itinerary.hide()
	travel_ui.hide()
	jump(landing+1)
	camera_update()
	visit(landing,note)

func return_to_map()->void:
	if district==null: return
	atmosphere.environment=env
	district.hide()
	remove_child(district)
	district.queue_free()
	district=null
	for item in hidden_during_visit: item.show()
	hidden_during_visit.clear()
	if country!=null:
		country.active=true
		country.controls.show()
		country.camera.current=true
		atmosphere.environment=country.atmosphere
		present_country(0.)
		return
	cam.current=true
	atlas_ui.show()
	camera_update()
	update_reports()

