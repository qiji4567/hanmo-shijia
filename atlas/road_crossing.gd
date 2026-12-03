extends RefCounted

enum Style { TIMBER, STONE_ARCH, LONG_BRIDGE }
const WOOD := Color("#74583a")
const FLAGSTONE := Color("#999083")
const MASONRY := Color("#78766b")

var a:Vector3
var b:Vector3
var width:float
var style:int
var length:float
var rise:float
var axis:Vector2
var side:Vector3
var deck:float
var spans:int

func _init(start:Vector3,end:Vector3,road_width:float,water:float) -> void:
	a = start
	b = end
	width = road_width
	var direction := Vector2(b.x-a.x,b.z-a.z)
	length = direction.length()
	axis = direction.normalized()
	side = Vector3(-axis.y,0.,axis.x)
	style = Style.TIMBER if length < 9. else (Style.STONE_ARCH if length <= 34. else Style.LONG_BRIDGE)
	spans = ceili(length/29.) if style == Style.LONG_BRIDGE else 1
	rise = minf(5.9,length*.12)
	deck = maxf(water+(.65 if style == Style.TIMBER else 1.8),(a.y+b.y)*.5+rise)

func point(t:float) -> Vector3:
	var p := a.lerp(b,t)
	var crown := 4.*t*(1.-t) if style != Style.LONG_BRIDGE else smoothstep(0.,.21,minf(t,1.-t))
	p.y = lerpf(p.y,deck,crown)
	return p

func height_at(p:Vector2) -> float:
	var delta := p-Vector2(a.x,a.z)
	var along := delta.dot(axis)
	if along < 0. or along > length or absf(delta.cross(axis)) > width*.5: return -INF
	return point(along/length).y

func _intrados(t:float,deck_height:float,spring:float,crown:float) -> float:
	if style == Style.TIMBER: return deck_height-.22
	var x := 2.*fposmod(t*spans,1.)-1.
	var arc := sqrt(maxf(0.,1.-x*x))
	return minf(deck_height-.29,lerpf(spring,crown,arc))

func append_to(builder,origin:Vector2,water:float) -> void:
	var shift := Vector3(origin.x,0.,origin.y)
	var timber := style == Style.TIMBER
	var surface := WOOD if timber else FLAGSTONE
	var kind := 2. if timber else 5.
	var fill := WOOD.darkened(.18) if timber else MASONRY
	var half := side*width*.5
	var spring := minf(water-.35,minf(a.y,b.y)-.6)
	var crown := deck-.32
	var segments := spans * clampi(ceili(length/spans/(.36 if timber else .65)),12,48)
	for i in segments:
		var t := float(i)/segments
		var u := float(i+1)/segments
		var p := point(t)-shift
		var q := point(u)-shift
		var low_p := Vector3(p.x,_intrados(t,p.y,spring,crown),p.z)
		var low_q := Vector3(q.x,_intrados(u,q.y,spring,crown),q.z)
		builder.quad(p-half,q-half,q+half,p+half,surface.lightened(.035*cos(i*5.13)),kind)
		builder.quad(low_p+half,low_q+half,low_q-half,low_p-half,fill.darkened(.19),kind)
		builder.quad(p-half,low_p-half,low_q-half,q-half,fill,kind)
		builder.quad(q+half,low_q+half,low_p+half,p+half,fill,kind)
		if not timber:
			for edge in [-half,half]:
				var ledge:Vector3 = edge.normalized()*.14
				var cap := Vector3.UP*.48
				builder.quad(p+edge+cap,q+edge+cap,q+edge-ledge+cap,p+edge-ledge+cap,FLAGSTONE,kind)
				builder.quad(p+edge,p+edge+cap,q+edge+cap,q+edge,MASONRY,kind)
				builder.quad(q+edge-ledge,q+edge-ledge+cap,p+edge-ledge+cap,p+edge-ledge,MASONRY,kind)
	var support_count := spans+1 if not timber else 2
	for i in support_count:
		var p := point(float(i)/(support_count-1))-shift
		var depth := maxf(.6,p.y-water+1.25)
		builder.box(p-Vector3.UP*(depth*.5+.13),Vector3(width*.89,depth,width*.89),fill,kind)
	if not timber: return
	var rails := maxi(2,ceili(length/1.6))
	for edge in [-half,half]:
		for i in rails+1:
			var p:Vector3 = point(float(i)/rails)-shift+edge
			builder.box(p+Vector3.UP*.38,Vector3(.1,.78,.1),WOOD,2.)
			if i < rails:
				var q:Vector3 = point(float(i+1)/rails)-shift+edge
				builder.beam(p+Vector3.UP*.72,q+Vector3.UP*.72,.083,WOOD)
