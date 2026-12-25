extends Node3D

const Weather = preload("res://atlas/world_weather.gd")
const Synthesis = preload("res://atlas/weather_synthesis.gd")
const SPEED_OF_SOUND := 343.
const DROP_COUNTS := [160,160,420,800,760]
static var sound_enabled := true

var rain := CPUParticles3D.new()
var drops := QuadMesh.new()
var drop_material := ShaderMaterial.new()
var wind_sound := AudioStreamPlayer.new()
var drizzle_sound := AudioStreamPlayer.new()
var rain_sound := AudioStreamPlayer.new()
var thunder_sound := AudioStreamPlayer3D.new()
var wind := Vector2.ZERO
var bolt_azimuth := 0.
var flash := 0.
var clock := 0.
var next_strike := INF
var last_strike := -INF
var thunder_at := INF
var strike_distance := 0.
var rng := RandomNumberGenerator.new()
var precipitation := 0
var roofs:Array[Dictionary]=[]
var last_roof_check:=Vector3.INF
const ROOF_CELL:=32.
var roof_cells:Dictionary={}
var indexed_roofs:=-1

func _ready() -> void:
	drop_material.shader = preload("res://atlas/precipitation.gdshader")
	drop_material.render_priority=3
	drops.material = drop_material
	rain.mesh = drops
	rain.emitting = false
	rain.lifetime = 2.2
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(8,2.8,9)
	rain.local_coords = false
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)
	for channel in [wind_sound,drizzle_sound,rain_sound,thunder_sound]:
		channel.volume_db = -80.
		add_child(channel)
	thunder_sound.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	thunder_sound.attenuation_filter_cutoff_hz = 20500.
	visibility_changed.connect(silence_when_inactive)

func _exit_tree() -> void:
	for channel in [wind_sound,drizzle_sound,rain_sound,thunder_sound]:
		channel.stop()
		channel.stream = null

func connect_toggle(button:CheckButton) -> void:
	button.text = "环境音"
	button.button_pressed = sound_enabled
	button.toggled.connect(func(enabled:bool):
		sound_enabled = enabled
		silence_when_inactive())

func silence_when_inactive() -> void:
	if sound_enabled and is_visible_in_tree(): return
	for channel in [wind_sound,drizzle_sound,rain_sound,thunder_sound]:
		channel.stop()
		channel.volume_db = -80.

func present(dt:float, local:Dictionary, camera:Camera3D, view_range:float) -> void:
	clock += maxf(0.,dt)
	var base:Vector2 = local.get("wind",Vector2.ZERO)
	var strength := Weather.strength(local)
	var rate:float = local.get("precip",0.)
	var kind := Weather.precipitation_kind(local)
	var gust := smoothstep(.10,.95,.56*sin(clock*1.44)+.39*sin(clock*.71)+.36)
	wind = base*(.87+.23*gust + strength*.57*gust)
	wind += base.orthogonal()*(.06+.09*strength)*sin(clock*.89)
	var close := 1.-smoothstep(15.,175.,view_range)
	update_rain(camera,close,kind,rate,local.get("daylight",1.))
	update_strikes(camera,close,strength if kind==2 else 0.)
	if not sound_enabled or not is_visible_in_tree(): return
	var wet := rate if kind==2 else 0.
	var downpour := smoothstep(.20,.82,wet)
	var breeze := smoothstep(.18,13.,wind.length())
	mix_loop(wind_sound,"wind",(.03+.56*breeze)*close if wind.length()>.1 else 0.,dt,.78+breeze*.41)
	mix_loop(drizzle_sound,"drizzle",smoothstep(.064,.19,wet)*(1.-downpour*.87)*.34*close,dt)
	mix_loop(rain_sound,"rain",downpour*.57*close,dt)

func mix_loop(channel:AudioStreamPlayer, name:String, gain:float, dt:float, pitch:=1.) -> void:
	if channel.stream == null and gain>.002: channel.stream = Synthesis.stream(name)
	if channel.stream == null: return
	if not channel.playing:
		if gain<=.002: return
		channel.play()
	channel.pitch_scale = pitch
	var level := lerpf(db_to_linear(channel.volume_db),gain,1.-exp(-dt*2.6))
	channel.volume_db = linear_to_db(maxf(.0001,level))
	if gain<=.002 and level<=.001: channel.stop()

func update_rain(camera:Camera3D, close:float, kind:int, rate:float, daylight:float) -> void:
	var profile := 0
	if kind==4: profile = 4
	elif kind==2: profile = 1 if rate<.24 else (3 if rate>.62 else 2)
	var snow := profile==4
	# Start flakes inside the frustum even on the first frame of a snow shower.
	# Their world-space trajectories persist when the observer turns or walks.
	rain.global_position = camera.global_position-camera.global_basis.z*4.+Vector3.UP*(1.9 if snow else 5.2)
	rain.direction = Vector3(wind.x*(.37 if snow else .083),-1.,wind.y*(.37 if snow else .083)).normalized()
	if profile!=precipitation:
		precipitation = profile
		rain.amount = DROP_COUNTS[profile]
		rain.emission_box_extents = Vector3(7.,3.2,7.) if snow else Vector3(8.,2.8,9.)
		rain.lifetime = 4. if snow else 2.2
		rain.preprocess = 1.1 if snow else 0.
		rain.spread = 12. if snow else 5.
		drops.size = [Vector2.ZERO,Vector2(.008,.094),Vector2(.011,.205),Vector2(.017,.31),Vector2(.027,.029)][profile]
		rain.gravity = Vector3(0.,-.17 if snow else -12.,0.)
		var speed := float([1.,2.7,5.4,7.5,1.5][profile])
		rain.initial_velocity_min = speed*.76
		rain.initial_velocity_max = speed*1.32
		drop_material.set_shader_parameter("snow",snow)
		if profile>0: rain.restart()
	rain.emitting = profile>0 and close>.02
	if not rain.emitting: return
	if not roofs.is_empty() and camera.global_position.distance_squared_to(last_roof_check)>.36:
		select_roof(camera.global_position)
	var right := camera.global_basis.x
	drop_material.set_shader_parameter("lean",clampf(-wind.dot(Vector2(right.x,right.z))*.066,-1.3,1.3))
	drop_material.set_shader_parameter("daylight",daylight)
	drop_material.set_shader_parameter("opacity",lerpf(.68 if snow else .20,.94 if snow else .73,rate)*sqrt(close))

func _roof_cell(point:Vector2)->Vector2i:
	return Vector2i(floori(point.x/ROOF_CELL),floori(point.y/ROOF_CELL))

func _index_roofs()->void:
	roof_cells.clear()
	for roof in roofs:
		var center:Vector3=roof.center
		var half:Vector2=roof.half
		var reach:=maxf(half.x,half.y)+1.2
		var low:=_roof_cell(Vector2(center.x-reach,center.z-reach))
		var high:=_roof_cell(Vector2(center.x+reach,center.z+reach))
		for ix in range(low.x,high.x+1):
			for iz in range(low.y,high.y+1):
				var cell:=Vector2i(ix,iz)
				if not roof_cells.has(cell): roof_cells[cell]=[]
				roof_cells[cell].append(roof)
	indexed_roofs=roofs.size()

func select_roof(eye:Vector3)->void:
	last_roof_check=eye
	if indexed_roofs!=roofs.size(): _index_roofs()
	var closest:=10.
	var shelter:Dictionary={}
	for roof in roof_cells.get(_roof_cell(Vector2(eye.x,eye.z)),[]):
		var center:Vector3=roof.center
		if eye.y>center.y+float(roof.rise)+8.: continue
		var offset:=Vector2(eye.x-center.x,eye.z-center.z)
		var right:Vector2=roof.axis
		var half_size:Vector2=roof.half
		var edge:=(Vector2(offset.dot(right),offset.dot(right.orthogonal())).abs()-half_size)
		var distance:=maxf(edge.x,edge.y)
		if distance<closest:
			closest=distance
			shelter=roof
	drop_material.set_shader_parameter("shelter_half",shelter.get("half",Vector2.ZERO))
	if not shelter.is_empty():
		drop_material.set_shader_parameter("shelter_center",shelter.center)
		drop_material.set_shader_parameter("shelter_axis",shelter.axis)
		drop_material.set_shader_parameter("shelter_rise",shelter.rise)

func update_strikes(camera:Camera3D, close:float, strength:float) -> void:
	if strength>.53 and close>.03:
		if is_inf(next_strike): next_strike = clock+rng.randf_range(2.2,5.2)
		if clock>=next_strike:
			last_strike = clock
			var forward := -camera.global_basis.z
			bolt_azimuth = atan2(forward.z,forward.x)+rng.randf_range(-.56,.64)
			strike_distance = rng.randf_range(175.,1350.)*lerpf(1.15,.70,strength)
			thunder_at = clock+strike_distance/SPEED_OF_SOUND
			next_strike = clock+rng.randf_range(9.,19.)
	else:
		next_strike = INF
	var since := clock-last_strike
	flash = 0.
	if since<.42:
		flash = (.19*exp(-since*25.)+.083*exp(-pow((since-.14)/.047,2.)))*close
	if clock>=thunder_at:
		thunder_at = INF
		if sound_enabled and close>.03 and is_visible_in_tree():
			thunder_sound.stream = Synthesis.stream("near_thunder" if strike_distance<630. else "far_thunder")
			var offset := Vector3(cos(bolt_azimuth),.18,sin(bolt_azimuth))
			thunder_sound.global_position = camera.global_position+offset*20.
			thunder_sound.volume_db = linear_to_db(lerpf(.44,.12,smoothstep(180.,1400.,strike_distance))*close)
			thunder_sound.pitch_scale = rng.randf_range(.88,1.12)
			thunder_sound.play()
