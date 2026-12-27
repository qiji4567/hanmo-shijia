extends RefCounted

const Farm = preload("res://atlas/country_settlement.gd")
const KINDS := ["locust","pests","flood","drought","snowstorm","quake","landslide"]
const MILLET_PLOT := Vector2(-32., 429.)
const FISSURE := Vector2(14., 72.)
static var insect_mesh: ArrayMesh
static var wings: ShaderMaterial
var reports: Array = []
var levels := {}
var last_hour := -1
var shock_remaining := 0.
var shock_amplitude := 0.
const SHOCK_SECONDS := .74

# Entering a scene or restoring a save supplies a baseline observation.
# Only a newly observed start hour plays the brief main shock.
func quake_onset(events: Array, hour: int) -> float:
	if hour < 0 or hour == last_hour: return 0.
	var crossed := last_hour >= 0 and hour > last_hour
	last_hour = hour
	if not crossed: return 0.
	for event: Dictionary in events:
		if event.kind == "quake" and event.get("start", -1) == hour:
			shock_amplitude = .02 + .012 * float(event.severity)
			shock_remaining = SHOCK_SECONDS
			return float(event.severity) / 3.
	return 0.

func tremor(camera: Camera3D, dt: float) -> void:
	if shock_remaining <= 0.: return
	shock_remaining = maxf(0.,shock_remaining-dt)
	var age := SHOCK_SECONDS-shock_remaining
	var weight := shock_remaining/SHOCK_SECONDS
	camera.v_offset = shock_amplitude*weight*weight*(.72*sin(age*36.)+.28*sin(age*69.))

static func shaken_dust(land, severity: float) -> CPUParticles3D:
	var puff := CPUParticles3D.new()
	puff.name = "QuakeDust"
	puff.emitting = false
	puff.one_shot = true
	puff.explosiveness = .86
	puff.amount = roundi(18. + 25.*severity)
	puff.lifetime = .86
	puff.position = ground_point(land,FISSURE,.16)
	puff.rotation.y = -.24
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	puff.emission_box_extents = Vector3(6.,.06,.24)
	puff.direction = Vector3.UP
	puff.spread = 28.
	puff.initial_velocity_min = .45
	puff.initial_velocity_max = 1.28
	puff.gravity = Vector3(.20,-.18,0.)
	puff.scale_amount_min = .55
	puff.scale_amount_max = 1.35
	var fade := Gradient.new()
	fade.colors = [Color(1.,1.,1.,.45), Color(1.,1.,1.,0.)]
	puff.color_ramp = fade
	var feather := Gradient.new()
	feather.colors = [Color("#b69f84"),Color(0.72,.62,.52,0.)]
	var sprite := GradientTexture2D.new()
	sprite.width = 16
	sprite.height = 16
	sprite.gradient = feather
	sprite.fill = GradientTexture2D.FILL_RADIAL
	sprite.fill_from = Vector2(.5,.5)
	sprite.fill_to = Vector2(.99,.5)
	var dust := StandardMaterial3D.new()
	dust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dust.vertex_color_use_as_albedo = true
	dust.albedo_texture = sprite
	var quad := QuadMesh.new()
	quad.size = Vector2(.58,.52)
	quad.material = dust
	puff.mesh = quad
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.finished.connect(puff.queue_free)
	return puff
var report_caption := ""

func update(events: Array, ground: ShaderMaterial, regional: bool) -> bool:
	if events == reports: return false
	reports = events.duplicate(true)
	levels.clear()
	for event in reports:
		var kind: String = event.kind
		if not levels.has(kind) or event.severity > levels[kind].severity:
			levels[kind] = event
	var names := PackedStringArray()
	for kind in levels:
		names.append(preload("res://atlas/regional_hazards.gd").NAMES[kind])
	report_caption = "" if names.is_empty() else "　｜　当地灾情　" + "、".join(names)
	for kind in KINDS:
		var zone := Vector4.ZERO
		if levels.has(kind):
			var event: Dictionary = levels[kind]
			var center: Vector2 = event.position if regional else Vector2.ZERO
			zone = Vector4(center.x, center.y, event.radius if regional else 1., float(event.severity)/3.)
		ground.set_shader_parameter(kind + "_zone", zone)
	return true

func strength(kind: String, map_position: Variant = null) -> float:
	var level := 0.
	for event in reports:
		if event.kind != kind: continue
		if map_position != null and map_position.distance_to(event.position) > event.radius: continue
		level = maxf(level,float(event.severity)/3.)
	return level

# A flock lives over the same planted patch when the player returns to its
# streaming tile. The shader moves individual insects within this volume.
static func swarm(parent: Node3D, center: Vector3, severity: float, seed_value: int) -> void:
	var old := parent.get_node_or_null("LocustSwarm")
	if old: old.free()
	if severity <= 0.: return
	if not insect_mesh:
		var insect := Farm.Builder.new()
		var body := Color("#64422c")
		var wing := Color("#ac9b52")
		insect.tri(Vector3(-.012,0,.035),Vector3(.011,0,.035),Vector3(0,.008,-.051),body,0.)
		for side in [-1.,1.]:
			insect.tri(Vector3(0,.003,.015),Vector3(.057*side,.016,-.035),Vector3(.036*side,.009,-.062),wing,0.)
		insect_mesh = insect.finish()
		wings = ShaderMaterial.new()
		wings.shader = preload("res://atlas/locust_wings.gdshader")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = insect_mesh
	mm.instance_count = roundi(60.+severity*360.)
	for i in mm.instance_count:
		var spot := Vector3(rng.randfn(0.,3.6),rng.randf_range(.64,3.4),rng.randfn(0.,2.5))
		var size := rng.randf_range(.75,1.26)
		mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf_range(-1.3,1.3)).scaled(Vector3.ONE*size), spot))
		mm.set_instance_custom_data(i,Color(rng.randf(),0.,0.))
	var group := MultiMeshInstance3D.new()
	group.name = "LocustSwarm"
	group.position = center
	group.multimesh = mm
	group.material_override = wings
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.visibility_range_end = 145.
	group.extra_cull_margin = 2.
	parent.add_child(group)

static func ground_point(land, p: Vector2, lift := .06) -> Vector3:
	return Vector3(p.x,land.height_at(p.x,p.y)+lift,p.y)

const SOIL_LIFT:=.11

static func soil_height(land,x:float,z:float)->float:
	return land.height_at(x,z)+SOIL_LIFT

# Signed distance to the field border. Both the earth mesh and shoe
# probes use the same crest, including the opening of the irrigation ditch.
static func bank_lift(p:Vector2,center:=MILLET_PLOT)->float:
	var q=p-center
	var inward=minf(10.-absf(q.x),8.5-absf(q.y))
	if inward>.65:return SOIL_LIFT
	if inward<-.68:return 0.
	var opening=smoothstep(.48,1.,absf(q.y+7.5)) if q.x<-9.3 else 1.
	var ripple=sin(p.x*2.31+p.y*.83)*.027+cos(p.y*3.13-p.x*.71)*.018
	var mound=1.-smoothstep(.07,.61,absf(inward+ripple))
	return SOIL_LIFT*smoothstep(-.59,.28,inward)+mound*opening*(.247+.018*sin(p.x*5.-p.y*3.4))

static func field_soil(land, material: ShaderMaterial, center := MILLET_PLOT) -> MeshInstance3D:
	var b := Farm.Builder.new()
	var size := Vector2(20.,17.)
	var corner := center-size*.5
	for row in 4:
		for col in 5:
			var a := corner+Vector2(col*4.,row*4.25)
			var d := a+Vector2(4.,4.25)
			b.quad(ground_point(land,a,SOIL_LIFT),ground_point(land,Vector2(d.x,a.y),SOIL_LIFT),
				ground_point(land,d,SOIL_LIFT),ground_point(land,Vector2(a.x,d.y),SOIL_LIFT),Farm.SOIL,6.)
	# Join nested perimeter strips rather than leaving four open vertical
	# ends. Break up the foot of the bank with an irregular, feathered edge.
	var rims=[.64,.43,.25,.09,-.04,-.19,-.36,-.51,-.65]
	for side in 4:
		var sign_a:Vector2=[Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)][side]
		var sign_b:Vector2=[Vector2(1,-1),Vector2(1,1),Vector2(-1,1),Vector2(-1,-1)][side]
		var last=PackedVector3Array()
		var count=44 if side%2==0 else 38
		for k in count+1:
			var row=PackedVector3Array()
			for j in rims.size():
				var p=center+sign_a.lerp(sign_b,float(k)/count)*(size*.5-Vector2.ONE*rims[j])
				var h=bank_lift(p,center)
				if j==0:h-=.012
				if j==rims.size()-1:h-=.016
				row.append(ground_point(land,p,h))
				if k==0 or j==0:continue
				var tint=Color("#76583c").lerp(Color("#917448"),.23+.13*sin(p.x+p.y*2.))
				if j==rims.size()-1:b.feather(last[j-1],last[j],row[j],row[j-1],tint)
				else:b.quad(last[j-1],last[j],row[j],row[j-1],tint,0.)
			last=row
	var inlet := corner+Vector2(0,1.)
	for i in 5:
		var a := inlet-Vector2(i*2.,0)
		var z := a-Vector2(2,0)
		b.quad(ground_point(land,a+Vector2(0,.45),.10),ground_point(land,z+Vector2(0,.45),.10),
			ground_point(land,z-Vector2(0,.45),.10),ground_point(land,a-Vector2(0,.45),.10),Farm.SOIL,5.5)
	var soil := MeshInstance3D.new()
	soil.name = "FieldSoil"
	soil.mesh = b.finish()
	soil.material_override = material
	return soil

static func millet_field(land, material: ShaderMaterial, center := MILLET_PLOT) -> MultiMeshInstance3D:
	var rows := MultiMesh.new()
	rows.transform_format = MultiMesh.TRANSFORM_3D
	rows.mesh = Farm.cereal_mesh()
	rows.instance_count = 8*7
	var origins:=PackedVector3Array()
	for i in rows.instance_count:
		var p := center + Vector2((i%8-3.5)*2.4,(floori(i/8.)-3.)*2.28)
		origins.append(ground_point(land,p,.115))
		rows.set_instance_transform(i,Transform3D(Basis.IDENTITY,origins[i]))
	var grain := MultiMeshInstance3D.new()
	grain.name = "FieldMillet"
	grain.set_meta("grain_origins",origins)
	grain.multimesh = rows
	grain.material_override = material
	grain.visibility_range_end = 150.
	grain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return grain

static func fissure(land, seed_value: int, severity: float) -> MeshInstance3D:
	var b := Farm.Builder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var branch_roots: Array[Vector2] = [FISSURE-Vector2(10.,1.)]
	for branch in 3:
		var p: Vector2 = branch_roots[branch]
		var direction := Vector2.from_angle([.24,1.00,-.81][branch])
		var count := 28 if branch==0 else 12
		var previous := Vector2.ZERO
		for i in count:
			var next := p+direction*rng.randf_range(.58,1.24)+direction.orthogonal()*rng.randf_range(-.47,.47)
			var taper := sin((i+1.)*PI/(count+1.))
			var width := direction.orthogonal()*(.03+severity*.125)*taper*rng.randf_range(.67,1.23)
			var a := ground_point(land,p,.035)
			var z := ground_point(land,next,.035)
			var start_edge := Vector3(previous.x,0.,previous.y)
			var end_edge := Vector3(width.x,0.,width.y)
			b.quad(a-start_edge,a+start_edge,z+end_edge,z-end_edge,Color("#352a1e"),0.)
			b.quad(a+start_edge,a+start_edge*1.4,z+end_edge*1.4,z+end_edge,Color("#846644"),0.)
			if branch==0 and i in [9,17]: branch_roots.append(next)
			previous=width
			p=next
	return colored_mesh(b,"GroundFissure")

static func slide_position(land) -> Vector2:
	# Pick an actual steep face on the near valley wall, inside the walking boundary.
	var best := Vector2.ZERO
	var gradient := -1.
	for ring: float in [1250.,1560.,1830.]:
		for i in 64:
			var p := Vector2.from_angle(i*TAU/64.)*ring
			if absf(p.x-land.river_x(p.y)) < 125.: continue
			var slope := downhill(land,p).length()
			if slope > gradient:
				gradient = slope
				best = p
	return best

static func downhill(land, p: Vector2) -> Vector2:
	return Vector2(land.height_at(p.x-12.,p.y)-land.height_at(p.x+12.,p.y),
		land.height_at(p.x,p.y-12.)-land.height_at(p.x,p.y+12.))

static func talus(land, p: Vector2, seed_value: int, severity: float) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var axis := downhill(land,p).normalized()
	var flank := axis.orthogonal()
	var stones := MultiMesh.new()
	stones.transform_format = MultiMesh.TRANSFORM_3D
	stones.mesh = preload("res://atlas/botany.gd").new().rock(seed_value)
	stones.instance_count = 46 + roundi(severity*80.)
	for i in stones.instance_count:
		var run := rng.randf_range(-17.,28.)
		var spot := p+axis*run+flank*rng.randf_range(-1.,1.)*(6.0+run*.14)
		var r := rng.randf_range(.54,4.2)*(.55+severity*.5)
		var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(r*1.46,r*rng.randf_range(.69,1.5),r))
		stones.set_instance_transform(i,Transform3D(basis,ground_point(land,spot,-.13*r)))
	var node := MultiMeshInstance3D.new()
	node.name = "FallenRock"
	node.multimesh=stones
	var material:=ShaderMaterial.new()
	material.shader=preload("res://atlas/local_rock.gdshader")
	material.set_shader_parameter("damp",.65)
	node.material_override=material
	return node

static func colored_mesh(b: Farm.Builder, label: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name=label
	node.mesh=b.finish()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	node.material_override=material
	return node
