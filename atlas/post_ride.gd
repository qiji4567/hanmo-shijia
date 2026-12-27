extends Node3D

const Almanac = preload("res://atlas/almanac.gd")
const Mount = preload("res://atlas/post_mount.gd")
const MapCamera = preload("res://atlas/map_camera.gd")
const Pathing = preload("res://atlas/post_path.gd")
const StreetAudio = preload("res://atlas/street_audio.gd")
const Census = preload("res://atlas/census.gd")
const Botany = preload("res://atlas/botany.gd")
const Meadow = preload("res://atlas/meadow_floor.gd")
const Wildlife = preload("res://atlas/local_wildlife.gd")
const WalkerBody = preload("res://atlas/walker_body.gd")

var camera:=Camera3D.new()
var lamp:=DirectionalLight3D.new()
var atmosphere:=Environment.new()
var mount:Node3D
var rain:=CPUParticles3D.new()
var heading:=0.
var elevation:=.18
var progress:=0.
var origin_name:=""
var destination_name:=""
var short_ride:=false
var font:Font
var status:=Label.new()
var controls:=CanvasLayer.new()
var route:Dictionary={}
var travelled_m:=0.
var path_heading:=0.
var road_mesh:=MeshInstance3D.new()
var verge_mesh:=MeshInstance3D.new()
var audio:Node
var gait_name := "trot"
var grazers: Array[Node3D] = []
var wildlife: Node3D
var travelers: Array = []
var ride_clock := 0.

func build(from_place:String,to_place:String,title_font:Font,local_only:bool=false,relief=null,scenario=null)->void:
	origin_name=from_place
	destination_name=to_place
	short_ride=local_only
	font=title_font
	route=Pathing.build(relief,scenario,from_place,to_place)
	build_corridor()
	mount=Mount.new()
	add_child(mount)
	mount.build()
	var lantern:=OmniLight3D.new()
	lantern.light_color=Color("#ffc077")
	lantern.light_energy=1.35
	lantern.omni_range=9.
	lantern.position=Vector3(0,1.55,.2)
	mount.add_child(lantern)
	Almanac.install_sky(atmosphere,true)
	atmosphere.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	atmosphere.ambient_light_sky_contribution=.36
	atmosphere.fog_enabled=true
	atmosphere.fog_density=.0004
	var world:=WorldEnvironment.new()
	world.environment=atmosphere
	add_child(world)
	add_child(lamp)
	lamp.shadow_enabled=true
	lamp.light_energy=1.05
	camera.fov=58
	camera.near=.08
	camera.far=1400.
	add_child(camera)
	camera.current=true
	rain.amount=420
	rain.lifetime=1.6
	rain.emitting=false
	rain.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents=Vector3(8,1.4,8)
	var drop:=QuadMesh.new()
	drop.size=Vector2(.02,.22)
	rain.mesh=drop
	add_child(rain)
	audio=StreetAudio.new()
	add_child(audio)
	build_ui()
	set_progress(0.)

func build_corridor()->void:
	add_child(verge_mesh)
	add_child(road_mesh)
	var dirt:=StandardMaterial3D.new()
	dirt.albedo_color=Color("#8a9a62")
	dirt.albedo_texture=preload("res://atlas/surfaces/aerial_grass_rock.jpg")
	dirt.uv1_triplanar=true
	dirt.uv1_scale=Vector3(.18,.18,.18)
	dirt.roughness=.92
	verge_mesh.material_override=dirt
	var dust:=StandardMaterial3D.new()
	dust.albedo_color=Color("#b59a72")
	dust.albedo_texture=preload("res://atlas/surfaces/brown_mud.jpg")
	dust.uv1_triplanar=true
	dust.uv1_scale=Vector3(.22,.22,.22)
	dust.roughness=.88
	road_mesh.material_override=dust
	var points:PackedVector3Array=route.points
	verge_mesh.mesh=ribbon(points,46.)
	road_mesh.mesh=ribbon(points,4.8)
	var wood:=StandardMaterial3D.new()
	wood.albedo_color=Color("#5a4634")
	var length:=float(route.length)
	var trees := MultiMeshInstance3D.new()
	var trunks := MultiMeshInstance3D.new()
	var grass := MultiMeshInstance3D.new()
	add_child(trees)
	add_child(trunks)
	add_child(grass)
	var tuft: Mesh = Meadow.new().tuft(19,false)
	var grove: Array = Botany.new().tree(false, 41)
	var trunk_mesh: Mesh = grove[0]
	var crown_mesh: Mesh = grove[1]
	var bark := ShaderMaterial.new()
	bark.shader = preload("res://atlas/local_bark.gdshader")
	bark.set_shader_parameter("bark_map",preload("res://luoyang/bark_willow_Diffuse.jpg"))
	var canopy := ShaderMaterial.new()
	canopy.shader = preload("res://atlas/local_leaves.gdshader")
	canopy.set_shader_parameter("sprigs", preload("res://atlas/foliage_sprigs.png"))
	canopy.set_shader_parameter("broadleaf", preload("res://atlas/surfaces/oak_leaves.png"))
	canopy.set_shader_parameter("needles", preload("res://atlas/surfaces/spruce_bough.png"))
	var meadow := ShaderMaterial.new()
	meadow.shader = preload("res://atlas/local_grass.gdshader")
	var near_span := minf(length, 560.)
	var tree_count := int(near_span / 11.) * 2 + 8
	var grass_count := int(near_span / 7.) * 4 + 16
	setup_multimesh(trunks, trunk_mesh, bark, tree_count)
	setup_multimesh(trees, crown_mesh, canopy, tree_count)
	setup_multimesh(grass, tuft, meadow, grass_count)
	var ride_box := AABB(Vector3(-4000, -80, -4000), Vector3(8000, 220, 8000))
	for node in [trunks, trees, grass]:
		node.custom_aabb = ride_box
		node.extra_cull_margin = 16.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1907
	var tree_i := 0
	var grass_i := 0
	var along := 0.
	while along <= near_span:
		var sample:Dictionary=Pathing.sample(route, along)
		var post:=MeshInstance3D.new()
		var pole:=BoxMesh.new()
		pole.size=Vector3(.12,1.35,.12)
		post.mesh=pole
		var side:=Vector3(cos(sample.heading),0,-sin(sample.heading))
		post.position=sample.point+side*3.4+Vector3.UP*.68
		post.material_override=wood
		add_child(post)
		if tree_i + 1 < tree_count:
			place_tree(trunks, trees, tree_i, sample.point + side * rng.randf_range(7.4, 11.5), rng)
			tree_i += 1
			place_tree(trunks, trees, tree_i, sample.point - side * rng.randf_range(7.8, 12.2), rng)
			tree_i += 1
		for g in 4:
			if grass_i >= grass_count: break
			var verge := side * rng.randf_range(3.2, 16.) * (1. if g % 2 == 0 else -1.)
			var at: Vector3 = sample.point + verge + Vector3(rng.randf_range(-1.4, 1.4), .02, rng.randf_range(-1.4, 1.4))
			var size := rng.randf_range(.8, 1.5)
			grass.multimesh.set_instance_transform(grass_i, Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3.ONE * size), at))
			grass_i += 1
		if int(along) % 84 < 12:
			add_hut(sample.point - side * 11.2, sample.heading)
		if along < 220. and travelers.size() < 6:
			add_traveler(sample.point - side * 5.1, sample.heading)
		along += 11.
	trunks.multimesh.visible_instance_count = tree_i
	trees.multimesh.visible_instance_count = tree_i
	grass.multimesh.visible_instance_count = grass_i
	place_herd()
	add_bridge(length*.5)

func setup_multimesh(node:MultiMeshInstance3D, mesh:Mesh, material:Material, count:int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	node.multimesh = mm
	node.material_override = material

func place_tree(trunks:MultiMeshInstance3D, crowns:MultiMeshInstance3D, index:int, at:Vector3, rng:RandomNumberGenerator) -> void:
	var height := rng.randf_range(6.4, 10.8)
	var size := height / 1.34
	var basis := Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(size * rng.randf_range(.9, 1.08), size, size))
	var pose := Transform3D(basis, at)
	trunks.multimesh.set_instance_transform(index, pose)
	crowns.multimesh.set_instance_transform(index, pose)

func ribbon(points:PackedVector3Array, width:float)->ArrayMesh:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if points.size()<2:
		return tool.commit()
	for i in range(points.size()-1):
		var a:Vector3=points[i]
		var b:Vector3=points[i+1]
		var tangent:=(b-a)
		tangent.y=0.
		if tangent.length_squared()<.0001: tangent=Vector3.FORWARD
		var side:=Vector3(-tangent.z,0,tangent.x).normalized()*(width*.5)
		var lift:=Vector3.UP*.05
		var a0:=a-side+lift
		var a1:=a+side+lift
		var b0:=b-side+lift
		var b1:=b+side+lift
		tool.add_vertex(a0)
		tool.add_vertex(b0)
		tool.add_vertex(a1)
		tool.add_vertex(a1)
		tool.add_vertex(b0)
		tool.add_vertex(b1)
	tool.generate_normals()
	return tool.commit()

func build_ui()->void:
	add_child(controls)
	var panel:=PanelContainer.new()
	controls.add_child(panel)
	# Keep the journey buttons at the top free for pause, dismount and cancel.
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT,Control.PRESET_MODE_MINSIZE,16)
	panel.grow_vertical=Control.GROW_DIRECTION_BEGIN
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var rows:=VBoxContainer.new()
	rows.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(rows)
	status.add_theme_font_override("font",font)
	rows.add_child(status)
	var help:=Label.new()
	help.text="驿马沿驿路前进 · 1 慢行 2 快步 3 疾驰 · 右键环视　Esc 暂停"
	help.add_theme_font_override("font",font)
	rows.add_child(help)
	refresh_status()

func ride_length_m()->float:
	var length:=float(route.get("length",0.))
	return minf(900.,length) if short_ride else length

func set_progress(value:float)->void:
	progress=clampf(value,0.,1.)
	travelled_m=progress*ride_length_m()
	var sample:Dictionary=Pathing.sample(route, travelled_m)
	path_heading=float(sample.heading)
	if mount!=null:
		mount.position=sample.point
		mount.rotation.y=path_heading
	refresh_status()
	refresh_camera()

func refresh_status()->void:
	var kind:="短途试骑" if short_ride else "骑驿马上路"
	var gait_caption := "快步"
	if gait_name == "walk": gait_caption = "慢行"
	elif gait_name == "canter": gait_caption = "疾驰"
	status.text="%s　%s → %s　%.1f / %.1f 公里　%.0f%%　%s" % [kind,origin_name,destination_name,travelled_m/1000.,ride_length_m()/1000.,progress*100.,gait_caption]

func refresh_camera()->void:
	if mount==null: return
	var look:=path_heading+heading
	var back:=Vector3(sin(look),0,cos(look))
	camera.position=mount.position+Vector3.UP*(1.72+elevation)+back*4.4
	camera.look_at(mount.position+Vector3.UP*1.35)

func present(dt:float,weather:Dictionary,hour:float)->void:
	var heavens:=weather if weather.has("sun_dir") else Almanac.sample(hour,34.6,112.4)
	Almanac.illuminate(atmosphere,lamp,heavens,float(weather.get("cloud",.3)))
	lamp.light_energy=maxf(lamp.light_energy,.28)
	atmosphere.ambient_light_energy=maxf(atmosphere.ambient_light_energy,.34)
	Almanac.present_air(atmosphere,weather,float(heavens.daylight),true,1.7)
	atmosphere.volumetric_fog_density=minf(atmosphere.volumetric_fog_density,.008)
	rain.emitting=int(weather.get("kind",0))==2
	rain.position=camera.position+Vector3.UP*2.2
	var ride_wind:Vector2=weather.get("wind", Vector2(1.6,.35))
	preload("res://atlas/wardrobe.gd").set_wind(ride_wind)
	preload("res://atlas/wardrobe.gd").set_wet(clampf(float(weather.get("wetness", 0.)), 0., 1.))
	if mount!=null: mount.present(dt,true,gait_name)
	if audio!=null:
		if dt<=0.: audio.silence()
		else: audio.present(dt,false,false,true,false,hour>=19. or hour<6.,1.)
	ride_clock += dt
	var meal: String = Census.meal_name(hour)
	if wildlife != null:
		wildlife.set("hour", hour)
		wildlife.call("animate", ride_clock, dt)
	for animal in grazers:
		animal.rotation.x = -.18 if not meal.is_empty() or (hour>=7. and hour<11.) or (hour>=15. and hour<18.) else 0.
	for walker in travelers:
		walker.present(meal.is_empty(), dt, walker.rotation.y, false)
	if not meal.is_empty():
		status.text += "　路边行人正在用"+meal
	refresh_camera()

func set_gait(name:String)->void:
	if name in ["walk","trot","canter"]:
		gait_name=name
		refresh_status()

func add_hut(at:Vector3, heading:float)->void:
	var hut:=MeshInstance3D.new()
	var box:=BoxMesh.new()
	box.size=Vector3(3.4,2.1,2.6)
	hut.mesh=box
	hut.position=at+Vector3.UP*1.05
	hut.rotation.y=heading
	var plaster:=StandardMaterial3D.new()
	plaster.albedo_color=Color("#cbb89a")
	hut.material_override=plaster
	add_child(hut)

func place_herd()->void:
	var fauna := Wildlife.new()
	wildlife = fauna
	add_child(fauna)
	fauna.build(17)
	var flock: Array = fauna.birds
	for bird in flock:
		var body: Node3D = bird.body
		body.hide()
	var pack: Array = fauna.wolves
	for wolf in pack:
		var hunter: Node3D = wolf.body
		hunter.hide()
	var herd: Array = fauna.animals
	var length := float(route.length)
	for i in herd.size():
		var row: Dictionary = herd[i]
		var deer: Node3D = row.body
		var sample:Dictionary = Pathing.sample(route, minf(length, 28. + float(i) * 26.))
		var side := Vector3(cos(sample.heading), 0, -sin(sample.heading))
		var home: Vector3 = sample.point + side * (7.2 + float(i % 3) * 1.4)
		deer.position = home
		row.home = home
		grazers.append(deer)

func add_traveler(at:Vector3, heading:float)->void:
	var walker := WalkerBody.new()
	add_child(walker)
	walker.call("build")
	walker.position = at
	walker.rotation.y = heading
	travelers.append(walker)

func add_bridge(along:float)->void:
	var sample:Dictionary=Pathing.sample(route, along)
	var deck:=MeshInstance3D.new()
	var box:=BoxMesh.new()
	box.size=Vector3(5.2,.28,8.4)
	deck.mesh=box
	deck.position=sample.point+Vector3.UP*.12
	deck.rotation.y=float(sample.heading)
	var wood:=StandardMaterial3D.new()
	wood.albedo_color=Color("#6a5340")
	deck.material_override=wood
	add_child(deck)

func _unhandled_input(event:InputEvent)->void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_1: set_gait("walk")
		elif event.keycode==KEY_2: set_gait("trot")
		elif event.keycode==KEY_3 or event.keycode==KEY_SHIFT: set_gait("canter")
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
		heading-=event.relative.x*MapCamera.LOOK_SENSITIVITY
		elevation=clampf(elevation-event.relative.y*MapCamera.LOOK_SENSITIVITY,-.12,.55)
		refresh_camera()
		get_viewport().set_input_as_handled()
