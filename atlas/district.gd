extends Node3D

signal closed
signal zoomed_out
signal crossed_boundary(offset:Vector2,walking:bool)
signal depart_requested(destination:String)
signal advance_requested
signal season_requested
const Places = preload("res://atlas/settlement_catalog.gd")
const EYE_HEIGHT = 1.68
const WALK_SPEED = 1.45
var land=preload("res://atlas/district_land.gd").new()
var nature=preload("res://atlas/local_nature.gd").new()
var camera:=Camera3D.new()
var walker:=CharacterBody3D.new()
var townsfolk=preload("res://atlas/townsfolk.gd").new()
var lamp:=DirectionalLight3D.new()
var atmosphere:=Environment.new()
var dome:=MeshInstance3D.new()
var sky_surface:=ShaderMaterial.new()
var rain:=CPUParticles3D.new()
var rain_material:=ShaderMaterial.new()
var last_kind:=-1
var elapsed_climate:=1.
var heading:=0.
var elevation:=.22
var radius:=72.
var target:=Vector3(0,6,40)
var view_target:=Vector3.ZERO
var view_radius:=72.
var view_heading:=0.
var view_elevation:=.22
var on_foot:=false
var selection:=0
var elapsed:=0.
var town_name:=""
var town_rank:=Places.Rank.COUNTY
var caption:=Label.new()
var instructions:=Label.new()
var viewpoint:=OptionButton.new()
var controls:=CanvasLayer.new()
var return_button:Button
var map_scale=preload("res://atlas/scale_bar.gd").new()
var last_report:Dictionary={}
var road_book
var road_panel:=VBoxContainer.new()
var destination_picker:=OptionButton.new()
var quote_label:=Label.new()
var receipt_label:=Label.new()
var road_kind:=-1
var road_day:=-1
var depart:=Button.new()

func build(name_value:String,seed_value:int,altitude:float,font:Font,rank:int=-1)->void:
	town_name=name_value
	town_rank=Places.tier(name_value) if rank < 0 else rank
	add_child(land)
	land.build(seed_value,altitude)
	preload("res://atlas/city_architecture.gd").new().build(self,seed_value,town_name,land,town_rank)
	add_child(nature)
	nature.build(seed_value)
	add_child(townsfolk)
	townsfolk.build(town_name,land,town_rank)
	make_bridge()
	add_child(lamp)
	lamp.light_color=Color("#fff0d4")
	lamp.rotation_degrees=Vector3(-35,-32,0)
	lamp.shadow_enabled=true
	lamp.directional_shadow_max_distance=230
	lamp.shadow_bias=.045
	var shell=SphereMesh.new()
	shell.radius=6400
	shell.height=12800
	shell.radial_segments=48
	shell.rings=24
	dome.mesh=shell
	sky_surface.shader=preload("res://atlas/district_sky.gdshader")
	sky_surface.set_shader_parameter("panorama",preload("res://atlas/surfaces/day_sky.hdr"))
	dome.material_override=sky_surface
	dome.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)
	atmosphere.background_mode=Environment.BG_COLOR
	atmosphere.background_color=Color("#b9c7c8")
	atmosphere.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color=Color("#d0d8de")
	atmosphere.ambient_light_energy=.53
	atmosphere.fog_enabled=true
	atmosphere.fog_density=.00034
	atmosphere.fog_light_color=Color("#b2c0c6")
	camera.environment=null
	camera.far=8200
	camera.near=.09
	camera.fov=58
	add_child(camera)
	camera.current=true
	add_child(walker)
	walker.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
	walker.collision_layer=0
	walker.collision_mask=1
	var body_shape=CapsuleShape3D.new()
	body_shape.radius=.28
	body_shape.height=1.65
	var collision=CollisionShape3D.new()
	collision.shape=body_shape
	collision.position.y=.84
	walker.add_child(collision)
	var drop=QuadMesh.new()
	rain_material.shader=preload("res://atlas/precipitation.gdshader")
	drop.material=rain_material
	rain.mesh=drop
	rain.amount=700
	rain.emitting=false
	rain.lifetime=2.3
	rain.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents=Vector3(8,2,9)
	rain.local_coords=false
	add_child(rain)
	build_ui(font)
	select_view(1)

func make_bridge()->void:
	var z:=-65.
	var x:float=land.river_x(z)
	var bridge_mat=StandardMaterial3D.new()
	bridge_mat.albedo_color=Color("#90785e")
	var mesh=BoxMesh.new()
	var deck=MeshInstance3D.new()
	deck.mesh=mesh
	deck.material_override=bridge_mat
	deck.scale=Vector3(78,.45,5.4)
	deck.position=Vector3(x,-.15,z)
	add_child(deck)
	for i in range(-3,4):
		for sign_z in [-1,1]:
			var post=MeshInstance3D.new()
			post.mesh=mesh
			post.material_override=bridge_mat
			post.scale=Vector3(.32,5.1,.32)
			post.position=Vector3(x+i*10.,-1.6,z+2.65*sign_z)
			add_child(post)

func build_ui(font:Font)->void:
	add_child(controls)
	controls.add_child(map_scale)
	map_scale.font=font
	var panel=PanelContainer.new()
	panel.position=Vector2(16,14)
	var theme=Theme.new()
	theme.default_font=font
	theme.default_font_size=16
	var background=StyleBoxFlat.new()
	background.bg_color=Color("#172d2de9")
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: background.set_content_margin(side,10)
	panel.theme=theme
	panel.add_theme_stylebox_override("panel",background)
	controls.add_child(panel)
	var rows=VBoxContainer.new()
	panel.add_child(rows)
	rows.add_child(caption)
	var bar=HBoxContainer.new()
	rows.add_child(bar)
	bar.add_child(viewpoint)
	var rural:=town_rank<Places.Rank.COUNTY
	var places=["村口" if rural else "南门楼","村集" if town_rank==Places.Rank.VILLAGE else "市集",Places.LANDMARKS[town_rank],"河堤","聚落俯瞰","南郊田庄","郊野全景","林缘观兽","草甸观鸟"]
	for title in places: viewpoint.add_item(title)
	viewpoint.item_selected.connect(select_view)
	var roads_button:=Button.new()
	roads_button.text="驿路"
	roads_button.pressed.connect(func(): road_panel.visible=not road_panel.visible)
	bar.add_child(roads_button)
	for info in [["街上步行",street],["俯瞰",overview],["推演 8 小时",advance_requested.emit],["换季",season_requested.emit],["返回全国",leave]]:
		var button=Button.new()
		button.text=info[0]
		if info[0]=="返回全国": return_button=button
		button.pressed.connect(info[1])
		bar.add_child(button)
	rows.add_child(instructions)
	instructions.add_theme_font_size_override("font_size",14)
	rows.add_child(road_panel)
	var route_bar:=HBoxContainer.new()
	road_panel.add_child(route_bar)
	route_bar.add_child(destination_picker)
	destination_picker.item_selected.connect(func(_id:int): refresh_quote())
	depart.text="启程"
	route_bar.add_child(depart)
	depart.pressed.connect(func(): depart_requested.emit(destination_picker.get_item_text(destination_picker.selected)))
	road_panel.add_child(quote_label)
	road_panel.hide()
	rows.add_child(receipt_label)
	receipt_label.hide()

func setup_roads(book,kind:int,day:int,receipt:String)->void:
	road_book=book
	for place in book.neighbors[town_name]:
		destination_picker.add_item(place)
	depart.disabled=destination_picker.item_count == 0
	if depart.disabled: quote_label.text="此地暂无驿路"
	set_road_conditions(kind,day)
	var stock:int=book.received.get(town_name,0)
	receipt_label.text=receipt if receipt!="" else ("本地共收乡货 %d 批" % stock if stock>0 else "")
	receipt_label.visible=receipt_label.text!=""

func set_road_conditions(kind:int,day:int)->void:
	if kind==road_kind and day==road_day: return
	road_kind=kind
	road_day=day
	refresh_quote()

func refresh_quote()->void:
	if not road_book or destination_picker.selected<0: return
	var info:Dictionary=road_book.quote(town_name,destination_picker.get_item_text(destination_picker.selected),road_kind,road_day)
	quote_label.text="约 %d 公里 · %s · 行程 %d 小时" % [info.km,["晴","多云","雨","雾","雪"][road_kind],info.hours]
	if info.cargo!="": quote_label.text+="　随行乡货　%s 1 批" % info.cargo

func leave()->void:
	closed.emit()

func select_view(i:int)->void:
	selection=i
	viewpoint.select(i)
	on_foot=false
	match i:
		0:
			target=Vector3(0,5.4,41)
			radius=39.
			heading=-.22
			elevation=.185
		1:
			target=Vector3(8.,1.4,4.1)
			radius=15.
			heading=1.35
			elevation=.18
		2:
			target=Vector3(0,4,-34)
			radius=28.
			heading=.38
			elevation=.26
		3:
			target=Vector3(land.river_x(-65),0,-65)
			radius=95.
			heading=1.1
			elevation=.29
		4:
			target=Vector3(0,2,0)
			radius=230.
			heading=.49
			elevation=.78
		5:
			target=Vector3(-31,land.height_at(-31,392)+2.,392)
			radius=84.
			heading=-.3
			elevation=.34
		6:
			target=Vector3(0,12,0)
			radius=1640.
			heading=-.35
			elevation=.63
		7:
			target=Vector3(-37,1,85)
			radius=16.
			heading=-.55
			elevation=.23
		8:
			target=Vector3(-19,2.3,65)
			radius=23.
			heading=1.08
			elevation=.30
	refresh_camera()

func street()->void:
	var starting=Vector3(0,0,65)
	match selection:
		1: starting=Vector3(14,0,5)
		2: starting=Vector3(0,0,-13)
		3: starting=Vector3(land.river_x(-65)-36,0,-65)
		5: starting=Vector3(-31,0,392)
		7: starting=Vector3(-36,0,93)
		8: starting=Vector3(-14,0,62)
	heading=-PI/2 if selection==3 else 0.
	start_walk(starting)

func start_walk(point:Vector3)->void:
	walker.position=point
	walker.position.y=walk_height(point.x,point.z)
	elevation=.065
	on_foot=true
	refresh_camera()

func walk_at_focus()->void:
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=(walker.get_child(0) as CollisionShape3D).shape
	query.collision_mask=1
	query.exclude=[walker.get_rid()]
	for ring in 12:
		for i in (1 if ring==0 else 12):
			var d:=Vector2.from_angle(TAU*i/12.)*ring*1.8
			var p:=target+Vector3(d.x,0,d.y)
			p.y=walk_height(p.x,p.z)
			if p.y< -1.: continue
			query.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*.84)
			if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
				start_walk(p)
				return
	street()

func overview()->void:
	if on_foot:
		target=walker.position+Vector3.UP*3.
		elevation=.54
		radius=65.
		on_foot=false
		refresh_camera()
	else: select_view(4)

func walk_height(x:float,z:float)->float:
	var bed:float=land.height_at(x,z)
	if absf(z+65.)<2.65 and absf(x-land.river_x(-65.))<39.:
		return maxf(.08,bed)
	return bed

func refresh_camera(weight:float=1.)->void:
	var back=Vector3(sin(heading),0,cos(heading))
	if on_foot:
		camera.position=walker.position+Vector3.UP*EYE_HEIGHT
		camera.look_at(camera.global_position-back*cos(elevation)+Vector3.UP*sin(elevation))
	else:
		view_target=view_target.lerp(target,weight)
		view_radius=lerpf(view_radius,radius,weight)
		view_heading=lerp_angle(view_heading,heading,weight)
		view_elevation=lerpf(view_elevation,elevation,weight)
		back=Vector3(sin(view_heading),0,cos(view_heading))
		camera.position=view_target+(back*cos(view_elevation)+Vector3.UP*sin(view_elevation))*view_radius
		camera.position.y=maxf(camera.position.y,walk_height(camera.position.x,camera.position.z)+1.35)
		camera.look_at(view_target)
		map_scale.measure(camera,view_target,Vector2.ONE)
	map_scale.visible=not on_foot
	instructions.text="步行 · 视线 1.68 米　 WASD 行走 / Shift 跑动 / 右键环视 / Esc 返回" if on_foot else "滚轮缩放 · 左键平移 · 右键环视 · WASD 移动 · Esc 返回"

func _physics_process(dt:float)->void:
	if not is_visible_in_tree(): return
	var input=Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	if input.length_squared()==0: return
	input=input.normalized()
	var dir=Vector3(input.x,0,input.y).rotated(Vector3.UP,heading)
	if on_foot:
		var old=walker.position
		walker.velocity=dir*(4.5 if Input.is_physical_key_pressed(KEY_SHIFT) else WALK_SPEED)
		walker.move_and_slide()
		if abs(walker.position.x)>land.LIMIT or abs(walker.position.z)>land.LIMIT:
			crossed_boundary.emit(Vector2(walker.position.x,walker.position.z),true)
			return
		if walk_height(walker.position.x,walker.position.z)<-1.:
			walker.position=old
		walker.position.y=walk_height(walker.position.x,walker.position.z)
	else:
		translate_target(dir*dt*maxf(4.,radius*.42))
	if on_foot: refresh_camera()

func translate_target(delta:Vector3)->void:
	target+=delta
	if absf(target.x)>land.LIMIT or absf(target.z)>land.LIMIT:
		crossed_boundary.emit(Vector2(target.x,target.z),false)
		return
	target.y=land.height_at(target.x,target.z)+2.5

func _unhandled_input(event:InputEvent)->void:
	if not is_visible_in_tree(): return
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		leave()
		return
	if event is InputEventMouseMotion:
		if event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
			heading-=event.relative.x*.004
			elevation=clampf(elevation+event.relative.y*(.004 if not on_foot else -.004),-.75 if on_foot else .06,1.45)
		elif (event.button_mask&MOUSE_BUTTON_MASK_LEFT) and not on_foot:
			translate_target(Vector3(-event.relative.x,0,-event.relative.y).rotated(Vector3.UP,heading)*radius*.0014)
		else: return
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP and not on_foot:
			if radius<=5.1: walk_at_focus()
			else: radius=maxf(5.,radius*.82)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			if on_foot: overview()
			elif radius>=2300.:
				get_viewport().set_input_as_handled()
				zoomed_out.emit()
				return
			else: radius=minf(2300.,radius/.82)
		else: return
	else: return
	if on_foot: refresh_camera()
	if is_inside_tree(): get_viewport().set_input_as_handled()

func present(dt:float,weather:Dictionary,season_name:String,weather_name:String,hour:float=10.)->void:
	elapsed+=dt
	if not on_foot and not (view_target.is_equal_approx(target) and is_equal_approx(view_radius,radius) and absf(angle_difference(view_heading,heading))<.00001 and is_equal_approx(view_elevation,elevation)):
		refresh_camera(1.-exp(-15.*dt))
	nature.wildlife.hour=hour
	nature.animate(elapsed,dt)
	townsfolk.animate(elapsed,hour)
	elapsed_climate+=dt
	if elapsed_climate>=.5:
		var season_index:=["春","夏","秋","冬"].find(season_name)
		nature.set_climate(season_index,weather)
		land.set_woodland_season(season_index)
		elapsed_climate=0.
	land.ground_material.set_shader_parameter("snow",weather.snow)
	land.ground_material.set_shader_parameter("wet",weather.wetness)
	land.ground_material.set_shader_parameter("dry",1.-weather.humidity)
	var daylight:=smoothstep(-.14,.28,cos((hour-12.)*TAU/24.))
	lamp.light_energy=lerpf(.12,lerpf(1.12,.58,weather.cloud),daylight)
	lamp.light_color=Color("#8daacb").lerp(Color("#fff0d4"),daylight)
	atmosphere.ambient_light_energy=lerpf(.29,.53,daylight)
	atmosphere.fog_light_color=Color("#3a4d60").lerp(Color("#b2c0c6"),daylight)
	sky_surface.set_shader_parameter("daylight",daylight)
	atmosphere.fog_density=.00047+.0019*weather.fog+.00035*weather.precip
	sky_surface.set_shader_parameter("overcast",weather.cloud)
	dome.position=camera.position
	atmosphere.fog_sky_affect=.15
	atmosphere.adjustment_enabled=true
	atmosphere.adjustment_saturation=1.-weather.cloud*.16
	rain.position=camera.position+Vector3.UP*5.-camera.global_basis.z*3.
	var snowy=weather.kind==4
	if last_kind!=weather.kind:
		last_kind=weather.kind
		rain.mesh.size=Vector2(.024,.027) if snowy else Vector2(.011,.20)
		rain.gravity=Vector3(0,-1.5 if snowy else -11.,0)
		rain.initial_velocity_min=.6 if snowy else 6.
		rain.initial_velocity_max=1.4 if snowy else 8.
		rain_material.set_shader_parameter("snow",snowy)
		rain.restart()
	rain.emitting=(snowy or weather.kind==2) and (on_foot or radius<200.)
	rain.direction=Vector3(weather.wind.x*.055,-1,weather.wind.y*.055).normalized()
	rain_material.set_shader_parameter("opacity",clampf(.22+weather.precip*.45,.22,.68))
	var mode="地面步行" if on_foot else "%d 米视距" % roundi(radius)
	caption.text="%s · %s　　%s · %02d 时 · %s　%d°C　｜　%s" % [Places.LABELS[town_rank],town_name,season_name,floori(hour),weather_name,roundi(weather.temp),mode]
	if selection==1:
		caption.text+="　开市" if townsfolk.on_shift("摊主",hour) else "　收市"





