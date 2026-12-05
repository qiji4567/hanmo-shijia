extends RefCounted

# Distances follow the tributary uphill from its junction with the main river.
const MOUTH_Z := 480.0
const FALL_RUN := 286.0
const SPRING_RUN := 680.0
const RIVER_LEVEL := -1.5

var phase:float
var mouth_x:float
var has_stream:bool

func configure(town:String, metres:float, channel_phase:float) -> void:
	phase = channel_phase
	mouth_x = river_x(MOUTH_Z)
	has_stream = supports_stream(town,metres)

static func supports_stream(town:String, metres:float) -> bool:
	return town in ["永昌", "武都", "汉中"] or (metres > 680.0 and town not in ["武威", "敦煌"])

func river_x(z:float) -> float:
	return 450.0 + 70.0 * sin(z / 280.0 + phase)

# The inner bank of a meander collects sediment in the slower, shallower water.
func sand_fraction(x:float, z:float) -> float:
	var bend := sin(z / 280.0 + phase)
	var inward := -(x - river_x(z)) * signf(bend)
	return smoothstep(0.58, 0.92, absf(bend)) * smoothstep(5.0,19.0,inward) * (1.0-smoothstep(28.0,40.0,inward)) * smoothstep(8.0,32.0,absf(z+65.0))

func sand_point() -> Vector2:
	var z := 130.0 + 280.0 * fposmod(PI*0.5 - phase - 130.0/280.0, PI)
	return Vector2(river_x(z) - 21.0 * signf(sin(z/280.0 + phase)), z)

func stream_z(run:float) -> float:
	return MOUTH_Z + 46.0*sin(run/129.0) + 15.0*(sin(run/53.0+phase)-sin(phase))

func water_y(run:float) -> float:
	# The rock shelf at the lip holds the upper bed above the plunge pool.
	return RIVER_LEVEL + 0.035 + maxf(run, 0.0)*0.012 + 6.5*smoothstep(FALL_RUN-0.5, FALL_RUN+0.9, run)

func width(run:float) -> float:
	var plunge_pool := 2.8*(1.0-smoothstep(3.0,17.0,absf(run-FALL_RUN+7.0)))
	var spring := 1.0-smoothstep(SPRING_RUN-18.0,SPRING_RUN,run)
	return (4.0 + 2.0*(1.0-clampf(run/SPRING_RUN,0.0,1.0)) + plunge_pool)*spring

func stream_terrain(x:float,z:float,land_y:float) -> float:
	var run := x-mouth_x
	if not has_stream or run < 0.0 or run > SPRING_RUN+14.0: return land_y
	var bank := absf(z-stream_z(run)) - width(run)
	if bank > 34.0: return land_y
	var water := water_y(run)
	# Beyond the wetted shelf the cliff tapers into a sloping shoulder.
	var shoulder := smoothstep(0.0,19.0,bank)
	var wide_drop := smoothstep(FALL_RUN-16.0,FALL_RUN+12.0,run)
	water += 6.5*shoulder*(wide_drop-smoothstep(FALL_RUN-0.5,FALL_RUN+0.9,run))
	var scour := (1.0-smoothstep(2.0,15.0,absf(run-FALL_RUN+6.0)))*(1.0-smoothstep(-3.0,0.0,bank))
	var bed := water - 0.65 - 1.9*scour + 2.1*smoothstep(-1.8, 4.8, bank)
	var edge := maxf(smoothstep(5.0,34.0,bank),smoothstep(SPRING_RUN,SPRING_RUN+14.0,run))
	var channel := lerpf(bed,land_y,edge)
	# Inside the main channel its deeper bed continues beneath the junction.
	return lerpf(land_y,channel,smoothstep(0.0,13.0,run))

func near_stream(x:float,z:float,margin:float) -> bool:
	var run := x-mouth_x
	return has_stream and run >= 0.0 and run <= SPRING_RUN and absf(z-stream_z(run)) <= width(run)+margin

func deep_water(x:float,z:float,ground_y:float) -> bool:
	if not near_stream(x,z,0.0): return false
	return water_y(x-mouth_x)-ground_y > 0.85

func observation_at(x:float,z:float) -> String:
	if near_stream(x,z,7.0):
		if absf(x-mouth_x-FALL_RUN) < 12.0: return "瀑布"
		return "溪流"
	if sand_fraction(x,z) > 0.71: return "沙滩"
	if absf(x-river_x(z)) < 22.0: return "河水"
	return ""

func make_stream() -> MeshInstance3D:
	var sections := PackedFloat32Array()
	for i in range(0,int(SPRING_RUN)+1,4): sections.append(float(i))
	for offset in [-0.5,0.2,0.9]: sections.append(FALL_RUN+offset)
	sections.sort()
	var mesh_builder := SurfaceTool.new()
	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sections.size()-1:
		var points: Array[Vector3] = []
		for run in [sections[i],sections[i+1]]:
			for side in [-1.0,1.0]:
				points.append(Vector3(mouth_x+run,water_y(run),stream_z(run)+side*width(run)))
		for j in [0,2,1,1,2,3]:
			mesh_builder.set_uv(Vector2(j%2,points[j].x-mouth_x))
			mesh_builder.add_vertex(points[j])
	mesh_builder.generate_normals()
	var water := MeshInstance3D.new()
	water.name = "MountainStream"
	water.mesh = mesh_builder.commit()
	var material := ShaderMaterial.new()
	material.shader = preload("res://atlas/stream_water.gdshader")
	material.set_shader_parameter("fall_run",FALL_RUN)
	water.material_override = material
	var spray := CPUParticles3D.new()
	spray.amount = 96
	spray.lifetime = 0.63
	spray.preprocess = spray.lifetime
	spray.position = Vector3(mouth_x+FALL_RUN-0.65,water_y(FALL_RUN-1.0)+0.18,stream_z(FALL_RUN))
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(0.35,0.15,width(FALL_RUN)*0.76)
	spray.direction = Vector3(-0.35,1.0,0.0)
	spray.spread = 34.0
	spray.initial_velocity_min = 1.8
	spray.initial_velocity_max = 4.2
	spray.gravity = Vector3(0.0,-9.8,0.0)
	var droplet := QuadMesh.new()
	droplet.size = Vector2(0.041,0.075)
	var droplets := StandardMaterial3D.new()
	droplets.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	droplets.albedo_color = Color(0.76,0.88,0.89,0.53)
	droplets.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	droplet.material = droplets
	spray.mesh = droplet
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.visibility_range_end = 110.0
	water.add_child(spray)
	return water

func make_bank_rocks(land,seed_value:int) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 97
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = preload("res://atlas/botany.gd").new().rock(seed_value)
	mm.instance_count = 125
	for i in mm.instance_count:
		var run := FALL_RUN + rng.randf_range(-31.0,24.0) if i < 77 else rng.randf_range(27.0,SPRING_RUN)
		var side := -1.0 if i%2 == 0 else 1.0
		var lateral := width(run) * rng.randf_range(0.76,1.8)
		var x := mouth_x + run
		var z := stream_z(run) + side*lateral
		var size := rng.randf_range(0.5,3.6)
		var at := Vector3(x,land.height_at(x,z)-size*0.12,z)
		var shape := Vector3(size*1.7,size*1.5,size)
		var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(shape)
		mm.set_instance_transform(i,Transform3D(basis,at))
	var rocks := MultiMeshInstance3D.new()
	rocks.multimesh = mm
	var material := ShaderMaterial.new()
	material.shader = preload("res://atlas/local_rock.gdshader")
	material.set_shader_parameter("damp",0.85)
	rocks.material_override = material
	return rocks
