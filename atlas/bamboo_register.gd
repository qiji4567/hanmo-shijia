extends Node3D
## Bound strips held by the county clerk. Ink is illustrative and does
## not feed the storehouse or change the simulated ledger.
const Builder=preload("res://atlas/country_settlement.gd").Builder
const LINES=["倉曹簿","東里入粟","西里入麥","南鄉入豆","北鄉入穀","轉運記","發往縣倉","車馬有數","核其封識","書佐校之","入庫訖"]
static var strips:ArrayMesh
static var wood:StandardMaterial3D
var close:=false

static func prepare():
	if strips!=null:return
	var b=Builder.new()
	for j in 11:
		var x=(j-5)*.0205
		var z=.006*sin(j*1.5)+.009*absf(j-5.)/5.
		var h=.235+.004*sin(j*2.2)
		var tone=Color("#d6a45e").lerp(Color("#996737"),.17+.26*(1.+sin(j*5.)))
		b.box(Vector3(x,0.,z),Vector3(.0196,h,.007),tone)
		for k in 4:
			var width=.00037+.0003*absf(sin(k+j))
			var grain=Vector3(x-.007+.004*k,.008*cos(j*k),z+.00359)
			b.box(grain,Vector3(width,h*.82,.0001),tone*.81)
		for y in [-.084,.084]:
			b.box(Vector3(x,y,z),Vector3(.0207,.0047,.0105),Color("#423328"))
			b.box(Vector3(x+.0093,y,z),Vector3(.002,.007,.014),Color("#604732"))
	strips=b.finish()
	wood=StandardMaterial3D.new()
	wood.vertex_color_use_as_albedo=true
	wood.albedo_color=Color(.66,.58,.49)
	wood.roughness=.8
	wood.cull_mode=BaseMaterial3D.CULL_DISABLED

func _ready():
	prepare()
	var slats=MeshInstance3D.new()
	slats.mesh=strips
	slats.material_override=wood
	add_child(slats)
	for j in 11:
		var ink=Label3D.new()
		ink.font_size=40
		ink.pixel_size=.000366
		ink.outline_size=0
		ink.modulate=Color("#2b1d10")
		ink.double_sided=false
		ink.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ink.rotation.y=PI
		ink.text="\n".join(LINES[j].split(""))
		ink.position=Vector3((j-5)*.0205,.022,.006*sin(j*1.5)+.009*absf(j-5.)/5.-.0042)
		ink.visibility_range_end=4.8
		add_child(ink)

func hold(body):
	var l=body.to_local(body.palm(0))
	var r=body.to_local(body.palm(1))
	var span:Vector3=r-l
	var x=span.normalized()
	if span.length()<.09 or absf(x.y)>.91:
		hide()
		return
	show()
	var z=x.cross(Vector3.UP).normalized()
	var axes=Basis(x,z.cross(x),z).rotated(x,body.page_angle)
	var origin:Vector3=(l+r)*.5+axes.y*.023-axes.z*.007
	transform=Transform3D(axes.scaled_local(Vector3(clampf(span.length()/.206,.93,1.08),1.,1.)),origin)
