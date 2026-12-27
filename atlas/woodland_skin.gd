extends RefCounted
## Sections are specified in metres in the animal's rest space. Flank
## vertices may also carry the near upper leg in their third channel.
const WITHERS := 26
const UPPER_LEG:=[10,14,18,22]
const HOOF_CENTER:=Vector3(.043,-.064,0.)
const HOOF_RADIUS:=Vector3(.046,.026,.015)
var trunk_end:=0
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
var cervid := 0
var back := Color("#6e3f27")
var flank := Color("#985530")
var cream := Color("#ead4af")
var dark := Color("#36261f")

func make(points:PackedVector3Array,wolf:bool,stag:bool,young_wolf:bool=false,young_deer:bool=false, breed:=0) -> ArrayMesh:
	cervid=breed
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
	trunk_end=vertices.size()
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
	# Keep the cylindrical shin UV and the continuous coat coordinates.
	data[Mesh.ARRAY_CUSTOM0]=vertices.to_byte_array().to_float32_array()
	var format:=Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},format)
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
		# Taper inside the nose pad before its recessed nostril floor.
		[1.016,1.381,.039,.047,-.33,4,4,0.],[1.026,1.376,.018,.024,-.33,4,4,0.]]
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
	if cervid!=0:
		for ring in sections:
			var shoulder:=smoothstep(.04,.29,ring[0])*(1.-smoothstep(.45,.65,ring[0]))
			if cervid==2:
				ring[2]*=1.+.16*shoulder
				ring[3]*=1.06+.19*shoulder
			else:
				ring[3]*=.91
				ring[2]*=1.-.12*shoulder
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
	if ring[0]>=-.65 and ring[0]<=.41:_couple_flank(28,1.)

func _couple_flank(sides:int,size:float)->void:
	# A thin layer of hide moves over the shoulder blade and haunch.
	# Stay on one flank, leave the spine, throat and midriff on the trunk.
	for j in range(vertices.size()-sides,vertices.size()):
		var at:=vertices[j]
		var hind:=at.x<-.1
		var leg:int=UPPER_LEG[(2 if hind else 0)+(1 if at.z>0. else 0)]
		var origin:=p[leg]
		var drop:=origin.y-at.y
		var centre:=origin.x+drop*(.46 if hind else -.31)
		var mask:=1.-smoothstep(.038,.192 if hind else .165,absf(at.x-centre)/size)
		mask*=smoothstep(.055,.14,absf(at.z)/size)*smoothstep(-.127,.105,drop/size)
		mask*=1.-smoothstep(.19,.347,drop/size)
		if mask<.001:continue
		var pull:=mask*(.205 if hind else .166)*(.68 if pup or fawn else 1.)
		vertices[j].z+=signf(at.z)*mask*(.012 if hind else .009)
		var index:=j*4
		weights[index]*=1.-pull
		weights[index+1]*=1.-pull
		bones[index+2]=leg
		weights[index+2]=pull

static func eye_center(wolf:bool,young:bool,breed:int)->Vector3:
	if wolf:
		return Vector3(.754,1.011,.132) if young else Vector3(.758,1.011,.109)
	var at:=Vector3(.778,1.495,.105) if young else Vector3(.786,1.495,.089)
	at.z*=1.06 if breed==2 else (.91 if breed!=0 else 1.)
	return at

static func eye_slope(wolf:bool,young:bool)->float:
	return (.47 if young else .38) if wolf else (.34 if young else .29)

static func eye_radii(wolf:bool,young:bool)->Vector3:
	var radii:=Vector3(.032,.020,.016) if wolf else Vector3(.034,.020,.016)
	return radii*1.06 if young else radii

# Two strips sit over the eye. The outer rim is fixed to the brow, the
# inner edges share one curved seam when closed. UV stores lid travel
# in the head frame, so even a grazing animal closes along its own up axis.
func _eyelids(eye:Vector3,side:float,skin:Color,rim:Color,radii:Vector3,tag:float)->void:
	var ratio:=radii/Vector3(.041,.024,.021)
	var top:=vertices.size()
	for upper in [true,false]:
		for j in 25:
			var x:=sin((j/24.-.5)*PI)
			var arch:=sqrt(maxf(0.,1.-x*x))
			var seam:=-.005*arch-.003*x
			var gap:=(.021 if upper else -.009)*arch
			for k in 5:
				var v:float=[0.,.13,.38,.74,1.][k]
				var y:=lerpf(seam+gap,(.034 if upper else -.031)*arch-.003*x,v)
				var z:=.006+.009*(1.-arch)*(1.-arch)*(1.-v)+arch*((.020 if upper else .022)*(1.-v*v)-.005*v*v+.004*sin(PI*v))
				var at:=eye+ratio*Vector3((.033+.019*v)*x,y,side*z)
				var shade:=rim.lerp(skin,smoothstep(.015,.37,v))
				shade.a=.5+y*12.*ratio.y
				_vertex(at,shade,Vector3(4.,4.,0.),tag)
				# Preserve the rest-space sample as the eyelid moves.
				uv2[-1].x=at.x
				uv[-1]=Vector2(-gap*ratio.y,side*ratio.z*(.006 if upper else .004)*arch)*(1.-v)
				normals.append(Vector3(x*.61,(.59 if upper else -.5)*v,side).normalized())
				if k==0 or j==0:continue
				var n:=vertices.size()-1
				indices.append_array(PackedInt32Array([n-6,n-1,n,n-6,n,n-5,n,n-1,n-6,n-5,n,n-6]))

	# Tapered upper lashes share both the starting point and motion
	# of the leading edge, including at full closure.
	for j in range(3,22):
		var edge:=top+j*5
		var root:=vertices[edge]
		var travel:=uv[edge]
		var tip:=root+ratio*Vector3(.00036*(j-12),.002+.002*sin(j*1.7),side*(.008+.003*cos(4.*j)))
		var n:=vertices.size()
		for at in [root-Vector3.RIGHT*.00073,root+Vector3.RIGHT*.00073,tip]:
			_vertex(at,rim.darkened(.35),Vector3(4.,4.,0.),tag)
			uv2[-1].x=at.x
			uv[-1]=travel-Vector2(.005*ratio.y if at==tip else 0.,0.)
			normals.append(Vector3.BACK*side)
		indices.append_array(PackedInt32Array([n,n+1,n+2,n+2,n+1,n]))

# Shape each nasal wing and its recessed opening on a single skin. Alpha
# controls how far the rim moves with the chest, zero at the muzzle seam.
func _nose(center:Vector3) -> void:
	var start:=vertices.size()
	const SIDES:=36
	for i in 23:
		var angle:=lerpf(-1.525,1.525,i/22.)
		var forward:=sin(angle)
		for j in SIDES:
			var roll:=TAU*j/SIDES
			var v:=cos(roll)*cos(angle)
			var w:=sin(roll)*cos(angle)
			var azimuth:=atan2(absf(w),forward)
			var along:=(azimuth-(.85 if canine else 1.02))/.49
			var height:=(v-.14+.16*along)/(.31 if canine else .42)
			# The lateral slit narrows towards the cheek. Roll the upper
			# lip outward, leaving the lower margin flatter than the roof.
			var radius:=Vector2(along,height*(1.+.42*along)).length()
			var hollow:=1.-smoothstep(.47,1.08,radius)
			var rim:=1.-smoothstep(.0,.51,absf(radius-1.16))
			var depth:=1.-.32*hollow+(.042+.058*smoothstep(-.5,.85,height))*rim
			var groove:=(1.-smoothstep(.0,.12,absf(w)))*smoothstep(.48,.92,forward)*(1.-smoothstep(.0,.47,v))
			var at:=Vector3(.035*forward*depth-.0038*groove-.005+.004*v,
				.031*v+.003-.004*w*w+.002*rim*height,.055*w*depth*(1.+.30*v))
			var tint:=Color("#2b211e").lerp(Color("#41332e"),.66*rim+.27*smoothstep(.24,.85,v))
			tint=tint.lerp(Color("#080605"),maxf(hollow,groove*.78))
			tint.a=smoothstep(.16,.84,radius)*(1.-smoothstep(1.14,1.94,radius))
			_vertex(center+at,tint,Vector3(4,4,0.),3.)
			# Relative coordinates shared by the four muzzle lengths.
			uv[-1]=Vector2(forward*.035,v*.031)
	_stitch(start,SIDES)

func _face(stag:bool) -> void:
	var nose := Vector3(.977,.966,0.) if canine else Vector3(1.033,1.382,0.)
	if fawn: nose=Vector3(.963,1.398,0.)
	if pup: nose = Vector3(.898,.968,0.)
	_nose(nose)
	var jaw_end := nose+Vector3(-.034,-.056,0.)
	var jaw_start := p[5]+Vector3(-.025,.002,0.)
	var axis := (jaw_end-jaw_start).normalized()
	var start := vertices.size()
	if canine:
		for i in 7:
			var u:=i/6.
			var radius:=[.043,.064,.055,.044,.036,.026,.011]
			_section(jaw_start.lerp(jaw_end,u),axis,radius[i],radius[i]+.014,
				Vector3(4,5,smoothstep(0.,.4,u)),dark,cream,cream,12)
		_stitch(start,12)
	else:
		# Curve the chin up beneath the nose and roll the darker lip
		# over the edge. A nearly closed final ring avoids a flat cap.
		var lip:=Color("#392b27")
		var profile:=[
			[0.,.043,.057],[.16,.061,.071],[.32,.054,.064],[.49,.043,.054],
			[.64,.036,.048],[.76,.032,.043],[.84,.03,.041],[.9,.028,.038],
			[.95,.024,.032],[.987,.018,.023],[1.011,.011,.014],[1.023,.004,.006],
			[1.025,.001,.001]]
		for ring in profile:
			var u:float=ring[0]
			var curl:=smoothstep(.76,1.03,u)
			var centre:=jaw_start.lerp(jaw_end,u)+Vector3.UP*(.009*u+.011*curl)
			var tangent:=axis.rotated(Vector3.BACK,.37*curl)
			var chin:=cream.lerp(lip,smoothstep(.94,1.035,u))
			var rim:=cream.lerp(lip,.82*smoothstep(.83,1.,u))
			_section(centre,tangent,ring[1],ring[2],Vector3(4,5,smoothstep(0.,.48,u)),lip,rim,chin,20)
		_stitch(start,20)
	for i in 2:
		var side := -1. if i==0 else 1.
		var eye:=eye_center(canine,pup or fawn,cervid)
		eye.z*=side
		var radii:=eye_radii(canine,pup or fawn)
		_oval(eye+Vector3(-.009,.006,-.011*side),Vector3(.043,.024,.013),back.darkened(.13),4,1.)
		var first:=vertices.size()
		_oval(eye,radii,dark,4,4.,20)
		for j in range(first,vertices.size()):
			var relative:Vector3=(vertices[j]-eye)/radii
			uv[j]=Vector2(relative.x,relative.y)
		_eyelids(eye,side,back.lerp(flank,.24),dark.darkened(.51),radii,4.5)
		# The face narrows towards the muzzle. Shear both surfaces together
		# so the eyelid cannot sink into the cheek at the outer corner.
		var slope:=side*eye_slope(canine,pup or fawn)
		for j in range(first,vertices.size()):
			vertices[j].z-=slope*(vertices[j].x-eye.x)
			normals[j]=(normals[j]+Vector3.RIGHT*slope*normals[j].z).normalized()
		# Sample the actual cheek triangles. A fixed side offset leaves
		# whisker roots floating beside the shorter calf and roe muzzles.
		for j in 7:
			var row:=trunk_end-(3 if canine else 4)*28
			var arc:=7+j%3
			var k:=row+(arc if side>0. else 27-arc)
			var t:=.16+.118*j
			var base:=vertices[k].lerp(vertices[k+28],t)
			base+=(vertices[k+1]-vertices[k])*(.42*(1.-t))
			var reach:=Vector3(.039-.014*j,-.038+.011*j,side*(.062+.014*sin(2.3*j)))
			var tip:=base+reach
			_oval(base,Vector3(.0017,.0013,.0016),back.darkened(.27),4,0.,6)
			_pipe([base,base+reach*.33+Vector3.UP*.004,base+reach*.71+Vector3.UP*.005,tip],
				[.00053,.00038,.00022,.00004],cream.darkened(.34),4,4)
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

# Transport the cross section along the beam, keeping the fluting continuous
# around bends. Each tine starts inside its parent and ends in a polished tip.
func _beam(path:Array, widths:Array, main:=false) -> void:
	var start:=vertices.size()
	var sides:=16 if main else 10
	var steps:=(path.size()-1)*4
	var normal:=Vector3.BACK
	var length:=0.
	var last:Vector3=path[0]
	for k in steps+1:
		var i:=mini(k/4,path.size()-2)
		var t:=k*.25-i
		var a:Vector3=path[i]
		var b:Vector3=path[i+1]
		var prev:Vector3=path[i-1] if i>0 else a*2.-b
		var next:Vector3=path[i+2] if i+2<path.size() else b*2.-a
		var at:=a.cubic_interpolate(b,prev,next,t)
		var tangent:=(a.cubic_interpolate(b,prev,next,t+.002)-a.cubic_interpolate(b,prev,next,t-.002)).normalized()
		normal=normal.slide(tangent).normalized()
		var up:=normal.cross(tangent)
		length+=at.distance_to(last)
		last=at
		var radius:=lerpf(widths[i],widths[i+1],t)
		var polish:=1.-smoothstep(.003,.017,radius)
		var tint:=Color("#62422b").lerp(Color("#ad8459"),.36+.53*smoothstep(0.,.24,length))
		tint=tint.lerp(Color("#e8d2a6"),polish)
		for j in sides:
			var theta:=TAU*j/sides
			var flute:=cos(6.*theta+.28*sin(length*18.))+.56*sin(3.*theta+length*9.)
			var cross_section:=up*cos(theta)+normal*sin(theta)
			var r:=radius*(1.+.042*flute*(1.-polish))
			_vertex(at+cross_section*r,tint.darkened((1.6-flute)*.075),Vector3(4,4,0.),-1.)
			uv[-1]=Vector2(cos(theta),sin(theta))
			uv2[-1].x=length
	_stitch(start,sides)

func _antlers(side:float) -> void:
	var root:=p[4]+Vector3(.056,.105,.041*side)
	var burr:float=[.031,.022,.039][cervid]
	# A short knobbly coronet sits above each pedicle.
	var axis:=Vector3(-.14,1.,.36*side).normalized()
	var start:=vertices.size()
	for j in 5:
		var r:float=burr*[.84,1.12,1.22,1.12,.84][j]
		var center:=root+axis*(.009+.18*burr*j)
		_section(center,axis,r,r,Vector3(4,4,0.),Color("#b58e6a"),Color("#976f4e"),Color("#876046"),24,0.)
		for k in 24:
			var n:=vertices.size()-24+k
			var ridge:=cos(k*2.62+j*.31)
			vertices[n]=center+(vertices[n]-center)*(1.+.12*ridge)+axis*burr*.072*sin(k*1.57)
			colors[n]=colors[n].lightened(.08*ridge)
	_stitch(start,24)
	if cervid==1:
		var base:=root+Vector3(-.023,.119,.031*side)
		var fork:=base+Vector3(-.032,.098,.016*side)
		_beam([root,base,fork,fork+Vector3(.012,.116,-.008*side)],[.021,.016,.011,.001],true)
		_beam([base,base+Vector3(.044,.046,.012*side),base+Vector3(.058,.105,.016*side)],[.014,.009,.001])
		_beam([fork,fork+Vector3(-.048,.033,.009*side),fork+Vector3(-.068,.084,.011*side)],[.011,.007,.001])
		return
	if cervid==2:
		var brow:=root+Vector3(-.014,.107,.051*side)
		var stem:=root+Vector3(-.062,.207,.137*side)
		var beam:=root+Vector3(-.235,.377,.298*side)
		var crown:=root+Vector3(-.411,.588+.016*side,.346*side)
		_beam([root,brow,stem,beam,crown,crown+Vector3(-.093,.147,-.064*side)],
			[.038,.034,.031,.026,.021,.0015],true)
		_beam([brow,brow+Vector3(.117,.038,.009*side),brow+Vector3(.206,.154,-.042*side)],[.024,.016,.0015])
		_beam([stem,stem+Vector3(.085,.063,.046*side),stem+Vector3(.131,.156,.055*side)],[.021,.012,.0015])
		_beam([beam,beam+Vector3(.112,.097,.041*side),beam+Vector3(.153,.231,-.018*side)],[.023,.014,.0015])
		_beam([crown,crown+Vector3(.052,.073,.018*side),crown+Vector3(.069,.161,-.015*side)],[.018,.012,.0015])
		_beam([crown,crown+Vector3(-.086,.027,.049*side),crown+Vector3(-.163,.103,.078*side)],[.017,.011,.0015])
		return
	var a:=root+Vector3(-.045,.145,.066*side)
	var b:=a+Vector3(-.137,.115,.062*side)
	var c:=b+Vector3(-.115,.059,.041*side)
	_beam([root,a,b,c,c+Vector3(-.038,.098,.034*side),c+Vector3(-.024,.189,.015*side)],
		[.029,.022,.021,.017,.012,.001],true)
	_beam([a,a+Vector3(.073,.066,.002*side),a+Vector3(.123,.18,-.017*side)],[.019,.012,.001])
	_beam([b,b+Vector3(.044,.089,-.015*side),b+Vector3(.058,.216,-.042*side)],[.019,.012,.001])
	_beam([c,c+Vector3(-.11,.063,.01*side),c+Vector3(-.159,.154,.019*side)],[.017,.009,.001])

func _tail() -> void:
	var start := vertices.size()
	for j in 9:
		var t := j/8.
		var delta := Vector3(-.578,-.519,0.) if canine else Vector3(-.158,-.119,0.)
		if pup: delta *= .72
		if cervid==1: delta*=.33
		var radius:float = [.051,.065,.082,.094,.102,.095,.073,.05,.006][j]
		var at := p[8]+delta*t+Vector3(0.,-.047*sin(t*PI) if canine else .025*sin(t*PI),0.)
		if not canine: radius *= .62
		_section(at,delta,radius,.90*radius,Vector3(8,9,smoothstep(.26,.81,t)),cream,
			dark if canine and t>.68 else flank,dark if canine else cream,12)
	_stitch(start,12)

# Transfer the local coat colour and light gradient across the intersection
# of the two surfaces. This runs once per shared skin in bind space.
func _blend_root(index:int,origin:Vector3,sides:=28,size:=1.)->void:
	var at:=vertices[index]
	var drop:=origin.y-at.y
	var blend:=1.-smoothstep(.17,.355,drop/size)
	if blend<=0.:return
	var tint:=Color(0.,0.,0.,0.)
	var slope:=Vector3.ZERO
	var sum:=0.
	# Only sample the matching side of the animal.
	for row in range(0,trunk_end,sides):
		if absf(vertices[row+(sides>>2)].x-at.x)>.158*size:continue
		for col in range(3,(sides>>1)+1):
			var k:=row+(col if at.z>0. else sides-col)
			var d2:=at.distance_squared_to(vertices[k])/(size*size)
			if d2>.026:continue
			var weight:=1./(.001+d2)
			weight*=weight
			tint+=colors[k]*weight
			slope+=normals[k]*weight
			sum+=weight
	if sum<=0.:return
	var lateral:=smoothstep(.043,.127,absf(at.z)/size)
	var amount:=blend*(.64+.36*lateral)
	colors[index]=colors[index].lerp(tint/sum,amount)
	normals[index]=normals[index].lerp(slope.normalized(),amount*.89).normalized()

# Round the centre line near the two main leg joints without shortening
# either bone. The paired support rings on either side take the curvature.
func _limb_centre(base:int,n:int,u:float)->Vector3:
	var at:=p[n].lerp(p[n+1],u)
	var joint:=n+1 if u>.5 else n
	if joint<=base or joint>=base+3:return at
	var band:=.18 if joint==base+1 else .154
	var distance:=absf(n+u-joint)
	if distance>=band:return at
	var t:=1.-distance/band
	return at+(p[joint-1]+p[joint+1]-2.*p[joint])*(.25*band*t*t)

func _leg(i:int) -> void:
	var base:int=UPPER_LEG[i]
	var hind := i>=2
	var start := vertices.size()
	# Blend the fleshy shoulder into the torso; narrow tendons at the hock.
	var sections := [[0,-.41,.021,0,base,.0],[0,-.21,.101,0,base,.09],
		[0,.0,.137,0,base,.26],[0,.25,.126,0,base,.61],[0,.51,.106,0,base,.94],
		[0,.81,.075,base,base+1,.16],[0,.91,.064,base,base+1,.30],
		[0,1.,.059,base,base+1,.50],[1,.092,.057,base,base+1,.69],
		[1,.21,.055,base,base+1,.84],[1,.47,.047,base+1,base+2,.0],
		[1,.76,.033,base+1,base+2,.09],[1,.923,.037,base+1,base+2,.28],
		[1,1.,.038,base+1,base+2,.5],[2,.076,.035,base+1,base+2,.73],
		[2,.18,.029,base+1,base+2,.91],[2,.57,.022,base+2,base+3,.0],
		[2,.87,.024,base+2,base+3,.14],[2,1.,.029,base+2,base+3,.52],
		[2,1.16,.024,base+2,base+3,.92]]
	for ring in sections:
		var n:int = base+ring[0]
		var at := _limb_centre(base,n,ring[1])
		var r:float = ring[2]
		if hind:r*=1.+.24*(1.-smoothstep(1.91,2.23,ring[0]+ring[1]))
		if canine and n>=base+1: r *= 1.24
		if pup: r *= 1.15
		var w := r*(.60 if n==base else .81)
		if n==base: at.z *= lerpf(.53,1.,smoothstep(-.32,.27,ring[1]))
		var shade:float=ring[0]+ring[1]
		var color := flank.lerp(cream,smoothstep(.42,2.16,shade)*.69)
		if not canine:
			color=color.lerp(cream,.52*smoothstep(.34,.86,shade)*(1.-smoothstep(.86,1.65,shade)))
		if canine:
			color=color.darkened(.19*maxf(0.,1.-shade)+.29*smoothstep(.39,1.62,shade))
			if n==base+2:
				var heel:=smoothstep(.54,1.,ring[1])
				r*=1.+.25*heel
				w*=1.+.29*heel
		# Keep the short nap aligned down the limb through elbow and hock
		# flexion. Carry distance along the leg and a seamless circular pair.
		var bind:=Vector3(ring[3],ring[4],ring[5])
		if pup and n==base:
			# Tuck the upper rings below the pelt. Let the foreleg's
			# root follow the ribs through a bow, and the haunch follow
			# the pelvis. Preserve the full elbow and stifle girth.
			var emerge:=smoothstep(.0,.72,shade)
			at.z*=lerpf(.62,1.,emerge)
			w*=lerpf(.65,1.,emerge)
			r*=lerpf(.74,1.,emerge)
			if ring[3]==0:
				bind.x=0. if hind else 1.
				bind.z=smoothstep(-.17,.58,shade)
			color=color.lerp(back,.66*(1.-emerge))
		elif n==base:
			# Narrow the buried end before it reaches the ribs. Match the
			# lighter belly at the elbow without bleaching the outer thigh.
			var emerge:=smoothstep(.02,.81,shade)
			var inset:=.72 if fawn or cervid==1 else .84
			at.z*=lerpf(inset,1.,emerge)
			w*=lerpf(.73,1.,emerge)
			r*=lerpf(.79,1.,emerge)
			if ring[3]==0:
				bind.x=0. if hind else 1.
				bind.z=smoothstep(-.19,.58,shade)
			if not canine:
				var pale:=smoothstep(.02,.29 if hind else .275,p[base].y-at.y)
				color=flank.lerp(cream,pale*(.63 if hind else .78))
		_section(at,Vector3.DOWN,r,w,bind,color,color,color.darkened(.21),12,1.25)
		for j in 12:
			var theta:=TAU*j/12.+i*.73
			uv[-12+j]=Vector2(.30*shade,.052*cos(theta))
			uv2[-12+j].x=.052*sin(theta)
	_stitch(start,12)
	for j in range(start,start+7*12):
		_blend_root(j,p[base])
	var ankle := p[base+3]
	if canine:
		var paw := Vector3(.081,.039,.066) if pup else Vector3(.063,.039,.049)
		var sock:=cream.lerp(flank,.38).darkened(.29)
		_oval(ankle+Vector3(.021,-.031,0.),paw,sock,base+3,1.,14)
		_oval(ankle+Vector3(.022,-.063,0.),Vector3(.042,.010,paw.z*.76),dark,base+3)
		# Four furred digits on the ground, with recessed pads. The two
		# central toes project further than the outer pair.
		for j in [-1.5,-.5,.5,1.5]:
			var outer:=absf(j)>1.
			var digit:=Vector3(.069 if outer else .087,-.043,j*(.034 if pup else .026))
			if pup:digit.x+=.012
			var root:=ankle+digit
			var tint:=sock.darkened(.16 if outer else .07)
			_oval(root,Vector3(.030,.025,.020 if pup else .015),tint,base+3,1.,10)
			_oval(root-Vector3.UP*.022,Vector3(.019,.008,.013),dark,base+3,0.,8)
			var nail:=root+Vector3(.024,-.004,0.)
			_pipe([nail,nail+Vector3(.009,-.002,.001*j),nail+Vector3(.016,-.009,.002*j)],
				[.006,.004,.001],Color("#58493b"),base+3,6)
	else:
		_pipe([ankle,ankle+Vector3(.018,-.042,0.),ankle+Vector3(.037,-.059,0.)],[.023,.025,.023],dark,base+3)
		for s in [-1.,1.]:
			_oval(ankle+HOOF_CENTER+Vector3(0.,0.,s*.013),HOOF_RADIUS,dark,base+3)
