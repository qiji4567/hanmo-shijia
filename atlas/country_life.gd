extends Node3D

# The routes use the same metre coordinates as the settlement paths. Only a
# nearby household instantiates people; streamed cells share the model library.
const Builder = preload("res://atlas/local_mesh_builder.gd")
const Townsfolk = preload("res://atlas/townsfolk.gd")
const Wardrobe = preload("res://atlas/wardrobe.gd")
const WOOD = Color("#7d5a39")
const DARK = Color("#383631")
enum Job { FARMER, SELLER, BUYER, CARTER, WATCH }
static var models := {}
static var fabric: StandardMaterial3D
static var lamp_material: StandardMaterial3D
static var smoke_billboard: QuadMesh
static var smoke_fade: Gradient
var land
var origin := Vector3.ZERO
var resident_seed:=0
var routes: Array[Curve3D] = []
var people: Array[Dictionary] = []
var phase := 0.0
var elapsed := 0.0
var last_hour := -1.0
var site := Vector3.ZERO
var view_range := 0.0
var hearth := Vector3.INF
var smoke: CPUParticles3D

func build(ground, cell:Vector2i, seed_value:int, settlement) -> void:
	if settlement.anchors.is_empty():
		return
	land = ground
	origin = Vector3(cell.x * 512., 0., cell.y * 512.)
	var anchors: Dictionary = settlement.anchors
	var home: Vector3 = anchors.home
	var road: Vector3 = anchors.road
	var market: Vector3 = anchors.market
	var field_track := PackedVector3Array(anchors.farm_path)
	var farm_route := PackedVector3Array([home,road])
	farm_route.append_array(field_track)
	if anchors.has("field_work"): farm_route.append(anchors.field_work)
	if anchors.has("hearth"): hearth = anchors.hearth-origin
	var market_route := PackedVector3Array([home,road,market])
	var cart_route := PackedVector3Array([market,road])
	cart_route.append_array(field_track)
	# Leave a little walking room in front of the stall.
	var buyer_route := market_route.duplicate()
	buyer_route[2] = market.move_toward(road,1.35)
	for points in [farm_route, market_route, buyer_route, cart_route, PackedVector3Array([home,road,market])]:
		var track := Curve3D.new()
		track.bake_interval = .6
		for p: Vector3 in points:
			var flat := Vector3(p.x-origin.x,0.,p.z-origin.z)
			if track.point_count == 0 or flat.distance_squared_to(track.get_point_position(track.point_count-1)) > .01:
				track.add_point(flat)
		routes.append(track)
	site = road - origin
	view_range = 230. + maxf(road.distance_to(home),maxf(road.distance_to(anchors.farm),road.distance_to(market)))
	var key := cell
	if "grid_offset" in land: key += land.grid_offset
	resident_seed=hash(Vector3i(key.x,key.y,seed_value))
	phase = fposmod(float(resident_seed % 4096),97.)


static func make_cart() -> ArrayMesh:
	var b = Builder.new()
	for side in [-1.,1.]:
		b.tube(Vector3(.34*side,.78,-.44),Vector3(.40*side,.43,-2.07),.034,.044,WOOD)
		for z in [-1.07,-1.9]:
			b.tube(Vector3(.41*side,.48,z),Vector3(.43*side,.89,z),.029,.025,WOOD)
		b.tube(Vector3(.43*side,.86,-.99),Vector3(.43*side,.86,-1.96),.027,.027,WOOD)
	for i in 7:
		var x := (i-3)*.124
		b.tube(Vector3(x,.55,-.94),Vector3(x,.55,-2.02),.078,.078,WOOD,4)
	for i in 3:
		var pos := Vector3(sin(i*3.6)*.16,.71,-1.13-i*.31)
		b.ellipsoid(pos,Vector3(.29,.19,.20),Color("#b09a70"))
		b.tube(pos+Vector3(0,.11,0),pos+Vector3(.024,.23,0),.092,.05,Color("#a28c67"))
	b.tube(Vector3(-.51,.37,-1.49),Vector3(.51,.37,-1.49),.056,.056,DARK)
	return b.finish()

static func setup_models() -> void:
	if not models.is_empty(): return
	fabric = StandardMaterial3D.new()
	fabric.vertex_color_use_as_albedo = true
	fabric.vertex_color_is_srgb = true
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	fabric.roughness = .94
	lamp_material = StandardMaterial3D.new()
	lamp_material.albedo_color = Color("#ffd090")
	lamp_material.emission_enabled = true
	lamp_material.emission = Color("#ef933f")
	var b = Builder.new()
	b.tube(Vector3(0,-.49,.16),Vector3(0,-.49,-1.04),.022,.022,WOOD)
	b.tube(Vector3(0,-.49,-1.04),Vector3(0,-.67,-1.07),.046,.062,DARK,5)
	models.hoe = b.finish()
	b = Builder.new()
	for i in 16:
		var a := Vector3(0,cos(i*TAU/16.),sin(i*TAU/16.))*.34
		var c := a.rotated(Vector3.RIGHT,TAU/16.)
		b.tube(a,c,.032,.032,WOOD)
		if i%2==0: b.tube(Vector3.ZERO,a,.018,.023,WOOD)
	models.wheel = b.finish()
	models.cart = make_cart()
	var glow := CylinderMesh.new()
	glow.top_radius = .075
	glow.bottom_radius = .09
	glow.height = .18
	glow.radial_segments = 8
	models.glow = glow
	var stamp := GradientTexture2D.new()
	stamp.fill = GradientTexture2D.FILL_RADIAL
	stamp.fill_from = Vector2(.5,.5)
	stamp.fill_to = Vector2(1.,.5)
	stamp.gradient = Gradient.new()
	stamp.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	var plume := StandardMaterial3D.new()
	plume.albedo_texture = stamp
	plume.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	plume.vertex_color_use_as_albedo = true
	plume.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	plume.billboard_keep_scale = true
	smoke_billboard = QuadMesh.new()
	smoke_billboard.size = Vector2(1.3,1.3)
	smoke_billboard.material = plume
	smoke_fade = Gradient.new()
	smoke_fade.offsets = PackedFloat32Array([0.,.17,.55,1.])
	smoke_fade.colors = PackedColorArray([Color(.67,.63,.57,0),Color(.67,.63,.57,.30),Color(.80,.79,.75,.19),Color(.88,.88,.87,0)])

func piece(parent:Node3D, mesh:Mesh, at:=Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = fabric
	part.position = at
	parent.add_child(part)
	return part

func populate() -> void:
	setup_models()
	if hearth!=Vector3.INF:
		smoke = CPUParticles3D.new()
		smoke.emitting = false
		smoke.amount = 15
		smoke.lifetime = 4.5
		smoke.mesh = smoke_billboard
		smoke.color_ramp = smoke_fade
		smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke.direction = Vector3.UP
		smoke.spread = 12.
		smoke.initial_velocity_min = .58
		smoke.initial_velocity_max = .93
		smoke.scale_amount_min = .6
		smoke.scale_amount_max = 1.5
		smoke.position = hearth
		add_child(smoke)
	var factory:=Townsfolk.new()
	factory.prepare_figure_materials()
	var rng:=RandomNumberGenerator.new()
	rng.seed=resident_seed
	for job in routes.size():
		var role:String=["农人","摊主","乡人","车夫","守夜乡人"][job]
		var sex:=rng.randi_range(0,1)
		var age:=rng.randi_range(19,67)
		var profile:=Townsfolk.make_profile(role,sex,age,rng.randi())
		var cut:int=[0,2,3,9][rng.randi_range(0,3)] if sex else [0,1,5,9][rng.randi_range(0,3)]
		var dye:int=[0,4,5,6,9][rng.randi_range(0,4)]
		var outfit:=Wardrobe.encode(PackedInt32Array([cut,dye,rng.randi_range(0,2),rng.randi_range(0,9),0]))
		var figure:=factory.make_resident(job,role,outfit,profile)
		var actor:=Node3D.new()
		actor.name=["田间农人","摊贩","赶集乡人","运粮车夫","守夜乡人"][job]
		add_child(actor)
		var upper:Node3D=figure.actor
		actor.add_child(upper)
		var arms:Array=figure.arms
		var legs:Array=figure.legs
		var wheels := []
		if job == Job.CARTER:
			piece(actor,models.cart)
			for side in [-1.,1.]:
				wheels.append(piece(actor,models.wheel,Vector3(side*.49,.37,-1.49)))
		var hoe: MeshInstance3D
		if job == Job.FARMER:
			var wrist:Node3D=arms[1].get_meta("wrist")
			hoe=piece(wrist,models.hoe,Vector3.UP*.40)
		if job == Job.WATCH:
			var wrist:Node3D=arms[0].get_meta("wrist")
			piece(wrist,models.glow,Vector3(0,-.17,-.065)).material_override=lamp_material
		people.append({"actor":actor, "upper":upper, "arms":arms, "legs":legs, "wheels":wheels, "profile":profile,
			"hoe":hoe, "distance":0., "facing":1., "activity":""})
	factory.free()

func present(dt:float,season_index:int,hour:float,weather:Dictionary) -> void:
	if routes.is_empty(): return
	elapsed += dt
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null and to_local(camera.global_position).distance_squared_to(site) > view_range*view_range:
		hide()
		if smoke: smoke.emitting = false
		last_hour = -1.
		return
	show()
	if people.is_empty(): populate()
	var snap := last_hour < 0. or absf(wrapf(hour-last_hour,-12.,12.)) >= 2.
	last_hour = hour
	var wet := float(weather.get("precip",0.)) >= .36 or int(weather.get("kind",0)) == 4
	Wardrobe.set_wind(weather.get("wind",Vector2(1.6,.35)))
	Wardrobe.set_wet(clampf(float(weather.get("wetness", weather.get("precip", 0.))), 0., 1.))
	if smoke:
		smoke.emitting = (hour>=5. and hour<8.) or (hour>=16.5 and hour<20.)
		var wind:Vector2 = weather.get("wind",Vector2.ZERO)
		smoke.gravity = Vector3(wind.x*.11,.32,wind.y*.11)
	for job in people.size():
		update_person(job,dt,season_index,hour,wet,snap)

func update_person(job:int,dt:float,season:int,hour:float,wet:bool,snap:bool) -> void:
	var person := people[job]
	var track := routes[job]
	var length := track.get_baked_length()
	if length < .05: return
	var age:int=person.profile.age
	var speed:=lerpf(1.02,.82,smoothstep(38.,75.,age))
	var on_duty := hour >= 6. and hour < 18.
	var destination := length
	var activity := ""
	match job:
		Job.FARMER:
			on_duty = hour >= 5.5 and hour < 18.5 and season != 3 and not wet
			activity = ["春耕","锄草","收割","冬歇"][season]
		Job.SELLER:
			on_duty = hour >= 7. and hour < 18.
			activity = "照看货摊"
		Job.BUYER, Job.CARTER, Job.WATCH:
			if job == Job.CARTER:
				on_duty = hour >= 6. and hour < 17.5 and not wet
				speed = .78
			if job == Job.WATCH:
				on_duty = hour >= 20. or hour < 5.
			# Pause to load at each end of the road, or to trade at the stall.
			var one_way := length / speed
			var rest := 7. if job == Job.CARTER else 4.5
			var t := fposmod(elapsed+phase+job*7.,2.*(one_way+rest))
			destination = length - speed * clampf(t-one_way-rest,0.,one_way) if t > one_way+rest else minf(length,speed*t)
			activity = ["","","赶集","运粮","巡夜"][job]
	if not on_duty:
		destination = 0.
		activity = "收工"
	var old_distance: float = person.distance
	var distance := destination if snap else move_toward(old_distance,destination,dt*speed)
	person.distance = distance
	var actor: Node3D = person.actor
	actor.visible = on_duty or distance > .12
	if not actor.visible: return
	var walking := not snap and absf(old_distance-distance) > .001
	if walking: person.facing = signf(distance-old_distance)
	var pos := track.sample_baked(distance)
	var direction := track.sample_baked(minf(length,distance+.12))-track.sample_baked(maxf(0.,distance-.12))
	var side := Vector3(-direction.z,0,direction.x).normalized()
	if job == Job.BUYER: pos += side*.36
	pos.y = land.height_at(origin.x+pos.x,origin.z+pos.z)
	actor.position = pos
	var facing: float = person.facing
	if job == Job.SELLER and distance > length-.2: facing = -1.
	actor.rotation.y = atan2(-direction.x*facing,-direction.z*facing)
	var wave := sin(elapsed*3.+phase+job)
	var farm := job == Job.FARMER and distance > length-.18 and on_duty
	var vending := job == Job.SELLER and distance > length-.18 and on_duty
	person.activity = "步行" if walking else activity
	# Pitch the detailed figure around its planted feet during work.
	var lean:float=person.upper.get_meta("elder_bend",0.)
	person.upper.rotation.x = (-.14-.07*wave if farm else (-.065 if job==Job.CARTER else 0.))-lean
	if job == Job.FARMER: person.hoe.visible = on_duty and (season != 2 or not farm)
	for j in 2:
		var stride := sin(distance*4.8+j*PI)*.39 if walking else 0.
		person.legs[j].rotation.x = stride
		var arm := -stride*.68
		if farm: arm = .58+.45*wave+float(j)*.15
		elif vending: arm = .55+.26*sin(elapsed*1.8+float(j)*1.4)
		elif job==Job.CARTER: arm = .73
		elif job==Job.WATCH and j==0: arm = .28
		person.arms[j].rotation.x = arm
		var elbow:Node3D=person.arms[j].get_meta("elbow")
		elbow.rotation.x=.31+.17*wave if farm else (.24 if vending or job==Job.CARTER else .13)
		if job==Job.CARTER: person.wheels[j].rotation.x = -distance*facing/.34
	Wardrobe.sync_sleeves(person.arms)
	Wardrobe.drive_cloth(person.upper,person.arms,1.1 if walking else 0.,elapsed+phase+job,.64 if farm or vending else .16,person.legs)
	person.upper.position.y = 0.
	var head:Node3D=person.upper.get_meta("head")
	var face:MeshInstance3D=head.get_node_or_null("Face") if head!=null else null
	if face!=null:
		preload("res://atlas/resident_head.gd").express(face,person.profile,false)
