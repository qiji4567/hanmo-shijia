extends Node3D

const Builder = preload("res://atlas/local_mesh_builder.gd")
const CREAM := Color("#efe6d5")
const DARK := Color("#302e2b")
const HOOF := Color("#48413c")
const NECK_ROOT := Vector3(.39, 1.19, 0)
const POLL := Vector3(.55, .53, 0)

# Fur coordinates belong to the articulated part. Stripes move with the coat
# when the neck bends and when each leg lifts.
const COAT_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform int part;
uniform float pattern;
varying vec3 skin;
void vertex() { skin = VERTEX; }
void fragment() {
	vec3 p = skin;
	float field;
	float width = .08;
	if (part == 0) {
		float rump = 1.0 - smoothstep(-.77,-.19,p.x);
		float flank = p.y-1.10;
		field = 6.7*p.x + 4.4*rump*flank + 4.8*rump*flank*flank;
		field += .19*sin(10.0*p.x+6.2*p.y+pattern) + .35*cos(6.8*p.y+pattern);
		field += .36*smoothstep(-.15,.13,flank)*sin(7.0*p.x+pattern);
		width += .12*smoothstep(.03,.32,abs(p.z));
	} else if (part == 1) {
		field = 7.8*p.x + 2.4*p.y + .18*sin(8.0*p.y+pattern);
	} else if (part == 2) {
		field = 6.5*p.x + 15.3*p.y + 12.5*abs(p.z) + .14*sin(14.*p.y+pattern);
		width = .32;
	} else {
		field = 12.0*p.y + .3*sin(12.0*p.x+pattern);
		width = .25;
	}
	float wave = sin(6.28318*field + pattern);
	float edge = clamp(fwidth(wave), .015, 1.0);
	float white = smoothstep(width-edge,width+edge,wave);
	vec3 coat = mix(vec3(.033,.030,.027),vec3(.80,.76,.67),white);
	if (part == 0) {
		float belly = 1.0-smoothstep(.74,.92,p.y);
		coat = mix(coat,vec3(.69,.65,.57),belly*.88);
	}
	ALBEDO = coat;
	ROUGHNESS = .94;
	SPECULAR = .16;
}
"""

@export var pattern_variant := 0

static var parts := {}
static var fur: Shader
static var plain: StandardMaterial3D
var neck: Node3D
var head: Node3D
var tail: Node3D
var upper_legs: Array[Node3D] = []
var lower_legs: Array[Node3D] = []

static func make_parts() -> void:
	if not parts.is_empty():
		return
	fur = Shader.new()
	fur.code = COAT_SHADER
	plain = StandardMaterial3D.new()
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	plain.roughness = .91
	plain.vertex_color_use_as_albedo = true
	plain.vertex_color_is_srgb = true

	var b := Builder.new()
	b.loft([Vector4(-.91,1.08,.04,.04), Vector4(-.83,1.10,.22,.20),
		Vector4(-.62,1.11,.30,.25), Vector4(-.39,1.09,.30,.24),
		Vector4(-.12,1.04,.32,.267), Vector4(.15,1.04,.34,.258),
		Vector4(.37,1.09,.33,.24), Vector4(.52,1.11,.25,.202),
		Vector4(.58,1.13,.13,.13), Vector4(.60,1.16,.03,.03)], CREAM, CREAM, 20)
	parts.body = b.finish()
	b = Builder.new()
	b.loft([Vector4(-.13,-.02,.22,.18), Vector4(.04,.075,.24,.185),
		Vector4(.19,.19,.245,.163), Vector4(.34,.34,.216,.145),
		Vector4(.48,.47,.168,.126), Vector4(.56,.51,.115,.11)], CREAM, CREAM, 18)
	parts.neck = b.finish()
	b = Builder.new()
	b.loft([Vector4(-.08,-.005,.075,.087), Vector4(.02,-.017,.148,.13),
		Vector4(.12,-.047,.164,.12), Vector4(.22,-.094,.131,.103),
		Vector4(.32,-.15,.099,.083), Vector4(.445,-.191,.074,.07)], CREAM, CREAM, 16)
	parts.head = b.finish()

	b = Builder.new()
	b.loft([Vector4(.375,-.167,.084,.077), Vector4(.45,-.197,.087,.083),
		Vector4(.508,-.203,.074,.078), Vector4(.529,-.201,.045,.063),
		Vector4(.533,-.20,.008,.009)], Color("#514945"), Color("#615651"), 14)
	for side in [-1.,1.]:
		b.ellipsoid(Vector3(.125,.014,.119*side), Vector3(.028,.023,.013), DARK)
		b.ellipsoid(Vector3(.13,.022,.130*side), Vector3(.007,.006,.004), Color("#aaa18a"))
		b.ellipsoid(Vector3(.478,-.177,.076*side), Vector3(.025,.013,.010), DARK)
		var root := Vector3(-.009,.071,.067*side)
		var mid := root + Vector3(-.046,.124,.046*side)
		var tip := mid + Vector3(-.016,.082,.026*side)
		b.tube(root, mid, .033,.047, CREAM, 10)
		b.tube(mid, tip, .047,.016, CREAM, 10)
		b.tube(tip, tip+Vector3(-.002,.025,.007*side), .017,.004, DARK, 10)
		b.ellipsoid(mid+Vector3(.034,.002,.007*side),Vector3(.015,.055,.024), DARK)
	parts.features = b.finish()

	# Short upright mane along the top of the neck, thinning toward the poll.
	b = Builder.new()
	for i in 24:
		var t := i/23.
		var crest := Vector3(-.08+.62*t, .218+.43*t, 0)
		var bristles := Vector3(-.045, .068+.014*sin(i*2.8), 0)
		var color := DARK if i%6 < 4 else CREAM
		b.tube(crest, crest+bristles, .030, .013, color, 7)
	parts.mane = b.finish()
	b = Builder.new()
	var switch := Vector3(-.17,-.51,.013)
	b.tube(Vector3.ZERO,Vector3(-.12,-.21,.012), .032,.023,CREAM)
	b.tube(Vector3(-.12,-.21,.012),switch, .023,.019,CREAM)
	b.tube(switch,switch+Vector3(-.016,-.092,0), .020,.047,DARK)
	b.tube(switch+Vector3(-.016,-.092,0),switch+Vector3(.001,-.235,.014), .047,.007,DARK)
	parts.tail = b.finish()

	for hind in [false,true]:
		b = Builder.new()
		var knee := knee_position(hind)
		var muscle := Vector3(.10 if hind else -.015,-.21,0)
		b.tube(Vector3.ZERO, muscle, .126 if hind else .087, .10 if hind else .068, CREAM, 12)
		b.tube(muscle,knee,.10 if hind else .068,.046, CREAM,12)
		b.ellipsoid(knee,Vector3(.054,.060,.044),CREAM)
		parts["thigh" if hind else "arm"] = b.finish()
		b = Builder.new()
		var ankle := ankle_position(hind)
		b.tube(Vector3.ZERO,ankle, .040,.026,CREAM,10)
		b.ellipsoid(ankle,Vector3(.041,.046,.034),CREAM)
		b.tube(ankle,ankle+Vector3(.032,-.083,0),.033,.032, CREAM,10)
		parts["hind_cannon" if hind else "fore_cannon"] = b.finish()
	b = Builder.new()
	b.loft([Vector4(-.046,.014,.026,.032),Vector4(-.021,.021,.034,.048),
		Vector4(.026,.016,.033,.049),Vector4(.066,.006,.023,.042),
		Vector4(.082,-.002,.012,.027)], HOOF,HOOF,12)
	parts.hoof = b.finish()

static func knee_position(hind: bool) -> Vector3:
	return Vector3(-.091 if hind else .005,-.485,0)

static func ankle_position(hind: bool) -> Vector3:
	return Vector3(.054 if hind else -.008,-.411,0)

func attach(parent: Node3D, key: String, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	result.mesh = parts[key]
	result.material_override = material
	result.position = at
	parent.add_child(result)
	return result

func _ready() -> void:
	make_parts()
	var coats: Array[ShaderMaterial] = []
	for region in 4:
		var coat := ShaderMaterial.new()
		coat.shader = fur
		coat.set_shader_parameter("part",region)
		coat.set_shader_parameter("pattern",fposmod(pattern_variant*2.39996,TAU))
		coats.append(coat)
	attach(self,"body",coats[0])
	neck = attach(self,"neck",coats[1],NECK_ROOT)
	attach(neck,"mane",plain)
	head = attach(neck,"head",coats[2],POLL)
	attach(head,"features",plain)
	tail = attach(self,"tail",plain, Vector3(-.837,1.224,0))
	for hind in [false,true]:
		for side in [-1,1]:
			var origin := Vector3(-.583 if hind else .344,.998,.149*side)
			var upper := attach(self,"thigh" if hind else "arm",coats[3],origin)
			var lower := attach(upper,"hind_cannon" if hind else "fore_cannon",coats[3],knee_position(hind))
			attach(lower,"hoof",plain,ankle_position(hind)+Vector3(.04,-.084,0))
			upper_legs.append(upper)
			lower_legs.append(lower)
	pose(0.,0.,0.)

func pose(gait_phase: float, stride: float, grazing: float) -> void:
	if neck == null:
		return
	var reach := clampf(grazing,0.,1.)
	var speed := clampf(stride,0.,1.)
	neck.rotation.z = -1.82*reach + .034*sin(2.*gait_phase)*speed
	head.rotation.z = .92*reach
	tail.rotation.x = (.06+.16*speed)*sin(gait_phase+.6)
	# Four-beat walking gait, with each hind foot following its forefoot.
	for i in upper_legs.size():
		var cycle := gait_phase + (PI if i%2 == 1 else 0.) + (.57*PI if i >= 2 else 0.)
		upper_legs[i].rotation.z = speed*.38*sin(cycle)
		var swing := maxf(0.,cos(cycle))
		lower_legs[i].rotation.z = speed*swing*(-.46 if i < 2 else .38)

func running_pose(phase: float, stride: float) -> void:
	pose(phase,stride,0.)
	neck.rotation.z += .10*sin(phase)
	for i in upper_legs.size():
		var swing := phase + (2.8 if i>=2 else 0.) + (.58 if i%2==1 else 0.)
		upper_legs[i].rotation.z = sin(swing)*.85*stride
		lower_legs[i].rotation.z = maxf(0.,cos(swing))*stride*(-.95 if i<2 else .90)

func fallen_pose(progress: float) -> void:
	for i in upper_legs.size():
		upper_legs[i].rotation.z = lerp_angle(upper_legs[i].rotation.z,.27 if i%2==0 else -.18,progress)
		lower_legs[i].rotation.z = lerp_angle(lower_legs[i].rotation.z,-.62 if i<2 else .55,progress)
	neck.rotation.z = -.37*progress
	head.rotation.z = .20*progress
	tail.rotation.x = 0.
