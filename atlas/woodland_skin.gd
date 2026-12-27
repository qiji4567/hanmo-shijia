extends RefCounted
## Sections are specified in metres in the animal's rest space. Each carries
## two adjacent bone IDs and a continuous weight around the joint.
const WITHERS := 26
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var p := PackedVector3Array()
var canine := false
var pup := false
var fawn := false
var back := Color("#6e3f27")
var flank := Color("#985530")
var cream := Color("#ead4af")
var dark := Color("#36261f")

func make(points:PackedVector3Array,wolf:bool,stag:bool,young_wolf:bool=false,young_deer:bool=false) -> ArrayMesh:
	p = points
	canine = wolf
	pup = wolf and young_wolf
	fawn = not wolf and young_deer
	if fawn:
		back=Color("#884829")
		flank=Color("#b56732")
		cream=Color("#f3debd")
	if wolf:
		back = Color("#58504a")
		flank = Color("#9c8b74")
		cream = Color("#ddd1ba")
		dark = Color("#372e2a")
		if pup:
			back = Color("#4b403c")
			flank = Color("#887466")
			cream = Color("#c9b39d")
	_body()
	_face(stag)
	_tail()
	for i in 4: _leg(i)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_TEX_UV2] = uv2
	data[Mesh.ARRAY_BONES] = bones
	data[Mesh.ARRAY_WEIGHTS] = weights
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func _vertex(at:Vector3,tint:Color,blend:Vector3,zone:float) -> void:
	vertices.append(at)
	uv.append(Vector2(at.x,at.y))
	uv2.append(Vector2(at.z,zone))
	colors.append(tint)
	bones.append(int(blend.x))
	bones.append(int(blend.y))
	bones.append(0)
	bones.append(0)
	weights.append(1.-blend.z)
	weights.append(blend.z)
	weights.append(0.)
	weights.append(0.)

func _section(at:Vector3,axis:Vector3,rv:float,rw:float,blend:Vector3,
		upper:Color,middle:Color,lower:Color,sides:int,zone:float=1.) -> void:
	var right := Vector3.BACK if absf(axis.z)<.9 else Vector3.UP
	var up := right.cross(axis).normalized()
	right = axis.cross(up).normalized()
	for j in sides:
		var angle := TAU*j/sides
		var tint := lower.lerp(middle,smoothstep(-.85,-.25,cos(angle)))
		tint = tint.lerp(upper,smoothstep(.18,.98,cos(angle)))
		_vertex(at+up*(cos(angle)*rv)+right*(sin(angle)*rw),tint,blend,zone)

func _stitch(start:int,sides:int) -> void:
	var stop := vertices.size()
	for i in range(start,stop,sides):
		for j in sides:
			var here := i+j
			var after := i+(j+1)%sides
			var before := i+(j-1+sides)%sides
			var prev := here if i==start else here-sides
			var next := here if i+sides>=stop else here+sides
			var normal := (vertices[after]-vertices[before]).cross(vertices[next]-vertices[prev]).normalized()
			normals.append(normal)
			if next!=here:
				indices.append_array(PackedInt32Array([here,next,after,next,after+sides,after]))
	for j in range(1,sides-1):
		indices.append_array(PackedInt32Array([start,start+j,start+j+1,
			stop-sides,stop-sides+j+1,stop-sides+j]))

func _oval(center:Vector3,r:Vector3,tint:Color,bone:int,zone:float=0.,sides:int=10) -> void:
	var start := vertices.size()
	for i in 9:
		var a := lerpf(-1.55,1.55,i/8.)
		_section(center+Vector3.RIGHT*(r.x*sin(a)),Vector3.RIGHT,r.y*cos(a),r.z*cos(a),
			Vector3(bone,bone,0.),tint,tint,tint,sides,zone)
	_stitch(start,sides)

func _pipe(path:Array,radii:Array,tint:Color,bone:int,sides:int=8) -> void:
	var start := vertices.size()
	for j in path.size():
		var axis:Vector3 = path[mini(j+1,path.size()-1)]-path[maxi(0,j-1)]
		_section(path[j],axis,radii[j],radii[j],Vector3(bone,bone,0.),
			tint.lightened(.08),tint,tint.darkened(.19),sides,0.)
	_stitch(start,sides)

func _body() -> void:
	# x, y, sagittal radius, lateral radius, inclination, first bone,
	# second bone, second weight. One continuous surface to the nose.
	var sections := [
		[-.685,.90,.03,.03,0.,0,0,0.],[-.659,.91,.128,.105,0.,0,0,0.],
		[-.593,.921,.204,.16,0.,0,0,0.],[-.49,.923,.239,.186,0.,0,0,0.],
		[-.40,.911,.248,.183,0.,0,1,.05],[-.279,.892,.232,.16,0.,0,1,.19],
		[-.178,.869,.231,.158,0.,0,1,.38],[-.058,.849,.251,.176,0.,0,1,.61],
		[.064,.84,.277,.199,0.,0,1,.84],[.166,.846,.294,.202,0.,0,1,.96],
		[.25,.864,.302,.187,.09,1,2,.06],[.319,.898,.29,.168,.28,1,2,.20],
		[.379,.964,.246,.146,.51,1,2,.45],[.42,1.028,.205,.131,.7,1,2,.69],
		[.465,1.108,.171,.119,.85,1,2,.89],[.514,1.191,.147,.105,.95,2,3,.21],
		[.553,1.27,.134,.092,1.,2,3,.55],[.59,1.355,.116,.087,.95,2,3,.94],
		[.617,1.413,.112,.088,.83,3,4,.19],[.646,1.457,.126,.094,.54,3,4,.52],
		[.691,1.479,.135,.106,.16,3,4,.86],[.751,1.482,.124,.101,-.12,4,4,0.],
		[.797,1.476,.095,.083,-.28,4,4,0.],[.836,1.459,.076,.068,-.39,4,4,0.],
		[.913,1.423,.066,.062,-.39,4,4,0.],[.981,1.391,.055,.059,-.39,4,4,0.],
		[1.021,1.381,.041,.051,-.33,4,4,0.],[1.04,1.373,.02,.037,-.33,4,4,0.]]
	if canine:
		sections = [
			[-.68,.701,.052,.048,0.,0,0,0.],[-.632,.698,.137,.121,0.,0,0,0.],
			[-.556,.698,.187,.161,0.,0,0,0.],[-.464,.701,.209,.179,0.,0,0,0.],
			[-.352,.716,.194,.166,0.,0,1,.12],[-.24,.711,.186,.149,0.,0,1,.26],
			[-.098,.687,.21,.165,0.,0,1,.54],[.022,.681,.237,.184,0.,0,1,.79],
			[.143,.678,.257,.197,0.,0,1,.94],[.234,.703,.276,.19,.07,1,2,.06],
			[.305,.733,.289,.179,.18,1,2,.19],[.371,.781,.274,.17,.34,1,2,.56],
			[.428,.827,.249,.163,.48,1,2,.76],[.487,.879,.221,.15,.56,2,3,.48],
			[.536,.916,.191,.132,.55,2,3,.88],[.581,.953,.158,.124,.44,3,4,.39],
			[.642,.974,.157,.136,.21,3,4,.86],[.706,.984,.14,.133,-.06,4,4,0.],
			[.774,.981,.109,.109,-.24,4,4,0.],[.813,.966,.077,.085,-.16,4,4,0.],
			[.879,.952,.065,.072,-.13,4,4,0.],[.94,.946,.054,.062,-.04,4,4,0.],
			[.971,.945,.038,.052,-.02,4,4,0.]]
	if pup:
		# Keep the neck, jaw and ear pivots compatible with the adult pose.
		# The skull is rounder and wider, with a steeper brow and short snout.
		while sections.back()[0]>.5: sections.pop_back()
		sections.append_array([
			[.536,.929,.198,.151,.55,2,3,.88],[.581,.96,.196,.151,.44,3,4,.39],
			[.642,.984,.19,.165,.21,3,4,.86],[.706,.993,.171,.157,-.06,4,4,0.],
			[.762,.989,.136,.133,-.24,4,4,0.],[.798,.973,.088,.103,-.16,4,4,0.],
			[.827,.959,.073,.083,-.13,4,4,0.],[.86,.95,.058,.068,-.04,4,4,0.],
			[.892,.95,.041,.056,-.02,4,4,0.]])
		for ring in sections:
			var belly := 1.-smoothstep(.05,.47,absf(ring[0]+.17))
			ring[1] -= .022*belly
			ring[2] += .033*belly
			ring[3] += .027*belly
	if fawn:
		# A shorter muzzle, wider forehead and shallower chest leave the
		# legs proportionally long. Preserve the hoof and neck pivots.
		for ring in sections:
			var skull:=smoothstep(.54,.72,ring[0])*(1.-smoothstep(.75,.92,ring[0]))
			ring[2]*=1.+.18*skull-.091*(1.-smoothstep(.15,.44,ring[0]))
			ring[3]*=1.+.18*skull-.10*(1.-smoothstep(.15,.44,ring[0]))
			if ring[0]>.79:
				ring[0]=.79+.71*(ring[0]-.79)
				ring[1]+=.016
	var start := vertices.size()
	# Split long sections around the shoulder. Interpolate the rest profile
	# and skin parameter separately to avoid blending bone indices.
	for i in sections.size():
		var ring:Array=sections[i]
		var from:=Vector3(ring[5],ring[6],ring[7])
		_trunk_ring(ring,from)
		if i==0 or i+2>=sections.size() or ring[0]<-.6 or ring[0]>.57:continue
		var next:Array=sections[i+1]
		var mid:Array=ring.duplicate()
		for j in 5:
			mid[j]=(.5625*(ring[j]+next[j])-.0625*(sections[i-1][j]+sections[i+2][j]))
		var joint:float=lerpf(ring[5],ring[6],ring[7])*.5+lerpf(next[5],next[6],next[7])*.5
		_trunk_ring(mid,Vector3(floorf(joint),ceilf(joint),fposmod(joint,1.)))
	_stitch(start,28)

func _trunk_ring(ring:Array,blend:Vector3) -> void:
	if blend.x==1. and blend.y==2.:
		var t:=blend.z*2.
		blend=Vector3(1,WITHERS,t) if t<1. else Vector3(WITHERS,2,t-1.)
	var axis:=Vector3(cos(ring[4]),sin(ring[4]),0.)
	var side:=flank if canine else flank.darkened(.16*smoothstep(.24,.51,ring[0]))
	var crown:=back.darkened(.21) if ring[0]>.81 else back
	_section(Vector3(ring[0],ring[1],0.),axis,ring[2],ring[3],blend,crown,side,cream,28,2.)

func _face(stag:bool) -> void:
	var nose := Vector3(.977,.966,0.) if canine else Vector3(1.033,1.382,0.)
	if fawn: nose=Vector3(.963,1.398,0.)
	if pup: nose = Vector3(.898,.968,0.)
	_oval(nose,Vector3(.037,.031,.054),Color("#231b19"),4,3.,14)
	var jaw_end := nose+Vector3(-.034,-.056,0.)
	var jaw_start := p[5]+Vector3(-.025,.002,0.)
	var axis := (jaw_end-jaw_start).normalized()
	var start := vertices.size()
	for i in 7:
		var u := i/6.
		var radius := [.043,.064,.055,.044,.036,.026,.011]
		_section(jaw_start.lerp(jaw_end,u),axis,radius[i],radius[i]+.014,
			Vector3(4,5,smoothstep(0.,.4,u)),dark,cream,cream,12)
	_stitch(start,12)
	for i in 2:
		var side := -1. if i==0 else 1.
		_oval(nose+Vector3(.022,.005,side*.031),Vector3(.011,.008,.009),Color("#110e0c"),4)
		var eye := Vector3(.758,1.011,side*.109) if canine else Vector3(.786,1.495,side*.089)
		if fawn: eye=Vector3(.778,1.495,side*.105)
		if pup: eye = Vector3(.754,1.011,side*.132)
		_oval(eye+Vector3(-.009,.006,-.011*side),Vector3(.043,.024,.013),back.darkened(.13),4,1.)
		_oval(eye,Vector3(.033,.019,.012),dark,4,4.)
		_oval(eye+Vector3(.003,0.,.005*side),Vector3(.021,.013,.009),
			Color("#975d29") if canine else Color("#422515"),4,4.)
		_oval(eye+Vector3(.005,0.,.012*side),Vector3(.011,.010,.004),Color("#16100e"),4,4.)
		_oval(eye+Vector3(.012,.006,.016*side),Vector3(.003,.0024,.0018),Color("#fff6e3"),4,4.)
		# Eyelid rims taper into the cheek and the inner canthus.
		for sign_y in [-1.,1.]:
			var rim:=[]
			var widths:=[]
			for j in 11:
				var u:=j/10.
				var curve:=sin(u*PI)
				rim.append(eye+Vector3(-.035+.068*u,.017*sign_y*curve+.006*(.5-u),side*(.012*curve-.015*u)))
				widths.append(.001+.0028*curve)
			_pipe(rim,widths,dark.darkened(.40) if sign_y>0. else back,4,6)
		var tear:=eye+Vector3(.019,-.008,-.005*side)
		_pipe([tear,tear+Vector3(.019,-.012,-.011*side),tear+Vector3(.036,-.024,-.022*side)],
			[.005,.004,.0008],back.darkened(.24),4)
		for j in 5:
			var sideburn:=nose+Vector3(-.066-.009*(j%3),-.017-.005*(j%2),(.064+.002*(j%3))*side)
			var reach:=Vector3(.052-.024*j,-.029+.011*j,side*(.064+.013*sin(2.3*j)))
			_oval(sideburn,Vector3(.0028,.0022,.0025),back,4,0.,6)
			_pipe([sideburn,sideburn+reach*.46+Vector3.UP*.006,sideburn+reach],[.00085,.00057,.00006],cream.darkened(.33),4,4)
		var ear_base := p[6+i]
		var delta := Vector3(-.044,.156,side*.045) if canine else Vector3(-.075,.158,side*.159)
		if pup:
			ear_base += Vector3(.005,.032,side*.018)
			delta = Vector3(-.021,.115,side*.061)
		_ear_cup(i,ear_base,delta,side)
		if stag: _antlers(side)

func _ear_cup(i:int, at:Vector3, delta:Vector3, side:float) -> void:
	var ear:=vertices.size()
	var axis:=delta.normalized()
	var forward:=Vector3(1.,.04,side*.85).slide(axis).normalized()
	var across:=axis.cross(forward).normalized()
	for j in 13:
		var t:=j/12.
		var profile:=pow(maxf(0.,sin(t*PI)),.81)
		var w:float=.026*(1.-t)+.051*profile+.0025
		if canine: w=.060*(1.-t)+.013*profile+.002
		if pup: w=.047*(1.-t)+.027*profile+.005
		var center:=at+delta*t+Vector3(-.019*sin(t*PI),0.,0.)
		for k in 24:
			var a:=TAU*k/24.
			var r:=sin(a)
			var f:=cos(a)
			var depth:=.28*f+.62*r*r
			var point:=center+w*(forward*depth+across*r)
			var rim:=smoothstep(.57,.95,absf(r))
			var inner:=Color("#935e52").lerp(Color("#ce9c86"),smoothstep(.03,.68,t))
			inner=inner.lerp(cream,.83*rim)
			var outer:=flank.lerp(back,.39+.54*t)
			var tint:=outer.lerp(inner,smoothstep(-.35,.23,f))
			tint=tint.lerp(dark,smoothstep(.77,1.,t)*.69)
			_vertex(point,tint,Vector3(4,6+i,smoothstep(0.,.38,t)),.25)
	_stitch(ear,24)

func _antlers(side:float) -> void:
	var root := p[4]+Vector3(.056,.105,.041*side)
	var a := root+Vector3(-.045,.145,.066*side)
	var b := a+Vector3(-.137,.115,.062*side)
	var c := b+Vector3(-.115,.059,.041*side)
	var ivory := Color("#c6a87f")
	_pipe([root,a,b,c,c+Vector3(-.038,.098,.034*side),c+Vector3(-.024,.189,.015*side)],
		[.029,.022,.021,.017,.012,.002],ivory,4)
	_oval(root+Vector3(0.,.026,0.),Vector3(.034,.013,.034),back,4)
	_pipe([a,a+Vector3(.073,.066,.002*side),a+Vector3(.123,.18,-.017*side)],[.017,.012,.002],ivory,4)
	_pipe([b,b+Vector3(.044,.089,-.015*side),b+Vector3(.058,.216,-.042*side)],[.018,.012,.002],ivory,4)
	_pipe([c,c+Vector3(-.11,.063,.01*side),c+Vector3(-.159,.154,.019*side)],[.015,.009,.002],ivory,4)

func _tail() -> void:
	var start := vertices.size()
	for j in 9:
		var t := j/8.
		var delta := Vector3(-.578,-.519,0.) if canine else Vector3(-.158,-.119,0.)
		if pup: delta *= .72
		var radius:float = [.051,.065,.082,.094,.102,.095,.073,.05,.006][j]
		var at := p[8]+delta*t+Vector3(0.,-.047*sin(t*PI) if canine else .025*sin(t*PI),0.)
		if not canine: radius *= .62
		_section(at,delta,radius,.90*radius,Vector3(8,9,smoothstep(.26,.81,t)),cream,
			dark if canine and t>.68 else flank,dark if canine else cream,12)
	_stitch(start,12)

func _leg(i:int) -> void:
	var base := 10+i*4
	var hind := i>=2
	var start := vertices.size()
	# Blend the fleshy shoulder into the torso; narrow tendons at the hock.
	var sections := [[0,-.41,.021,0,base,.0],[0,-.21,.101,0,base,.09],
		[0,.0,.137,0,base,.26],[0,.25,.126,0,base,.61],[0,.51,.106,0,base,.94],
		[0,.81,.075,base,base+1,.16],[0,1.,.056,base,base+1,.50],
		[1,.21,.055,base,base+1,.84],[1,.47,.047,base+1,base+2,.0],
		[1,.76,.033,base+1,base+2,.09],[1,1.,.038,base+1,base+2,.5],
		[2,.18,.029,base+1,base+2,.91],[2,.57,.022,base+2,base+3,.0],
		[2,.87,.024,base+2,base+3,.14],[2,1.,.029,base+2,base+3,.52],
		[2,1.16,.024,base+2,base+3,.92]]
	for ring in sections:
		var n:int = base+ring[0]
		var at := p[n].lerp(p[n+1],ring[1])
		var r:float = ring[2]
		if hind and n<base+2: r *= 1.24
		if canine and n>=base+1: r *= 1.24
		if pup: r *= 1.15
		var w := r*(.60 if n==base else .81)
		if n==base: at.z *= lerpf(.53,1.,smoothstep(-.32,.27,ring[1]))
		var shade:float=ring[0]+ring[1]
		var color := flank.lerp(cream,smoothstep(.42,2.16,shade)*.69)
		if not canine:
			color=color.lerp(cream,.52*smoothstep(.34,.86,shade)*(1.-smoothstep(.86,1.65,shade)))
		if canine and n==base: color = color.darkened(.19*(1.-ring[1]))
		_section(at,Vector3.DOWN,r,w,Vector3(ring[3],ring[4],ring[5]),color,color,color.darkened(.21),12)
	_stitch(start,12)
	var ankle := p[base+3]
	if canine:
		var paw := Vector3(.097,.041,.068) if pup else Vector3(.079,.041,.051)
		_oval(ankle+Vector3(.026,-.031,0.),paw,cream.darkened(.15),base+3,1.)
		for j in range(-1,2):
			var toe := Vector3(.089-.01*absf(j),-.044,.029*j)
			if pup: toe += Vector3(.015,0.,.009*j)
			_oval(ankle+toe,Vector3(.031,.023,.019),dark,base+3)
	else:
		_pipe([ankle,ankle+Vector3(.018,-.042,0.),ankle+Vector3(.037,-.059,0.)],[.023,.025,.023],dark,base+3)
		for s in [-1.,1.]:
			_oval(ankle+Vector3(.043,-.064,s*.013),Vector3(.046,.026,.015),dark,base+3)
