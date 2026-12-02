extends Node3D

signal closed
signal visit_requested(index:int)
signal advance_requested
signal season_requested
signal pause_requested

const Land = preload("res://atlas/country_land.gd")
const Settlements = preload("res://atlas/country_settlement.gd")
const Ecology = preload("res://atlas/country_ecology.gd")
const Life = preload("res://atlas/country_life.gd")
const Places = preload("res://atlas/country_places.gd")
const HABITATS = {"plain":"平原田野","woodland":"林地","highland":"高山","arid":"旱地","shore":"水岸","water":"水面"}
const CELL := 512.
var land = Land.new()
var places = Places.new()
var camera := Camera3D.new()
var atmosphere := Environment.new()
var sun := DirectionalLight3D.new()
var controls := CanvasLayer.new()
var scale_bar = preload("res://atlas/scale_bar.gd").new()
var status := Label.new()
var help := Label.new()
var enter_button := Button.new()
var village_button := Button.new()
var wildlife_button := Button.new()
var foot_button := Button.new()
var pause_button := Button.new()
var target := Vector2.ZERO
var center := Vector2.ZERO
var radius := 1000.
var view_radius := 1000.
var exit_radius := 100000.
var heading := 0.
var elevation := .75
var on_foot := false
var seed_value := 190
var tiles := {}
var pending:Array[Vector2i] = []
var last_cell := Vector2i(20000000,20000000)
var detail_active := false
var city_list:Array = []
var nearby := -1
var last_season := 0
var weather:Dictionary = {}
var hud_timer := 0.
var active := true
var boat := MeshInstance3D.new()
var sailing := false
var walking_into_town := false
var zooming_into_town := false
var rain := CPUParticles3D.new()
var drop_material := ShaderMaterial.new()
var last_sky := -1
var observed:WeakRef
var subject_height := .3

func build(relief, map_point:Vector2, map_distance:float, yaw:float, pitch:float, seed_number:int, font:Font, cities:Array) -> void:
	seed_value = seed_number
	city_list = cities
	add_child(land)
	land.setup(relief,map_point,seed_value)
	target = land.from_map(map_point)
	center = target
	heading = yaw
	elevation = pitch
	radius = maxf(4.,map_distance*land.scale_m.x)
	exit_radius = 5.4*land.scale_m.x
	view_radius = radius
	add_child(places)
	places.build(land,relief,font,cities)
	var sky := Sky.new()
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = preload("res://atlas/surfaces/day_sky.hdr")
	sky.sky_material = panorama
	atmosphere.sky = sky
	atmosphere.background_mode = Environment.BG_SKY
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("#d8e0e5")
	atmosphere.fog_enabled = true
	atmosphere.fog_sky_affect = .16
	sun.rotation_degrees = Vector3(-45,-35,0)
	sun.directional_shadow_max_distance = 170.
	add_child(sun)
	camera.fov = 54.
	add_child(camera)
	camera.current = true
	boat.hide()
	add_child(boat)
	build_weather()
	build_ui(font)
	move_camera()
	land.refresh(center,view_radius)
	places.update_view(center,view_radius)

func build_ui(font:Font) -> void:
	add_child(controls)
	controls.add_child(scale_bar)
	scale_bar.font = font
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#172d2def")
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: style.set_content_margin(side,9)
	panel.add_theme_stylebox_override("panel",style)
	panel.position = Vector2(14,12)
	panel.theme = Theme.new()
	panel.theme.default_font = font
	panel.theme.default_font_size = 15
	controls.add_child(panel)
	var rows := VBoxContainer.new()
	panel.add_child(rows)
	rows.add_child(status)
	var bar := HBoxContainer.new()
	rows.add_child(bar)
	add_button(bar,foot_button,"走到地面",toggle_foot)
	add_button(bar,village_button,"到村口",find_household)
	add_button(bar,wildlife_button,"观察野物",watch_wildlife)
	add_button(bar,enter_button,"进入聚落",enter_place)
	add_button(bar,pause_button,"暂停推演",pause_requested.emit)
	add_button(bar,Button.new(),"推演 8 小时",advance_requested.emit)
	add_button(bar,Button.new(),"换季",season_requested.emit)
	add_button(bar,Button.new(),"返回舆图",closed.emit)
	rows.add_child(help)
	help.modulate = Color("#c2d4c5")
	help.add_theme_font_size_override("font_size",13)
	update_help()

func add_button(bar:Container,button:Button,title:String,action:Callable) -> void:
	button.text = title
	button.pressed.connect(action)
	bar.add_child(button)

func update_help() -> void:
	help.text = "WASD %s · Shift 加快 · 右键环视 · 滚轮后退俯瞰" % ("行舟" if sailing else "行走") if on_foot else "滚轮缩放 · 双击地表定位 · 左键平移 · 右键环视 · WASD 移动"
	foot_button.text = "回到俯瞰" if on_foot else ("登舟观水" if land.habitat_at(target.x,target.y)=="water" else "走到地面")
	scale_bar.visible = not on_foot

func toggle_foot() -> void:
	observed=null
	subject_height=.3
	if on_foot:
		on_foot = false
		sailing = false
		boat.hide()
		elevation = .55
		radius = 48.
	else:
		var place_index:int = places.nearest(target)
		if places.distance_to_place(target,place_index)<160.:
			walking_into_town = true
			visit_requested.emit(place_index)
			walking_into_town = false
			return
		# An aerial focus can land on a roof. Start the walker outside its walls.
		var tile = tiles.get(tile_at(target))
		if tile!=null and tile[0].blocks_walker(target.x,target.y):
			var road:Vector3 = tile[0].anchors.get("road",Vector3.INF)
			if road.is_finite(): target=Vector2(road.x,road.z)
		center = target
		on_foot = true
		sailing = land.habitat_at(target.x,target.y)=="water"
		if sailing:
			if not boat.mesh: build_boat()
			boat.show()
		elevation = -.07
		radius = 2.
		view_radius = radius
	move_camera()
	update_help()

func enter_place() -> void:
	var index:int = places.nearest(target)
	if index >= 0 and places.distance_to_place(target,index) <= 5000.:
		visit_requested.emit(index)

func find_household() -> void:
	var best := INF
	var closest := Vector2.ZERO
	for tile in tiles.values():
		var anchors:Dictionary = tile[0].anchors
		if anchors.is_empty(): continue
		var road := Vector2(anchors.road.x,anchors.road.z)
		var dist := road.distance_to(target)
		if dist < best:
			closest = road
			best = dist
	if best == INF: return
	look_at_site(closest,30.,-.85,.23)

func watch_wildlife() -> void:
	var best := INF
	var subject:Node3D
	var distance := 10.
	for tile in tiles.values():
		var eco = tile[1]
		for group in [eco.herd,eco.birds,eco.fish]:
			if group.is_empty(): continue
			var animal_node:Node3D = group[0].get("ring",group[0].body)
			var animal:Vector3 = animal_node.global_position
			var spot := Vector2(animal.x,animal.z)
			var d := target.distance_squared_to(spot)
			if d < best:
				best = d
				subject = animal_node
				distance = 7. if group[0].has("ring") else 10.
	if subject:
		var p:=subject.global_position
		look_at_site(Vector2(p.x,p.z),distance,-.65,.22)
		observed=weakref(subject)

func look_at_site(spot:Vector2,range_m:float,yaw:float,pitch:float) -> void:
	observed=null
	subject_height=1.3
	target = spot
	center = target
	on_foot = false
	sailing = false
	boat.hide()
	radius = range_m
	heading = yaw
	elevation = pitch
	update_help()

func build_boat() -> void:
	var b = preload("res://atlas/local_mesh_builder.gd").new()
	var timber := Color("#705439")
	for j in 8:
		var u := float(j)/8.
		var v := float(j+1)/8.
		var w := .14+.66*sin(u*PI)
		var w2 := .14+.66*sin(v*PI)
		var rise := .3*pow(absf(u*2.-1.),2)
		var rise2 := .3*pow(absf(v*2.-1.),2)
		var z := u*4.9-2.45
		var z2 := v*4.9-2.45
		for side:float in [-1.,1.]:
			var a := Vector3(side*w,rise+.33,z)
			var c := Vector3(side*w2,rise2+.33,z2)
			var foot := Vector3(side*w*.63,-.11,z)
			var end := Vector3(side*w2*.63,-.11,z2)
			b.tri(a,c,end,timber)
			b.tri(a,end,foot,timber)
			b.tube(a,c,.037,.037,timber.lightened(.18),6)
		b.tri(Vector3(-w*.63,-.10,z),Vector3(w*.63,-.10,z),Vector3(w2*.63,-.10,z2),timber)
		b.tri(Vector3(-w*.63,-.10,z),Vector3(w2*.63,-.10,z2),Vector3(-w2*.63,-.10,z2),timber)
	for z:float in [-1.15,.85]:
		b.tube(Vector3(-.66,.19,z),Vector3(.66,.19,z),.11,.11,timber.lightened(.12),4)
	boat.mesh = b.finish()
	var wood := StandardMaterial3D.new()
	wood.vertex_color_use_as_albedo = true
	wood.vertex_color_is_srgb = true
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	boat.material_override = wood

func build_weather() -> void:
	drop_material.shader = preload("res://atlas/precipitation.gdshader")
	var drop := QuadMesh.new()
	drop.material = drop_material
	rain.mesh = drop
	rain.amount = 480
	rain.lifetime = 2.
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(8,2,8)
	rain.local_coords = false
	rain.emitting = false
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)

func update_rain(local:Dictionary) -> void:
	var snowy:bool = local.kind==4
	if last_sky!=local.kind:
		last_sky = local.kind
		rain.mesh.size = Vector2(.034,.034) if snowy else Vector2(.018,.24)
		rain.gravity = Vector3(0,-1.5 if snowy else -12.,0)
		rain.initial_velocity_min = .8 if snowy else 6.
		rain.initial_velocity_max = 1.6 if snowy else 9.
		drop_material.set_shader_parameter("snow",snowy)
		rain.restart()
	rain.emitting = (snowy or local.kind==2) and view_radius<180.
	if rain.emitting:
		rain.position = camera.position-camera.global_basis.z*4.+Vector3.UP*5.
		rain.direction = Vector3(local.wind.x*.055,-1.,local.wind.y*.055).normalized()
		drop_material.set_shader_parameter("opacity",clampf(.23+local.precip*.5,.23,.7))

func tile_at(point:Vector2) -> Vector2i:
	return Vector2i((point/CELL).round())

func update_tiles() -> void:
	var show_detail := view_radius < 3800.
	var cell := tile_at(center)
	if cell != last_cell or detail_active != show_detail:
		last_cell = cell
		detail_active = show_detail
		pending.clear()
		for key:Vector2i in tiles.keys():
			if not show_detail or (key-cell).abs().x>2 or (key-cell).abs().y>2:
				for layer in tiles[key]: layer.queue_free()
				tiles.erase(key)
		if show_detail:
			for dz in range(-2,3):
				for dx in range(-2,3):
					var next := cell+Vector2i(dx,dz)
					if not tiles.has(next): pending.append(next)
			pending.sort_custom(func(a:Vector2i,b:Vector2i): return a.distance_squared_to(cell)<b.distance_squared_to(cell))
	if pending.is_empty(): return
	var key := pending.pop_front() as Vector2i
	var settlement = Settlements.new()
	var ecology = Ecology.new()
	var life = Life.new()
	for layer in [settlement,ecology,life]:
		layer.position = Vector3(key.x*CELL,0,key.y*CELL)
		add_child(layer)
	var tile_center := Vector2(key)*CELL
	var place_index:int = places.nearest(tile_center)
	var place_position = places.coordinates[place_index] if place_index>=0 else null
	settlement.build(land,key,seed_value,place_position)
	ecology.build(land,key,seed_value,settlement)
	life.build(land,key,seed_value,settlement)
	tiles[key] = [settlement,ecology,life]
	if not weather.is_empty():
		settlement.set_conditions(last_season,weather.wetness,weather.snow)

func move_target(dest:Vector2) -> void:
	observed=null
	subject_height=.3
	var geo:Vector2 = land.to_map(dest)
	var bounded := geo.clamp(Vector2(-83.95,-47.95),Vector2(83.95,47.95))
	if bounded != geo: dest=land.from_map(bounded)
	if on_foot:
		var tile = tiles.get(tile_at(dest))
		if tile != null and tile[0].blocks_walker(dest.x,dest.y): return
		if (land.habitat_at(dest.x,dest.y) == "water") != sailing: return
	target = dest
	if on_foot and not sailing:
		var index:int = places.nearest(dest)
		if places.distance_to_place(dest,index)<115. and places.distance_to_place(center,index)>=115.:
			walking_into_town = true
			visit_requested.emit(index)
			walking_into_town = false

func move_camera() -> void:
	var aim := Vector3(center.x,land.height_at(center.x,center.y)+subject_height,center.y)
	var back := Vector3(sin(heading),0,cos(heading))
	camera.near = clampf(view_radius*.00006,.07,75.)
	camera.far = maxf(12000.,view_radius*9.)
	if on_foot:
		camera.position = aim+Vector3.UP*1.38
		camera.look_at(camera.position-back*cos(elevation)+Vector3.UP*sin(elevation))
		if sailing:
			boat.position = aim-Vector3.UP*.3
			boat.rotation.y = heading
	else:
		camera.position = aim+(back*cos(elevation)+Vector3.UP*sin(elevation))*view_radius
		camera.position.y = maxf(camera.position.y,land.height_at(camera.position.x,camera.position.z)+1.68)
		camera.look_at(aim)
		scale_bar.measure(camera,aim,Vector2.ONE)

func surface_hit(pixel:Vector2) -> Variant:
	var origin := camera.project_ray_origin(pixel)
	var ray := camera.project_ray_normal(pixel)
	var dist := 1.
	var previous := 0.
	while dist < camera.far:
		var p := origin+ray*dist
		if p.y <= land.height_at(p.x,p.z):
			for step in 12:
				var mid := (previous+dist)*.5
				p = origin+ray*mid
				if p.y > land.height_at(p.x,p.z): previous=mid
				else: dist=mid
			p = origin+ray*dist
			return Vector2(p.x,p.z)
		previous = dist
		dist = dist*1.45+1.
	return null

func zoom(inward:bool, pixel:Vector2) -> void:
	if on_foot:
		if not inward: toggle_foot()
		return
	if inward:
		if radius < 1200.:
			var index:int = places.nearest(target)
			if index>=0 and places.distance_to_place(target,index)<300.:
				zooming_into_town = true
				visit_requested.emit(index)
				zooming_into_town = false
				return
		if radius <= 4.1:
			toggle_foot()
			return
		if pixel.distance_to(get_viewport().get_visible_rect().size*.5)>8.:
			var hit = surface_hit(pixel)
			if hit != null and center.distance_to(hit)<view_radius*2.: move_target(target.lerp(hit,.23))
		radius = maxf(4.,radius*.74)
	else:
		radius /= .74
		if radius >= exit_radius: closed.emit()

func _unhandled_input(event:InputEvent) -> void:
	if not active or not is_visible_in_tree(): return
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		if on_foot: toggle_foot()
		else: closed.emit()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		heading -= event.relative.x*.005
		elevation = clampf(elevation+event.relative.y*(-.004 if on_foot else .004),-1.25 if on_foot else .12,1.48)
	elif event is InputEventMouseMotion and not on_foot and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		move_target(target+Vector2(-event.relative.x,-event.relative.y).rotated(-heading)*view_radius*.0014)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom(event.button_index==MOUSE_BUTTON_WHEEL_UP,event.position)
		elif event.button_index==MOUSE_BUTTON_LEFT and event.double_click and not on_foot:
			var picked:int = places.pick(camera,event.position)
			if picked>=0: visit_requested.emit(picked)
			else:
				var hit = surface_hit(event.position)
				if hit!=null: move_target(hit)
		else: return
	else: return
	if is_inside_tree(): get_viewport().set_input_as_handled()

func present(dt:float, local:Dictionary, season:int, hour:float, running:bool, sky_name:String) -> void:
	weather = local
	last_season = season
	var motion := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	motion += Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W)))
	if motion.length_squared()>.01:
		var speed := (4.2 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.65) if on_foot else maxf(5.,radius*.65)
		move_target(target+motion.normalized().rotated(-heading)*dt*speed)
	var weight := 1.-exp(-12.*dt)
	if observed:
		var animal=observed.get_ref()
		if is_instance_valid(animal) and animal.is_inside_tree():
			var pos:Vector3=animal.global_position
			target=Vector2(pos.x,pos.z)
			subject_height=maxf(.3,pos.y-land.height_at(pos.x,pos.z)+.55)
		else:
			observed=null
			subject_height=.3
	center = target if on_foot else center.lerp(target,weight)
	view_radius = lerpf(view_radius,radius,weight)
	move_camera()
	land.refresh(center,view_radius)
	land.set_conditions(season,local)
	update_rain(local)
	update_tiles()
	places.update_view(center,view_radius)
	for tile in tiles.values():
		tile[1].present(dt,season,hour,local)
		tile[2].present(dt,season,hour,local)
	var daylight := smoothstep(-.18,.28,cos((hour-12.)*TAU/24.))
	sun.shadow_enabled = view_radius < 450.
	sun.light_energy = lerpf(.11,1.04-local.cloud*.32,daylight)
	sun.light_color = Color("#9db1d0").lerp(Color("#fff0d4"),daylight)
	sun.rotation_degrees = Vector3(-maxf(11.,54.*sin(clampf((hour-6.)/12.,0.,1.)*PI)),30.-(hour-6.)*12.,0.)
	atmosphere.background_energy_multiplier = lerpf(.09,.87,daylight)
	atmosphere.ambient_light_energy = lerpf(.27,.65,daylight)
	atmosphere.fog_light_color = Color("#344659").lerp(Color("#c3cdcb"),daylight)
	atmosphere.fog_density = (.000013+.0003*local.fog)/maxf(1.,view_radius/1800.)
	hud_timer -= dt
	if hud_timer<=0.:
		hud_timer = .25
		var geo:Vector2 = land.to_map(center)
		var biome:String = land.habitat_at(center.x,center.y)
		status.text = "%s　　东经 %.3f°　北纬 %.3f°　　%s · %02d 时 · %s　%d°C" % [HABITATS[biome],103.+geo.x/2.8,34.-geo.y/2.4,["春","夏","秋","冬"][season],floori(hour),sky_name,roundi(local.temp)]
		if on_foot: status.text += "　·　视高 1.68 米"
		update_help()
		nearby = places.nearest(center)
		enter_button.visible = nearby>=0 and places.distance_to_place(center,nearby)<=5000.
		if enter_button.visible: enter_button.text = "进入"+str(city_list[nearby][0])
		village_button.visible = false
		wildlife_button.visible = false
		for tile in tiles.values():
			tile[0].set_conditions(season,local.wetness,local.snow)
			if not tile[0].anchors.is_empty(): village_button.visible = true
			var eco = tile[1]
			if not eco.herd.is_empty() or not eco.birds.is_empty() or not eco.fish.is_empty(): wildlife_button.visible = true
		pause_button.text = "暂停推演" if running else "继续推演"
