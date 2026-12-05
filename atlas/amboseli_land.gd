extends Node3D
## A short grass plain meeting a shallow marsh. Distances and animal bodies use metres.
const Builder = preload("res://atlas/local_mesh_builder.gd")
var rng := RandomNumberGenerator.new()

static func bank(z: float) -> float:
	return 8.5 + 1.9 * sin(z * .093) + .8 * sin(z * .18)

static func ground_height(x: float, z: float) -> float:
	var channel := x - bank(z)
	var dry := smoothstep(-.55, 2.5, maxf(-channel, channel - 17.0))
	return lerpf(-.34, .52 + .18 * sin(x * .12 + z * .08) + .12 * sin(z * .23), dry)

static func drinking_spot(z: float) -> Vector2:
	# Place hooves at the landward waterline, with the muzzle over the water.
	var wet := bank(z)
	var dry := wet - 2.5
	for i in 10:
		var middle := (wet+dry)*.5
		if ground_height(middle,z) < .025:
			wet = middle
		else:
			dry = middle
	return Vector2(dry,z)

func _ready() -> void:
	rng.seed = 194
	make_plain()
	make_horizon()
	make_cover()
	var sky := Sky.new()
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = preload("res://atlas/surfaces/day_sky.hdr")
	sky.sky_material = panorama
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.background_energy_multiplier = 1.35
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#f4e7d0")
	env.ambient_light_energy = .47
	env.fog_enabled = true
	env.fog_light_color = Color("#c7c5ab")
	env.fog_density = .0032
	env.fog_sky_affect = .12
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, -48, 0)
	sun.light_color = Color("#fff0ce")
	sun.light_energy = .84
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 100
	add_child(sun)

func add_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)
	return instance

func make_plain() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edges: Array[float] = [-650., -260., -130., -90.]
	for i in range(-72, 73): edges.append(float(i))
	edges.append_array([90., 130., 260., 650.])
	for z in edges:
		for x in edges:
			var h := ground_height(x,z)
			surface.set_uv(Vector2(x,z) * .18)
			var green := 1. - smoothstep(0., 5., absf(x-bank(z)))
			var variation := .5 + .25*sin(.56*x+.31*z) + .25*sin(.29*x-.17*z)
			surface.set_color(Color("#d4b97d").lerp(Color("#809752"), green*.66+variation*.18))
			surface.set_normal(Vector3(ground_height(x-.05,z)-ground_height(x+.05,z),.1,ground_height(x,z-.05)-ground_height(x,z+.05)).normalized())
			surface.add_vertex(Vector3(x,h,z))
	for row in edges.size()-1:
		for col in edges.size()-1:
			var i := row * edges.size() + col
			for offset in [0, 1, edges.size(), 1, edges.size()+1, edges.size()]:
				surface.add_index(i + offset)
	var soil := StandardMaterial3D.new()
	soil.albedo_texture = preload("res://atlas/surfaces/brown_mud_dry.jpg")
	soil.vertex_color_use_as_albedo = true
	soil.vertex_color_is_srgb = true
	add_mesh(surface.commit(), soil)
	var water := PlaneMesh.new()
	water.size = Vector2(36, 650)
	var sheen := ShaderMaterial.new()
	sheen.shader = preload("res://atlas/amboseli_marsh_water.gdshader")
	var wetland := add_mesh(water, sheen)
	wetland.position.x = 17

# A distant impression of Kilimanjaro on the southern horizon. These meshes
# use the apparent height from the basin, much smaller than the near terrain.
func make_horizon() -> void:
	var ridge := Builder.new()
	var peaks := [
		[Vector3(-81.,-.6,-530.),Vector3(116.,42.,65.),true],
		[Vector3(-154.,-.6,-546.),Vector3(65.,34.,51.),false],
		[Vector3(9.,-.6,-539.),Vector3(70.,29.,44.),false]]
	for peak in peaks:
		for level in 14:
			for side in 80:
				var a := mountain_point(peak,level,side)
				var b := mountain_point(peak,level,side+1)
				var c := mountain_point(peak,level+1,side)
				var d := mountain_point(peak,level+1,side+1)
				var height_ratio: float = (a.y-peak[0].y)/peak[1].y
				var crease := .5+.5*sin(side*TAU/80.*7.+float(level)*.18)
				var tone := Color("#93918b").lerp(Color("#737987"),height_ratio)
				tone = tone.lightened(.058*height_ratio*crease)
				if peak[2] and height_ratio>.91:
					tone = tone.lerp(Color("#d2d1c7"),smoothstep(.91,.98,height_ratio)*.65)
				ridge.tri(a,c,b,tone)
				ridge.tri(b,c,d,tone)
	var stone := ShaderMaterial.new()
	var haze := Shader.new()
	haze.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
}
"""
	stone.shader = haze
	var mountain := add_mesh(ridge.finish(),stone)
	mountain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func mountain_point(peak: Array, level: int, side: int) -> Vector3:
	var angle := TAU*posmod(side,80)/80.
	var r := (14.-level)/14.
	var edge := 1.+.06*sin(angle*5.)+.035*cos(angle*11.)
	var h := pow(1.-r,1.6)
	if peak[2]: h = 1.-smoothstep(.10,1.,r)
	var gullies := sin(7.*angle+.8*r)+.48*sin(17.*angle-2.*r)
	h += .065*gullies*sin(r*PI)
	return peak[0]+Vector3(r*edge*cos(angle),h,r*edge*sin(angle))*peak[1]

func make_cover() -> void:
	var botany := preload("res://atlas/botany.gd").new()
	botany.foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Three crossing sprays give a tussock a ragged outline from any approach.
	for i in 3:
		var az := TAU*i/3.
		var out := Vector3(cos(az),0,sin(az))
		var width := rng.randf_range(.16,.23)
		var rise := rng.randf_range(.13,.2)
		botany.sprig(Vector3.UP*rise+out*.05,Vector3(-out.z,0,out.x)*width,
			Vector3.UP*rise+out*.07,Vector2(0,1),1.)
	var bunches := MultiMesh.new()
	bunches.transform_format = MultiMesh.TRANSFORM_3D
	bunches.use_colors = true
	bunches.mesh = botany.foliage.commit()
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in 20000:
		var p := Vector2.from_angle(rng.randf()*TAU) * 62. * sqrt(rng.randf())
		var h := ground_height(p.x,p.y)
		if h < -.05: continue
		var patch := .5+.5*sin(p.x*.24+sin(p.y*.21))*cos(p.y*.29)
		if rng.randf() < .43*patch*patch: continue
		var fresh := 1.-smoothstep(.9,5.,absf(p.x-bank(p.y)))
		var width := rng.randf_range(1.6,3.9)
		var height := rng.randf_range(.86,1.56)*lerpf(1.,1.8,fresh)
		var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(width,height,width))
		transforms.append(Transform3D(basis,Vector3(p.x,h-.012,p.y)))
		colors.append(Color(fresh,rng.randf(),0))
	bunches.instance_count = transforms.size()
	for i in transforms.size():
		bunches.set_instance_transform(i,transforms[i])
		bunches.set_instance_color(i,colors[i])
	var grass_material := ShaderMaterial.new()
	var grass_shader := Shader.new()
	grass_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D sprigs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
void vertex() {
	float gust = sin(TIME*1.1 + MODEL_MATRIX[3].x*.23 + MODEL_MATRIX[3].z*.17);
	VERTEX.x += gust*.20*VERTEX.y*VERTEX.y;
}
void fragment() {
	vec4 blade = texture(sprigs,UV);
	float height = 2.*(1.-UV.y);
	float strand = clamp(blade.g*3.8,0.,1.);
	float light = .67 + .38*smoothstep(.07,.86,height) + .30*strand + .15*COLOR.g;
	ALBEDO = mix(vec3(.62,.51,.29),vec3(.35,.43,.22),COLOR.r)*light;
	ALPHA = blade.a;
	ALPHA_SCISSOR_THRESHOLD = .3;
	SPECULAR = .06;
	ROUGHNESS = .97;
}
"""
	grass_material.shader = grass_shader
	grass_material.set_shader_parameter("sprigs",preload("res://atlas/foliage_sprigs.png"))
	var foliage := MultiMeshInstance3D.new()
	foliage.multimesh = bunches
	foliage.material_override = grass_material
	foliage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(foliage)

	var grove := Builder.new()
	botany.foliage = SurfaceTool.new()
	botany.foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 85:
		var p := Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(24.,195.)
		var h := ground_height(p.x,p.y)
		if h > 0.:
			make_acacia(grove,botany,Vector3(p.x,h,p.y))
	var bark := StandardMaterial3D.new()
	bark.vertex_color_use_as_albedo = true
	bark.vertex_color_is_srgb = true
	bark.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_mesh(grove.finish(),bark)
	var leaves := StandardMaterial3D.new()
	leaves.albedo_texture = preload("res://atlas/foliage_sprigs.png")
	leaves.albedo_color = Color("#94a07b")
	leaves.vertex_color_use_as_albedo = true
	leaves.vertex_color_is_srgb = true
	leaves.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaves.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	leaves.alpha_scissor_threshold = .35
	leaves.roughness = .98
	leaves.metallic_specular = .07
	add_mesh(botany.foliage.commit(),leaves)

func make_acacia(wood: Builder, leaves, base: Vector3) -> void:
	var scale_m := rng.randf_range(.63,1.26)
	var bark := Color("#554936")
	var lean := Vector3(rng.randf_range(-.42,.42),1.7,rng.randf_range(-.4,.4))*scale_m
	var fork := base+lean
	wood.tube(base,fork,.23*scale_m,.14*scale_m,bark)
	var branches := rng.randi_range(5,8)
	var phase := rng.randf()*TAU
	for branch in branches:
		var angle := phase+TAU*(float(branch)+rng.randf_range(-.2,.2))/branches
		var out := Vector3(cos(angle),0,sin(angle))
		var side := Vector3(-out.z,0,out.x)
		var elbow := fork+(out*rng.randf_range(.55,1.3)+Vector3.UP*.85)*scale_m
		var shoulder := elbow+(out*rng.randf_range(.55,1.8)+Vector3.UP*rng.randf_range(.35,1.25))*scale_m
		wood.tube(fork,elbow,.115*scale_m,.075*scale_m,bark)
		wood.tube(elbow,shoulder,.077*scale_m,.042*scale_m,bark)
		for shoot: float in [-1.,0.,1.]:
			var tip: Vector3 = shoulder+(out*rng.randf_range(.35,.95)+side*shoot*.81+Vector3.UP*.41)*scale_m
			wood.tube(shoulder,tip,.043*scale_m,.012*scale_m,bark,5)
			for k in 5:
				var az := rng.randf()*TAU
				var radial := Vector3(cos(az),0,sin(az))
				var t := rng.randf()
				var center: Vector3 = tip+(radial*t+Vector3.UP*rng.randf_range(-.13,.26))*scale_m
				var width := Vector3(-radial.z,0,radial.x)*rng.randf_range(.5,.83)*scale_m
				var height := (Vector3.UP*rng.randf_range(.29,.46)+radial*.52)*scale_m
				leaves.sprig(center,width,height,Vector2.ZERO,rng.randf_range(.55,.86))
