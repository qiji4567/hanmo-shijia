extends Node3D

var street_purse:Dictionary={"coins":12}

const SEASONS = ["春", "夏", "秋", "冬"]
const SKIES = ["晴", "多云", "雨", "雾", "雪"]
const Almanac = preload("res://atlas/almanac.gd")
const CountryEcology = preload("res://atlas/country_ecology.gd")
const CountryLand = preload("res://atlas/country_land.gd")
const LEAF = ["#75a85a","#386941","#ba783d","#afbdad"]
const Places = preload("res://atlas/settlement_catalog.gd")
const Census = preload("res://atlas/census.gd")
const Scenario = preload("res://framework/atlas_scenario.gd")
const HanScenario = preload("res://atlas/han_scenario.gd")
const MapCamera = preload("res://atlas/map_camera.gd")
const GamePause = preload("res://atlas/game_pause.gd")

@export var scenario: Scenario = HanScenario.new()
@export_file("*.tscn") var campaign_scene: String

var report_indices: Array[int] = []
const HOURS_PER_SECOND = 0.5

var relief = preload("res://atlas/relief.gd").new()
var climate = preload("res://atlas/regional_weather.gd").new()
const WorldWeather = preload("res://atlas/world_weather.gd")
var global_weather := WorldWeather.new()
var ecology
var map_surface := Node3D.new()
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
var calendar := 10.0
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
var field_picker := OptionButton.new()
var occurrence_panel
var showing_habitats := false
const HabitatAtlas = preload("res://atlas/habitat_atlas.gd")
var title_font := SystemFont.new()
var pause_overlay := GamePause.new()
var district
var country
var country_hidden: Array[Node3D] = []
var district_index := 0
var atlas_ui := CanvasLayer.new()
var atlas_chart = preload("res://atlas/constellation_view.gd").new()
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
var ride
var ride_button:Button
var short_ride:=false
var short_ride_progress:=0.
var short_ride_home:=-1
var planet
var planet_hidden:Array[Node3D]=[]
var previous_camera:Camera3D
var globe_shortcut:=CanvasLayer.new()
var globe_button:=Button.new()
var trail_overlay=preload("res://atlas/footprint_overlay.gd").new()
var trail_refresh:=0.
var global_ground:=false
var country_globe_zoom:=false
var country_entry_pending:=false
var planet_entry_pending:=false
var planet_return_ground:Dictionary={}
var footprints:Array[PackedVector2Array]=[]
var following_feet:=false
var foot_km:=0.0
var last_foot:=Vector2.ZERO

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
	pause_overlay.font=title_font
	add_child(pause_overlay)
	add_child(map_surface)
	map_surface.add_child(terrain)
	map_surface.add_child(markers)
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
	Almanac.install_sky(env)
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
	cloud_layer.position.y=17.8
	cloud_layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map_surface.add_child(cloud_layer)
	var overlay=ShaderMaterial.new()
	overlay.shader=preload("res://atlas/weather_overlay.gdshader")
	overlay.render_priority=2
	analysis_layer.material_override=overlay
	analysis_layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	analysis_layer.visible=false
	map_surface.add_child(analysis_layer)
	hud()
	add_child(globe_shortcut)
	trail_overlay.atlas=self
	trail_overlay.font=title_font
	globe_shortcut.add_child(trail_overlay)
	globe_shortcut.add_child(globe_button)
	globe_button.text="地球全景  M"
	globe_button.add_theme_font_override("font",title_font)
	globe_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	globe_button.offset_left=-159
	globe_button.offset_right=-18
	globe_button.offset_top=-103
	globe_button.offset_bottom=-69
	globe_button.pressed.connect(open_planet)
	CountryEcology.prepare_assets()
	regenerate()
	camera_update()
	for arg in OS.get_cmdline_user_args():
		if arg=="--luoyang-street":
			for i in scenario.cities.size():
				if scenario.cities[i][0]=="洛阳":
					visit(i)
					district.select_view(11)
					district.set_clean_view(true)
					break
			break
		if arg=="--luoyang-dusk" or arg=="--luoyang-rain-night":
			for i in scenario.cities.size():
				if scenario.cities[i][0]=="洛阳":
					visit(i)
					apply_cinematic_slice("dusk" if arg=="--luoyang-dusk" else "rain_night")
					district.set_clean_view(true)
					break
			break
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
	atmosphere_time=0.0
	calendar=Almanac.term_at(calendar) * Almanac.TERM_HOURS + 10.0
	climate.setup(relief,number,season,Almanac.term_at(calendar))
	global_weather.fronts.seed = number
	sky=-1
	relief.material.set_shader_parameter("weather_map",climate.texture)
	relief.material.set_shader_parameter("weather_ready",1.0)
	relief.material.set_shader_parameter("soil_map",climate.soil_texture)
	clouds.set_shader_parameter("weather_map",climate.texture)
	analysis_layer.material_override.set_shader_parameter("weather_map",climate.texture)
	if ecology:
		map_surface.remove_child(ecology)
		ecology.queue_free()
	ecology=preload("res://atlas/ecology.gd").new()
	map_surface.add_child(ecology)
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
	layer.add_child(atlas_chart)
	atlas_chart.setup(cam,title_font,func(_mode:int): camera_update(0.))
	layer.add_child(map_scale)
	map_scale.font=title_font
	var theme_local=Theme.new()
	theme_local.default_font=title_font
	theme_local.default_font_size=16
	add_child(travel_ui)
	travel_ui.hide()
	map_surface.add_child(itinerary)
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
	ride_button=toolbar_button(trip_bar,"上马骑行",toggle_journey_ride)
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
	var header:=HBoxContainer.new()
	stack.add_child(header)
	header.add_child(status)
	header.add_child(atlas_chart.selector)
	toolbar_button(header,"俯冲到地面",func(): dive_from_planet(player_location()))
	var bar=HBoxContainer.new()
	stack.add_child(bar)
	bar.add_child(Almanac.menu(set_term,change_season))
	cycle_button=toolbar_button(bar,"暂停推演",toggle_clock)
	overlay_button=toolbar_button(bar,"显示天气图层",toggle_overlay)
	habitat_button=toolbar_button(bar,"生态分布",toggle_habitats)
	toolbar_button(bar,"推演 8 小时",manual_advance)
	bar.add_child(place_picker)
	place_picker.add_item("国家 · " + Census.realm_title(scenario.cities))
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
	habitat_key.add_child(field_picker)
	field_picker.item_selected.connect(enter_field_site)
	toolbar_button(habitat_key,"物种记录",show_occurrences)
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
	country_entry_pending=false
	planet_entry_pending=false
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
	view_distance=MapCamera.ease_distance(view_distance,distance,weight)
	view_yaw=lerp_angle(view_yaw,yaw,weight)
	view_pitch=lerpf(view_pitch,pitch,weight)
	var latitude:=deg_to_rad(34.-view_focus.z/2.4)
	var metres_x:=CountryLand.DEG_M*cos(latitude)/2.8
	var metres_z:=CountryLand.DEG_M/2.4
	var handoff:=country_entry_distance(view_focus.z)
	var wide:=smoothstep(handoff*1.12,handoff*3.5,view_distance)
	# The overview exaggerates relief. Near the regional view its axes converge
	# to the local Jacobian of the same sinusoidal metre projection as CountryLand.
	var height_scale:=lerpf(relief.METRES_PER_UNIT/metres_x,1.,wide)
	var skew:=view_focus.x*tan(latitude)*PI/(180.*2.4)*(1.-wide)
	var depth_scale:=lerpf(metres_z/metres_x,1.,wide)
	map_surface.basis=Basis(Vector3.RIGHT,Vector3.UP*height_scale,Vector3(skew,0.,depth_scale))
	for label in labels: label.global_basis=Basis.IDENTITY
	if habitats!=null:
		for marker in habitats.stations.get_children(): marker.global_basis=Basis.IDENTITY
	var center:=map_surface.to_global(view_focus)
	cam.position=center+Vector3(0,sin(view_pitch),cos(view_pitch)).rotated(Vector3.UP,view_yaw)*view_distance
	var below:=map_surface.to_local(cam.position)
	cam.position.y=maxf(cam.position.y,(relief.elevation(below.x,below.z)+.5)*height_scale)
	cam.look_at(center)
	map_scale.measure(cam,center,Vector2(metres_x,metres_z/depth_scale))
	atlas_chart.aim_camera()
	map_scale.visible=atlas_chart.mode==0

func _unhandled_input(event:InputEvent) -> void:
	if occurrence_panel!=null and occurrence_panel.visible: return
	var overview := planet==null and district==null and country==null and trip.is_empty()
	if GamePause.is_escape(event):
		get_viewport().set_input_as_handled()
		if overview and atlas_chart.mode>0:
			atlas_chart.choose(0)
		else:
			pause_overlay.pause_game()
		return
	if not overview: return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT and event.double_click:
			if showing_habitats:
				var site_index:int = habitats.stations.pick(cam,event.position)
				if site_index >= 0:
					enter_field_site(site_index+1)
					get_viewport().set_input_as_handled()
					return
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
			planet_entry_pending=false
			var threshold:=country_entry_distance(focus.z)
			distance=minf(distance,maxf(threshold,distance*MapCamera.STEP))
			if distance<=threshold:
				country_entry_pending=true
				enter_country_if_ready()
			get_viewport().set_input_as_handled()
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			country_entry_pending=false
			if distance>=138.:
				yaw=0.
				pitch=MapCamera.ORBIT_PITCH_MAX
				planet_entry_pending=true
				enter_planet_if_ready()
			else: distance=minf(140,distance/MapCamera.STEP)
			get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion:
		if event.button_mask&(MOUSE_BUTTON_MASK_LEFT|MOUSE_BUTTON_MASK_RIGHT): planet_entry_pending=false
		if event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			var pan:=map_surface.basis.inverse()*MapCamera.ground_drag(cam,event.relative,view_distance)
			focus.x=clampf(focus.x+pan.x,-83,83)
			focus.z=clampf(focus.z+pan.z,-47,47)
			focus.y=relief.elevation(focus.x,focus.z)
			select_free_view()
		elif event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
			if atlas_chart.mode>0: atlas_chart.drag(event.relative)
			else:
				yaw-=event.relative.x*MapCamera.LOOK_SENSITIVITY
				pitch=clampf(pitch+event.relative.y*MapCamera.LOOK_SENSITIVITY,MapCamera.ORBIT_PITCH_MIN,MapCamera.ORBIT_PITCH_MAX)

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
	var origin:=map_surface.to_local(cam.project_ray_origin(screen_pos))
	var ray:=map_surface.basis.inverse()*cam.project_ray_normal(screen_pos)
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

static func country_entry_distance(z:float)->float:
	return MapCamera.MAX_ALTITUDE/(111195.08/2.8*cos(deg_to_rad(34.-z/2.4)))

func enter_country_if_ready()->void:
	if country_entry_pending and view_distance<=country_entry_distance(view_focus.z)*1.07:
		var destination:=Vector2(focus.x,focus.z)
		var start_distance:=view_distance
		var target_distance:=distance
		focus=view_focus
		yaw=view_yaw
		pitch=view_pitch
		open_country(start_distance)
		if country!=null:
			country.radius=target_distance*country.land.scale_m.x
			country.target=country.land.from_map(destination)
			atlas_chart.copy_view_to(country.chart)

func enter_planet_if_ready()->void:
	if planet_entry_pending and view_distance>=133. and absf(angle_difference(view_yaw,0.))<.003 and absf(view_pitch-MapCamera.ORBIT_PITCH_MAX)<.003:
		var latitude:=deg_to_rad(34.-view_focus.z/2.4)
		var reference_range:=view_distance*111195.08*cos(latitude)/2.8
		open_planet(true,coordinates(Vector2(view_focus.x,view_focus.z)),reference_range)

func open_country(map_distance:float, world_location:Variant=null, from_globe:bool=false, radius_metres:float=0.) -> void:
	if country!=null or district!=null or not trip.is_empty(): return
	country_entry_pending=false
	planet_entry_pending=false
	for item in get_children():
		if item is Node3D and item.visible and item!=cam:
			country_hidden.append(item)
			item.hide()
	atlas_ui.hide()
	global_ground=world_location!=null
	country_globe_zoom=from_globe or global_ground
	var point:=Vector2(focus.x,focus.z) if not global_ground else map_point(world_location)
	country=preload("res://atlas/planet_countryside.gd").new() if global_ground else preload("res://atlas/country.gd").new()
	country.overhead_view=country_globe_zoom
	country.connects_to_globe=country_globe_zoom
	add_child(country)
	country.closed.connect(close_country)
	country.crossed_atlas_border.connect(cross_ground_border.bind(country.get_instance_id()),CONNECT_DEFERRED)
	country.rebase_requested.connect(rebase_country.bind(country.get_instance_id()),CONNECT_DEFERRED)
	country.visit_requested.connect(visit_from_country)
	country.advance_requested.connect(manual_advance)
	country.season_requested.connect(change_season)
	country.term_requested.connect(set_term)
	country.pause_requested.connect(toggle_clock)
	country.build(relief,point,map_distance,yaw,pitch,int(seed_input.value),title_font,[] if global_ground else scenario.cities,radius_metres)
	country.road_view.setup(country.land,country.places,[] if global_ground else scenario.routes)
	country.exit_radius=MapCamera.MAX_ALTITUDE if country_globe_zoom else MapCamera.MAX_ALTITUDE*1.09
	atmosphere.environment=country.atmosphere
	present_country(0.)

func cross_ground_border(point:Vector2,source_id:int)->void:
	if country==null or country.get_instance_id()!=source_id or planet!=null or district!=null: return
	var walking:bool=country.on_foot
	var heading:float=country.heading
	var tilt:float=country.elevation
	var metres:float=country.radius
	var rendered_metres:float=country.view_radius
	var globe_zoom:=country_globe_zoom
	var overhead:bool=country.overhead_view
	var alignment:float=country.globe_alignment
	var sky_view=country.chart
	var entering_world:=not global_ground
	var center_map:Vector2=country.land.to_map(country.center)
	var inspection:float=country.inspection_height
	var rendered_inspection:float=country.view_inspection_height
	var flight_pitch:float=country.flight_elevation
	var drift:Vector2=country.flight_weather.drift
	close_country(false)
	var location:=coordinates(point)
	if entering_world: open_country(0.,location,true,rendered_metres)
	else:
		focus=relief.lonlat(location.x,location.y)
		open_country(0.,null,globe_zoom,rendered_metres)
	country.radius=metres
	if walking: country.toggle_foot()
	country.heading=heading
	country.elevation=tilt
	country.inspection_height=inspection
	country.view_inspection_height=rendered_inspection
	country.flight_elevation=flight_pitch
	country.flight_weather.drift=drift
	if not walking: country.center=country.land.from_map(center_map)
	country.overhead_view=overhead
	country.globe_alignment=alignment
	sky_view.copy_view_to(country.chart)
	present_country(0.)

func rebase_country(source_id:int)->void:
	if country==null or global_ground or country.get_instance_id()!=source_id: return
	country.rebase_pending=false
	if planet!=null or district!=null: return
	var point:Vector2=country.land.to_map(country.center)
	if absf(point.x)>=83.95 or absf(point.y)>=47.95: return
	country.rebase(point,scenario.routes)
	present_country(0.)

func weather_on_globe(location:Vector2,hours:float) -> Dictionary:
	var p := map_point(location)
	var altitude:float = relief.world_metres(p.x,p.y)
	if absf(p.x)<83.95 and absf(p.y)<47.95:
		var local:Dictionary = climate.sample_at(p.x,p.y)
		var reference := global_weather.sample(location,hours,altitude,altitude<0.)
		local["climate"] = reference.climate
		local["marine"] = reference.marine
		return local
	return global_weather.sample(location,hours,altitude,altitude<0.)

func present_country(dt:float) -> void:
	var p:Vector2=country.land.to_map(country.center)
	if global_ground:
		var location:=coordinates(p)
		var local_hour:=fposmod(calendar+(location.x-103.)/15.,24.)
		var marine:bool = country.land.is_marine(country.center.x,country.center.y)
		var w := global_weather.sample(location,calendar,relief.world_metres(p.x,p.y),marine)
		country.present(dt,w,posmod(season+(2 if location.y<0 else 0),4),local_hour,automatic,WorldWeather.caption(w))
		return
	var w=climate.sample_at(p.x,p.y)
	add_almanac(w,34.0-p.y/2.4,103.0+p.x/2.8)
	var reference := global_weather.sample(coordinates(p),calendar,relief.metres_at(p.x,p.y),country.land.is_marine(country.center.x,country.center.y))
	w["climate"] = reference.climate
	w["marine"] = reference.marine
	country.present(dt,w,season,fposmod(atmosphere_time+10.,24.),automatic,WorldWeather.caption(w))

func visit_from_country(index:int) -> void:
	country.stop_dive()
	var offset:Vector2=country.center-country.places.coordinates[index]
	var at_town:bool=country.places.distance_to_place(country.center,index)<=140.
	visit(index)
	if district==null: return
	if at_town:
		district.target=Vector3(offset.x,district.land.height_at(offset.x,offset.y)+country.subject_height,offset.y)
		district.heading=country.heading
		district.elevation=country.elevation
		if country.on_foot:
			if not district.walk_at_focus(true): district.radius=5.
			district.elevation=country.elevation if district.on_foot else country.flight_elevation
			district.flight_elevation=country.flight_elevation
			district.inspection_height=country.inspection_height
			district.view_inspection_height=country.view_inspection_height
		else:
			district.radius=clampf(country.view_radius,4.,district.zoom_limit())
		district.camera.fov=country.camera.fov
		country.chart.copy_view_to(district.chart)
		district.refresh_camera()
	else:
		district.select_view(4)

func zoom_out_of_district() -> void:
	continue_in_country(Vector2(district.target.x,district.target.z),false,district.view_radius)

func district_boundary(offset:Vector2,walking:bool) -> void:
	continue_in_country(offset,walking,district.view_radius)

func continue_in_country(offset:Vector2,walking:bool,metres:float) -> void:
	var rendered_offset:=offset if walking else Vector2(district.view_target.x,district.view_target.z)
	var zoom_goal:float=district.radius
	var angle:float=district.heading if walking else district.view_heading
	var tilt:float=district.elevation if walking else district.view_elevation
	var eye:float=district.inspection_height
	var rendered_eye:float=district.view_inspection_height
	var flight_angle:float=district.flight_elevation
	var sky_view=district.chart
	return_to_map()
	if country==null:
		var city=scenario.cities[district_index]
		focus=relief.lonlat(city[1],city[2])
		open_country(.085)
	country.target=country.places.coordinates[district_index]+offset
	country.center=country.places.coordinates[district_index]+rendered_offset
	country.radius=zoom_goal
	country.view_radius=metres
	country.heading=angle
	country.elevation=tilt
	country.on_foot=false
	country.sailing=false
	country.boat.hide()
	if walking:
		country.toggle_foot()
		country.elevation=tilt
		country.inspection_height=eye
		country.flight_elevation=flight_angle
		country.view_inspection_height=rendered_eye
	sky_view.copy_view_to(country.chart)
	country.update_help()
	present_country(0.)

func close_country(show_globe:bool=true) -> void:
	if country==null: return
	var p:Vector2=country.land.to_map(country.target)
	var return_to_planet:=country_globe_zoom
	var from_zoom:bool=country.radius>=country.exit_radius
	if from_zoom: p=country.land.to_map(country.center)
	var sky_view=country.chart
	if return_to_planet and show_globe:
		planet_return_ground={"point":coordinates(p),"radius":minf(country.radius,country.exit_radius*.95),"heading":country.heading,"tilt":country.elevation,"walking":country.on_foot,"global":global_ground}
	global_ground=false
	country_globe_zoom=false
	if absf(p.x)<84. and absf(p.y)<48.: focus=Vector3(p.x,relief.elevation(p.x,p.y),p.y)
	distance=maxf(country.view_radius/country.land.scale_m.x,country_entry_distance(p.y)) if from_zoom and not return_to_planet else 6.
	yaw=country.orbit_heading()
	var rendered_pitch:float=asin(clampf(country.camera.basis.z.y,-1.,1.)) if from_zoom and country.chart.mode==0 else country.orbit_pitch()
	pitch=clampf(rendered_pitch,MapCamera.ORBIT_PITCH_MIN,MapCamera.ORBIT_PITCH_MAX)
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
	if from_zoom and show_globe: sky_view.copy_view_to(atlas_chart)
	camera_update()
	update_reports()
	if return_to_planet and show_globe:
		open_planet(true,coordinates(p),MapCamera.MAX_ALTITUDE if from_zoom else 0.)

static func coordinates(point:Vector2)->Vector2:
	return Vector2(wrapf(103.+point.x/2.8,-180.,180.),34.-point.y/2.4)

static func map_point(location:Vector2)->Vector2:
	return Vector2((location.x-103.)*2.8,(34.-location.y)*2.4)

func player_location()->Vector2:
	if district!=null:
		var p:Vector3=district.walker.position if district.on_foot else district.target
		return coordinates(district.land.region.to_map(district.land.region_center+Vector2(p.x,p.z)))
	if country!=null: return coordinates(country.land.to_map(country.target))
	return coordinates(Vector2(focus.x,focus.z))

func record_footstep()->void:
	var walking:bool=(district.on_foot and district.inspection_height>=MapCamera.EYE_HEIGHT) if district!=null else (
		country!=null and country.on_foot and country.inspection_height>=MapCamera.EYE_HEIGHT)
	if not walking:
		following_feet=false
		return
	var point:=player_location()
	if not following_feet:
		following_feet=true
		last_foot=point
		if footprints.size()>=128: footprints.pop_front()
		footprints.append(PackedVector2Array([point]))
		return
	var delta:=Vector2(wrapf(point.x-last_foot.x,-180.,180.)*cos(deg_to_rad(point.y)),point.y-last_foot.y)
	var km:=delta.length()*111.195
	if km<.002: return
	last_foot=point
	foot_km+=km
	var path:=footprints[-1]
	if path.size()>=4096:
		var reduced:=PackedVector2Array()
		for i in range(0,path.size(),2): reduced.append(path[i])
		path=reduced
	path.append(point)
	footprints[-1]=path

func _input(event:InputEvent)->void:
	if occurrence_panel!=null and occurrence_panel.visible:
		if GamePause.is_escape(event):
			occurrence_panel.hide()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_M,KEY_V]:
		if get_viewport().gui_get_focus_owner() is LineEdit: return
		if not trip.is_empty() or (district!=null and district.has_modal()): return
		get_viewport().set_input_as_handled()
		if event.physical_keycode==KEY_V:
			if planet!=null: planet.chart.toggle_sky()
			elif district!=null: district.chart.toggle_sky()
			elif country!=null: country.chart.toggle_sky()
			else: atlas_chart.toggle_sky()
		elif planet!=null: close_planet()
		else: open_planet()

func open_planet(from_wheel:bool=false,location:Variant=null,altitude:float=0.)->void:
	if planet!=null or not trip.is_empty(): return
	if district!=null and district.has_modal(): return
	country_entry_pending=false
	planet_entry_pending=false
	var start:Vector2=player_location() if location==null else location
	previous_camera=get_viewport().get_camera_3d()
	for item in get_children():
		if item is Node3D and item.visible:
			planet_hidden.append(item)
			item.hide()
	atlas_ui.hide()
	if district!=null:
		district.controls.hide()
		district.set_physics_process(false)
	if country!=null: country.controls.hide()
	globe_shortcut.hide()
	planet=preload("res://atlas/planet_view.gd").new()
	if district!=null: planet.origin_caption="%s · 出发地"%district.town_name
	add_child(planet)
	planet.closed.connect(close_planet)
	planet.land_requested.connect(land_from_planet)
	planet.dive_requested.connect(dive_from_planet)
	planet.forecast_at = weather_on_globe
	planet.advance_requested.connect(func():
		manual_advance()
		planet.set_calendar(calendar))
	planet.build(start,calendar,title_font,footprints,foot_km,from_wheel,altitude)
	if from_wheel:
		atlas_chart.copy_view_to(planet.chart)
		planet.update_camera()

func close_planet(restore_ground:bool=true)->void:
	if planet==null: return
	remove_child(planet)
	planet.queue_free()
	planet=null
	for item in planet_hidden: item.show()
	planet_hidden.clear()
	if previous_camera: previous_camera.current=true
	if district!=null:
		district.controls.visible=not district.clean_view
		district.set_physics_process(true)
	elif country!=null: country.controls.show()
	else: atlas_ui.show()
	globe_shortcut.show()
	if not planet_return_ground.is_empty():
		var state:=planet_return_ground
		planet_return_ground={}
		if restore_ground:
			if not state.global: focus=relief.lonlat(state.point.x,state.point.y)
			open_country(0.,state.point if state.global else null,true,state.radius)
			if state.walking: country.toggle_foot()
			country.heading=state.heading
			country.elevation=state.tilt
			country.move_camera()

func land_from_planet(location:Vector2,through_zoom:bool)->void:
	var sky_view=planet.chart if planet!=null else null
	close_planet(false)
	following_feet=false
	if district!=null: return_to_map()
	if country!=null: close_country(false)
	var p:=map_point(location)
	var in_campaign:=absf(p.x)<83.95 and absf(p.y)<47.95
	if in_campaign:
		focus=relief.lonlat(location.x,location.y)
		select_free_view()
		distance=6.
		camera_update()
		update_reports()
	if through_zoom:
		yaw=0.
		pitch=.86
	open_country(.024,null if in_campaign else location,through_zoom,MapCamera.MAX_ALTITUDE if through_zoom else 0.)
	if sky_view!=null and through_zoom:
		sky_view.copy_view_to(country.chart)
		country.select_sky(country.chart.mode)

func dive_from_planet(location:Vector2)->void:
	land_from_planet(location,true)
	if country!=null: country.start_dive()

func toggle_overlay() -> void:
	if showing_habitats: toggle_habitats()
	analysis_layer.visible=not analysis_layer.visible
	overlay_button.text="隐藏天气图层" if analysis_layer.visible else "显示天气图层"
	overlay_button.tooltip_text="蓝色为降水，浅白为积雪，灰黄为雾区。"
	update_reports()

func show_occurrences() -> void:
	if occurrence_panel==null:
		var layer := CanvasLayer.new()
		layer.layer=20
		add_child(layer)
		occurrence_panel=preload("res://atlas/occurrence_panel.gd").new()
		layer.add_child(occurrence_panel)
		occurrence_panel.build(title_font)
		occurrence_panel.closed.connect(occurrence_panel.hide)
		occurrence_panel.locate_requested.connect(locate_occurrence)
	occurrence_panel.show()

func locate_occurrence(location:Vector2) -> void:
	occurrence_panel.hide()
	var point:=map_point(location)
	if absf(point.x)>84. or absf(point.y)>48.:
		open_planet(false,location)
		return
	focus=relief.lonlat(location.x,location.y)
	distance=7.
	select_free_view()
	camera_update()
	update_reports()

func enter_field_site(index:int) -> void:
	if not showing_habitats or index < 1 or index > habitats.stations.points.size(): return
	focus = habitats.stations.points[index-1]
	select_free_view()
	field_picker.select(0)
	open_country(.0015)

func build_habitat_map() -> void:
	habitats=HabitatAtlas.new()
	map_surface.add_child(habitats)
	habitats.build(relief,int(seed_input.value))
	habitats.stations.build(habitats,relief,title_font)
	field_picker.clear()
	field_picker.add_item("前往生境观察点")
	for title in habitats.stations.titles: field_picker.add_item(title)
	relief.material.set_shader_parameter("show_habitats",true)

func toggle_habitats() -> void:
	if analysis_layer.visible:
		analysis_layer.hide()
		overlay_button.text="显示天气图层"
	showing_habitats=not showing_habitats
	if showing_habitats and habitats==null: build_habitat_map()
	relief.material.set_shader_parameter("show_habitats",showing_habitats)
	habitat_key.visible=showing_habitats
	habitats.visible=showing_habitats
	habitat_button.text="收起生态分布" if showing_habitats else "生态分布"
	update_reports()

func toggle_clock() -> void:
	automatic=not automatic
	cycle_button.text="暂停推演" if automatic else "继续推演"

func apply_season() -> void:
	var pasture := Color(Almanac.GRASS[Almanac.term_at(calendar)])
	relief.material.set_shader_parameter("pasture",pasture)
	relief.material.set_shader_parameter("meadow",pasture.lightened(.33))
	relief.material.set_shader_parameter("winter",1.0 if season==3 else 0.0)
	ecology.canopy.set_shader_parameter("tint",Color(LEAF[season]))
	ecology.flowers.visible=season in [0,1]

func change_season() -> void:
	set_term(((season+1)%4)*6)

func set_term(index:int) -> void:
	if index < 0 or index >= Almanac.TERMS.size() or index == Almanac.term_at(calendar): return
	var current_day := floori(calendar/24.0)
	var days_forward := posmod(index*Almanac.TERM_DAYS-posmod(current_day,360),360)
	calendar += days_forward*24.0
	season=floori(float(index)/6.0)
	apply_season()
	climate.advance(0.,season,index)
	update_reports()

func manual_advance() -> void:
	for step in 8: advance_time(1.)
	update_reports()

func advance_time(dt:float) -> void:
	atmosphere_time+=dt
	var previous_term := Almanac.term_at(calendar)
	calendar+=dt
	var next_term := Almanac.term_at(calendar)
	if previous_term != next_term:
		season=floori(float(next_term)/6.0)
		apply_season()
	climate.advance(dt,season,next_term)

func add_almanac(weather:Dictionary,latitude:float,longitude:float) -> void:
	weather.merge(Almanac.sample(calendar,latitude,longitude),true)
	weather["term_caption"] = Almanac.summary(calendar)

func update_reports() -> void:
	for i in scenario.cities.size():
		var is_city:bool=scenario.cities[i][3]>=Places.Rank.COUNTY
		var selected:=place_picker.selected==i+1
		var range_limit:=55. if is_city else 9.
		labels[i].visible=selected or view_distance<range_limit or scenario.cities[i][0] in scenario.overview_places
		if not labels[i].visible: continue
		var name_text:String="%s · %s · %s" % [Places.LABELS[scenario.cities[i][3]], scenario.cities[i][0], Census.format_realm(Census.realm_km2(scenario.cities[i][3], scenario.cities[i][0]))] if selected else scenario.cities[i][0]
		if analysis_layer.visible:
			var p:=labels[i].position
			name_text+=" · "+SKIES[climate.sample_at(p.x,p.z).kind]
		labels[i].text=name_text
		if showing_habitats and habitats.stations.overlaps_city(cam,labels[i]):
			labels[i].hide()
	for i in report_indices.size():
		var p=labels[report_indices[i]].position
		var w=climate.sample_at(p.x,p.z)
		report_labels[i].text="%s %d°　" % [SKIES[w.kind],roundi(w.temp)]
	town_button.text="游历"+str(scenario.cities[visit_destination()][0])
	var local=climate.sample_at(focus.x,focus.z)
	var place="国家 · " + Census.realm_title(scenario.cities)
	var realm_text := Census.nation_caption("", Census.realm_title(scenario.cities))
	if place_picker.selected>0:
		var chosen:Array = scenario.cities[place_picker.selected-1]
		place=chosen[0]
		realm_text = "%s · %s　辖区 %s" % [Places.LABELS[chosen[3]], chosen[0], Census.format_realm(Census.realm_km2(chosen[3], chosen[0]))]
	status.text="山河舆图　　%s · %02d 时　／　%s　 %s　%d°C　 湿度 %d%%　 风速 %.1f m/s　｜　%s" % [Almanac.summary(calendar),(climate.hours+10)%24,place,SKIES[local.kind],roundi(local.temp),roundi(local.humidity*100.),local.wind.length(),realm_text]
	if analysis_layer.visible: status.text+="　　 蓝 · 降水　 白 · 积雪　 黄灰 · 雾"
	if showing_habitats:
		var biome:String=habitats.sample(Vector2(focus.x,focus.z))
		status.text+="　｜　此地 · "+str(HabitatAtlas.LABELS[biome])

func precipitation(local:Dictionary) -> void:
	var close_view=view_distance<43
	var new_sky:=WorldWeather.precipitation_kind(local)
	rain.position=cam.position-cam.global_basis.z*5.+Vector3.UP*(1.6 if new_sky==4 else 4.8)
	if sky!=new_sky:
		sky=new_sky
		var snow=sky==4
		rain.gravity=Vector3(0,-.26 if snow else -14.,0)
		rain.emission_box_extents=Vector3(7.,3.,7.) if snow else Vector3(9.,1.7,8.)
		rain.preprocess=1.1 if snow else 0.
		rain.initial_velocity_min=.9 if snow else 7.0
		rain.initial_velocity_max=1.7 if snow else 10.0
		rain.mesh.size=Vector2(.042,.046) if snow else Vector2(.022,.26)
		drop_material.set_shader_parameter("snow",snow)
		rain.restart()
	rain.emitting=close_view and sky in [2,4]
	var wind:Vector2=local.wind
	var slant=wind.normalized()*.25
	rain.direction=Vector3(slant.x,-1,slant.y).normalized()
	var opacity=lerpf(.67 if sky==4 else .22,.91 if sky==4 else .74,local.precip)
	drop_material.set_shader_parameter("opacity",opacity)
	drop_material.set_shader_parameter("lean",slant.dot(Vector2(cam.global_basis.x.x,cam.global_basis.x.z)))

func _process(dt:float) -> void:
	if occurrence_panel!=null and occurrence_panel.visible: return
	if planet!=null: return
	globe_shortcut.visible=trip.is_empty() and ride==null and (district==null or (not district.clean_view and not district.has_modal()))
	record_footstep()
	if not footprints.is_empty():
		trail_refresh-=dt
		if trail_refresh<=0.:
			trail_overlay.queue_redraw()
			trail_refresh=.12
	time+=dt
	if ride!=null and short_ride:
		progress_short_ride(dt)
		if ride!=null: return
	if not trip.is_empty():
		progress_journey(dt)
		if ride!=null:
			present_ride(dt)
			return
		if district!=null: return
	elif automatic:
		advance_time(dt*HOURS_PER_SECOND)
	if district!=null:
		var city=scenario.cities[district_index]
		var pos=relief.lonlat(city[1],city[2])
		var w=climate.sample_at(pos.x,pos.z)
		add_almanac(w,city[2],city[1])
		district.set_road_conditions(w.kind,travel_day())
		district.present(dt,w,SEASONS[season],WorldWeather.caption(w),fposmod(atmosphere_time+10.,24.))
		return
	if country!=null:
		present_country(dt)
		return
	if not (view_focus.is_equal_approx(focus) and is_equal_approx(view_distance,distance) and absf(angle_difference(view_yaw,yaw))<.00001 and is_equal_approx(view_pitch,pitch)):
		camera_update(1.-exp(-13.*dt))
	enter_country_if_ready()
	if country!=null: return
	enter_planet_if_ready()
	if planet!=null: return
	var local=climate.sample_at(view_focus.x,view_focus.z)
	var near_weight=1.-smoothstep(22.,78.,view_distance)
	var veil:float=local.fog*near_weight
	env.fog_density=lerpf(env.fog_density,.00045+veil*.009,minf(1.,dt*3.))
	env.fog_aerial_perspective=.18
	var heavens := Almanac.sample(calendar,34.0-view_focus.z/2.4,103.0+view_focus.x/2.8)
	Almanac.illuminate(env,light,heavens,local.cloud)
	env.ambient_light_energy+=(1.-float(heavens.daylight))*.075
	Almanac.set_sky_position(env,view_distance*30000.*sin(view_pitch))
	atlas_chart.present(heavens)
	atlas_chart.aim_camera()
	clouds.set_shader_parameter("clock_hours",atmosphere_time)
	clouds.set_shader_parameter("opacity",lerpf(.24,.065,near_weight))
	clouds.set_shader_parameter("daylight",heavens.daylight)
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
	following_feet=false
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
	district.weather_origin=CountryLand.project(Vector2(pos.x,pos.z))
	district.land.bind_region(relief,Vector2(pos.x,pos.z),int(seed_input.value))
	if country!=null: district.flight_weather.drift=country.flight_weather.drift
	district.closed.connect(leave_district)
	district.relocated.connect(func(): following_feet=false)
	district.zoomed_out.connect(zoom_out_of_district)
	district.crossed_boundary.connect(district_boundary)
	district.depart_requested.connect(start_journey)
	district.ride_requested.connect(start_ride_journey)
	district.short_ride_requested.connect(start_short_ride)
	district.slice_requested.connect(apply_cinematic_slice)
	district.advance_requested.connect(manual_advance)
	district.season_requested.connect(change_season)
	district.term_requested.connect(set_term)
	district.build(city[0],int(seed_input.value)+index*173,relief.metres_at(pos.x,pos.z),title_font,city[3])
	district.leisure.purse=street_purse
	if country!=null: district.return_button.text="返回郊野"
	atmosphere.environment=district.atmosphere
	var w=climate.sample_at(pos.x,pos.z)
	add_almanac(w,city[2],city[1])
	district.setup_roads(roads,w.kind,travel_day(),receipt)
	district.present(0,w,SEASONS[season],SKIES[w.kind],fposmod(atmosphere_time+10.,24.))

func travel_day()->int:
	return floori(calendar/24.)

func start_journey(destination:String)->void:
	begin_journey(destination,false)

func start_ride_journey(destination:String)->void:
	begin_journey(destination,true)

func begin_journey(destination:String,riding:bool)->void:
	if district==null or not trip.is_empty() or ride!=null: return
	var quote:Dictionary=roads.quote(district.town_name,destination,district.road_kind,travel_day())
	if quote.is_empty(): return
	arrival_index=scenario.cities.find(roads.sites[destination])
	trip=quote
	travelled=0
	travel_ticks=0.
	return_to_map()
	if country!=null: close_country(false)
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
	if riding: open_ride(false)

func toggle_journey_ride()->void:
	if trip.is_empty(): return
	if ride==null: open_ride(false)
	else: close_ride()

func start_short_ride()->void:
	if district==null or ride!=null or not trip.is_empty(): return
	short_ride=true
	short_ride_progress=0.
	short_ride_home=district_index
	var home:String=district.town_name
	var toward:String=home
	if roads.neighbors.has(home) and not roads.neighbors[home].is_empty():
		toward=roads.neighbors[home][0]
	return_to_map()
	if country!=null: close_country(false)
	atlas_ui.hide()
	travel_ui.show()
	travel_status.text="短途试骑　%s 驿道" % home
	open_ride(true,home,toward)

func open_ride(local_only:bool,from_place:String="",to_place:String="")->void:
	if ride!=null: return
	if from_place.is_empty():
		from_place=trip.origin
		to_place=trip.destination
	ride=preload("res://atlas/post_ride.gd").new()
	add_child(ride)
	ride.build(from_place,to_place,title_font,local_only,relief,scenario)
	for item in get_children():
		if item is Node3D and item!=ride and item!=cam and item.visible:
			hidden_during_visit.append(item)
			item.hide()
	atmosphere.environment=ride.atmosphere
	if ride_button!=null: ride_button.text="下马看图"
	present_ride(0.)

func close_ride()->void:
	if ride==null: return
	ride.queue_free()
	ride=null
	for item in hidden_during_visit:
		if is_instance_valid(item): item.show()
	hidden_during_visit.clear()
	atmosphere.environment=env
	cam.current=true
	if ride_button!=null: ride_button.text="上马骑行"
	if not trip.is_empty():
		camera_update()
		itinerary.show()

func present_ride(dt:float)->void:
	if ride==null: return
	var city=scenario.cities[district_index]
	var pos=relief.lonlat(city[1],city[2])
	var w=climate.sample_at(pos.x,pos.z)
	add_almanac(w,city[2],city[1])
	var along:=0. if trip.is_empty() else clampf((travelled+minf(travel_ticks,1.))/float(maxi(1,trip.hours)),0.,1.)
	if short_ride: along=short_ride_progress
	ride.set_progress(along)
	ride.present(dt,w,fposmod(atmosphere_time+10.,24.))

func progress_short_ride(dt:float)->void:
	short_ride_progress=minf(1.,short_ride_progress+dt*.12)
	present_ride(dt)
	if short_ride_progress>=1.:
		finish_short_ride()

func finish_short_ride()->void:
	if not short_ride: return
	short_ride=false
	close_ride()
	travel_ui.hide()
	var home:=short_ride_home
	short_ride_home=-1
	if home>=0: visit(home)

func apply_cinematic_slice(kind:String)->void:
	if district==null: return
	automatic=false
	cycle_button.text="继续推演"
	seek_slice_time(kind)
	district.frame_cinematic_slice(kind)
	var city=scenario.cities[district_index]
	var pos=relief.lonlat(city[1],city[2])
	var w=climate.sample_at(pos.x,pos.z)
	add_almanac(w,city[2],city[1])
	district.present(0,w,SEASONS[season],WorldWeather.caption(w),fposmod(atmosphere_time+10.,24.))

func seek_slice_time(kind:String)->void:
	var city=scenario.cities[district_index]
	var pos=relief.lonlat(city[1],city[2])
	for step in 24*40*4:
		var w=climate.sample_at(pos.x,pos.z)
		add_almanac(w,city[2],city[1])
		var hour:=fposmod(atmosphere_time+10.,24.)
		if kind=="dusk":
			if hour>=16. and hour<=18.2 and w.sun_dir.y<.02 and w.sun_dir.y>-.12:
				return
		elif w.kind==2 and w.daylight<.12 and (hour>=19. or hour<=5.):
			return
		advance_time(.25)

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
	if ride!=null:
		ride.set_progress(progress)

func finish_journey(arrived:bool)->void:
	if trip.is_empty(): return
	var landing:=arrival_index if arrived else district_index
	var note:=roads.receive(trip) if arrived else "已折返%s，已过 %d 小时，乡货未交割。" % [trip.origin,travelled]
	trip={}
	close_ride()
	itinerary.hide()
	travel_ui.hide()
	jump(landing+1)
	camera_update()
	visit(landing,note)

func leave_district()->void:
	if country==null:
		var point:Vector2=district.land.region.to_map(district.land.region_center+district.local_point())
		focus=Vector3(point.x,relief.elevation(point.x,point.y),point.y)
		return_to_map()
	else:
		continue_in_country(district.local_point(),district.on_foot,district.view_radius)

func return_to_map()->void:
	if district==null: return
	var weather_drift:Vector2=district.flight_weather.drift
	following_feet=false
	atmosphere.environment=env
	district.hide()
	remove_child(district)
	district.queue_free()
	district=null
	for item in hidden_during_visit: item.show()
	hidden_during_visit.clear()
	if country!=null:
		country.active=true
		country.flight_weather.drift=weather_drift
		country.controls.show()
		country.camera.current=true
		atmosphere.environment=country.atmosphere
		present_country(0.)
		return
	cam.current=true
	atlas_ui.show()
	camera_update()
	update_reports()

