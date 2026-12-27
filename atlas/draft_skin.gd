extends "res://atlas/woodland_skin.gd"
## Independent equine loft. The shared section builder supplies normals, ring
## stitching and flank weights for each continuous strip of hide.
const SIDES:=56
const LEATHER := Color("#442d23")
const BRASS := Color("#be9653")
var ass := false
var mane := Color("#30201b")
var muzzle := Color("#4b332b")
var snout := Vector3(1.318,1.69,0.)

func equid(points:PackedVector3Array,is_donkey:bool) -> ArrayMesh:
	p = points
	ass = is_donkey
	back = Color("#77412b")
	flank = Color("#965336")
	cream = Color("#ab7350")
	if ass:
		back = Color("#716454")
		flank = Color("#a3957f")
		cream = Color("#e1d2b8")
		mane = Color("#433a31")
		muzzle = Color("#d7c7a9")
		snout = Vector3(1.239,1.628,0.)
	_barrel()
	_features()
	_brush()
	_harness()
	for i in 4: _limb(i)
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

func _barrel() -> void:
	# Base section height, depth and width trace the croup, loin, ribs,
	# withers, crest, poll, cheek and nasal bridge in a single weighted skin.
	var rings := [
		[-.856,1.20,.038,.063,0.,0,0,0.],[-.828,1.21,.202,.172,0.,0,0,0.],
		[-.764,1.23,.30,.247,0.,0,0,0.],[-.65,1.244,.365,.303,0.,0,0,0.],
		[-.512,1.25,.386,.327,0.,0,1,.04],[-.36,1.239,.36,.314,0.,0,1,.14],
		[-.235,1.203,.35,.32,0.,0,1,.28],[-.092,1.17,.365,.332,0.,0,1,.45],
		[.077,1.161,.391,.348,0.,0,1,.72],[.191,1.162,.42,.337,0.,0,1,.91],
		[.323,1.186,.443,.307,.055,1,2,.025],[.414,1.212,.436,.301,.16,1,2,.12],
		[.486,1.27,.383,.277,.335,1,2,.29],[.519,1.371,.347,.238,.59,1,2,.56],
		[.553,1.487,.289,.198,.86,1,2,.84],[.592,1.61,.25,.171,1.06,2,3,.29],
		[.63,1.734,.228,.153,1.14,2,3,.64],[.684,1.854,.188,.136,1.03,2,3,.94],
		[.74,1.948,.179,.137,.84,3,4,.2],[.809,1.99,.184,.154,.525,3,4,.54],
		[.898,1.992,.192,.168,.042,3,4,.94],[.978,1.982,.176,.153,-.386,4,4,0.],
		[1.048,1.94,.14,.122,-.674,4,4,0.],[1.131,1.867,.121,.106,-.775,4,4,0.],
		[1.208,1.775,.107,.106,-.776,4,4,0.],[1.271,1.716,.112,.122,-.692,4,4,0.],
		[1.322,1.681,.080,.107,-.614,4,4,0.],[1.351,1.664,.042,.07,-.52,4,4,0.]]

	var start := vertices.size()
	var crest := []
	var sections:=[]
	for i in rings.size():
		if i>=21:
			# Round the brow and bridge, concentrating loops at the wings.
			var segments:=11 if i>23 else 4
			for k in range(1,segments):
				var row:Array=rings[i].duplicate()
				for j in 5:
					row[j]=cubic_interpolate(rings[i-1][j],rings[i][j],rings[i-2][j],rings[mini(i+1,rings.size()-1)][j],float(k)/segments)
				sections.append(row)
		sections.append(rings[i])
	for ring in sections:
		var x:float = ring[0]
		var center := Vector3(x,ring[1],0.)
		var depth:float = ring[2]
		var width:float = ring[3]
		if ass:
			# Lower withers, straighter topline, narrower chest and shorter neck.
			center.x -= .079*smoothstep(.39,1.24,x)
			center.y -= .136*smoothstep(.43,.84,x)-.074*smoothstep(.98,1.31,x)
			depth *= .924 if x<.85 else .95
			width *= .927 if x<.84 else 1.03
		var axis := Vector3(cos(ring[4]),sin(ring[4]),0.)
		var blend := Vector3(ring[5],ring[6],ring[7])
		var mask := smoothstep(1.12,1.29,x)
		_section(center,axis,depth,width,blend,back.lerp(muzzle,mask),flank.lerp(muzzle,mask),
			cream.lerp(muzzle,mask),SIDES,2.)
		for i in range(vertices.size()-SIDES,vertices.size()):colors[i].a=.5
		if x>1.13:_nasal_wings(x,center,axis,depth,width)
		if x>=-.8 and x<=.63:_couple_flank(SIDES,1.44)
		if x>=.32 and x<=.90:
			crest.append([center+Vector3.BACK.cross(axis)*depth,blend])
	_stitch(start,SIDES)
	trunk_end=vertices.size()
	_mane(crest)

# The same distances along the crest drive the colour and bend of
# neighbouring locks. Each root interpolates the two actual skin rings.
func _mane(crest:Array) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=4130
	for i in range(crest.size()-1):
		var a:Vector3=crest[i][0]
		var b:Vector3=crest[i+1][0]
		var count:=ceili(a.distance_to(b)*(470. if ass else 630.))
		var from:=_crest_weights(crest[i][1])
		var to:=_crest_weights(crest[i+1][1])
		for j in count:
			var u:=(j+rng.randf())/count
			var at:=a.lerp(b,u)
			var side:=-1. if j%3==0 else 1.
			var fine:=j%5>=2
			var wave:=sin(at.y*37.+at.x*21.)
			var width:=rng.randf_range(.0006,.0022) if fine else rng.randf_range(.006,.012)
			var height:=rng.randf_range(.79,1.18)*(.87+.13*sin(at.y*47.))
			var fall:=height*(.123 if side<0. else .21)*smoothstep(1.54,1.77,at.y)
			var part:=rng.randf_range(-.031,.031)
			var end:=rng.randf_range(.155,.191)*side
			var lift:=Vector3(-.044+.35*part,.085+.42*part,.052*side)
			var bend:=Vector3(-.065+part+.018*wave,.014,end*1.13)
			var tip:=Vector3(-.163+part-.029*wave,-fall,end+.02*sin(at.y*53.))
			if ass:
				lift=Vector3(-.014,.038,.021*side)
				bend=Vector3(-.037,.072*height,.029*side)
				tip=Vector3(-.063+part,.092*height,rng.randf_range(.009,.037)*side)
			var tint:=mane*rng.randf_range(.86,1.38)
			if not ass:tint*=1.19
			tint.a=1.
			var start:=vertices.size()
			var w:=from.lerp(to,u)
			var root:=at+Vector3(.008,-.023,.012*side)
			for k in 6:
				var t:=k*.2
				var center:=root.bezier_interpolate(at+lift,at+bend,at+tip,t)
				var tangent:=root.bezier_derivative(at+lift,at+bend,at+tip,t).normalized()
				if not ass:
					center.x+=sin(t*TAU+wave)*.013*sin(t*PI)
				var along:=Vector3(1.,.76,.05*side).slide(tangent).normalized()
				var normal:=(Vector3(0.,.58*(1.-t),side)+tangent.cross(along)*.23).normalized()
				var span:=along*width*(1.-.99*t*t)*(1.+.83*(1.-t))
				for edge in 2:
					vertices.append(center+span*(2.*edge-1.))
					normals.append(normal)
					uv.append(Vector2(edge,t))
					uv2.append(Vector2(at.x+at.y*.63,-1.))
					colors.append(tint)
					bones.append_array(PackedInt32Array([1,2,3,4]))
					weights.append_array(PackedFloat32Array([w.x,w.y,w.z,w.w]))
				if k==0:continue
				var n:=start+2*k
				indices.append_array(PackedInt32Array([n-2,n,n-1,n-1,n,n+1,n-1,n,n-2,n+1,n,n-1]))

func _crest_weights(blend:Vector3)->Vector4:
	var w:=Vector4.ZERO
	w[int(blend.x)-1]+=1.-blend.z
	w[int(blend.y)-1]+=blend.z
	return w

# A teardrop hollow and its raised lip on each side of the muzzle.
# Store two tangent displacements in the otherwise constant trunk tag
# and opacity. Both fade to zero in unmodified skin outside the rim.
func _nasal_wings(x:float,center:Vector3,axis:Vector3,depth:float,width:float)->void:
	var up:=Vector3.BACK.cross(axis)
	for j in SIDES:
		# Concentrate the same number of samples on the curved alar rim.
		# Ease out of the regular rings before the hollow starts.
		var slot:=mini(j,SIDES-j)
		var arc:=.50+.052*(slot-4)
		if slot<4:arc=.125*slot
		if slot>24:arc=lerpf(1.54,PI,(slot-24)/4.)
		var theta:=lerpf(TAU*slot/SIDES,arc,smoothstep(1.13,1.256,x))
		var i:=vertices.size()-SIDES+j
		var side:=1. if j<=SIDES/2 else -1.
		var surface:=center+up*(cos(theta)*depth)+Vector3.BACK*(sin(theta)*width*side)
		vertices[i]=surface
		uv[i]=Vector2(surface.x,surface.y)
		uv2[i].x=surface.z
		var along:=(x-1.302)/.032
		var across:=(theta-1.046-.175*along)/.296
		var radius:=Vector2(along,across*(1.+.12*clampf(along,-1.,1.))).length()
		if radius>=1.85:continue
		var inward:=1.-smoothstep(.31,.97,radius)
		var lip:=1.-smoothstep(0.,.43,absf(radius-1.04))
		var normal:=Vector3(.63,-.04,side*.78).normalized()
		var pos:=vertices[i]+normal*(.006*lip-.014*inward)
		vertices[i]=pos
		uv[i]=Vector2(pos.x,pos.y)
		var flex:=smoothstep(.15,.79,radius)*(1.-smoothstep(1.03,1.85,radius))
		uv2[i]=Vector2(pos.z,2.+.25*clampf(along,-1.,1.)*flex)
		var edge:=Color("#786359") if ass else Color("#523c30")
		var tint:=colors[i].lerp(edge,1.-smoothstep(1.01,1.72,radius))
		tint=tint.lerp(Color("#1d1111"),1.-smoothstep(.49,.97,radius))
		tint.a=.5+.5*clampf(across,-1.,1.)*flex
		colors[i]=tint

func _features() -> void:
	# Underside of the jaw hinges independently as the animal chews.
	var chin := snout+Vector3(-.084,-.055,0.)
	var path := (chin-p[5]).normalized()
	var start := vertices.size()
	for j in 8:
		var u := j/7.
		var radius:float = [.041,.083,.076,.060,.055,.056,.044,.015][j]
		_section(p[5].lerp(chin,u),path,radius,radius+.038,Vector3(4,5,smoothstep(0.,.41,u)),
			dark,flank.lerp(muzzle,u),cream.lerp(muzzle,u),14)
	_stitch(start,14)
	for i in 2:
		var s := 1. if i==1 else -1.
		var eye := p[4]+Vector3(.167,.012,.141*s)
		if ass: eye.z = .15*s
		_oval(eye-Vector3(.009,-.004,.016*s),Vector3(.058,.037,.023),flank if ass else back,4,1.,18)
		_oval(eye,Vector3(.041,.024,.021),Color("#23191a"),4,4.,24)
		_eyelids(eye,s,flank.darkened(.10) if ass else back.lerp(flank,.25),
			Color("#372923") if ass else Color("#271918"),Vector3(.041,.024,.021),3.)
		var ear := vertices.size()
		var delta := Vector3(-.105,.353,.101*s) if ass else Vector3(-.043,.201,.063*s)
		for j in 9:
			var u := j/8.
			var r:float = [.046,.062,.066,.064,.059,.053,.042,.029,.007][j]
			_section(p[6+i]+delta*u+Vector3(-.019*sin(PI*u),0.,0.),delta,r*.59,r,
				Vector3(4,6+i,smoothstep(0.,.33,u)),back,mane if u>.69 else flank,
				Color("#b08470") if u<.84 else mane,12)
		_stitch(ear,12)
		# Browband, cheekpieces and mouthpiece rings.
		var bit := snout+Vector3(-.156,.058,.122*s)
		var brow := p[4]+Vector3(.107,.086,.148*s)
		_pipe([p[6+i],brow,eye+Vector3(-.077,-.038,.023*s),bit],[.023,.02,.016,.016],LEATHER,4)
		_oval(brow,Vector3(.023,.023,.016),BRASS,4)
		_oval(bit,Vector3(.031,.03,.016),BRASS,4)
		_pipe([bit,snout+Vector3(-.047,.107,.104*s),snout+Vector3(-.021,.137,.071*s),
			snout+Vector3(-.006,.151,0.)],[.018,.021,.021,.021],LEATHER,4)
		# A flexible rein between the bit and the shaft buckle.
		start = vertices.size()
		var anchor := Vector3(.41,1.085,.352*s)
		for j in 13:
			var u := j/12.
			var at := anchor.lerp(bit,u)-Vector3.UP*.18*sin(u*PI)
			_section(at,bit-anchor,.009,.009,Vector3(1,4,u),LEATHER,LEATHER,LEATHER,6,0.)
		_stitch(start,6)
	_pipe([p[4]+Vector3(.093,.068,-.149),p[4]+Vector3(.161,.116,0.),
		p[4]+Vector3(.093,.068,.149)],[.019,.021,.019],LEATHER,4)

func _harness() -> void:
	for side in [-1.,1.]:
		var buckle := Vector3(.41,1.085,.352*side)
		var pole := Vector3(.47,.99,.36*side)
		var high := Vector3(.198,1.51 if ass else 1.548,.206*side)
		var strap := [Vector3(.19,1.574 if ass else 1.609,0.),high,Vector3(.296,1.398,.317*side),buckle,
			Vector3(.545,.937,.245*side),Vector3(.57,.898,0.)]
		_pipe(strap,[.04,.057,.062,.061,.056,.047],LEATHER,1,12)
		_pipe([buckle,pole,Vector3(.235,.955,.395*side)],[.034,.037,.02],LEATHER,1)
		_oval(buckle+Vector3(0.,0.,.057*side),Vector3(.045,.047,.023),BRASS,1)
		_oval(pole,Vector3(.043,.042,.044),BRASS.darkened(.3),1)
		for j in 4:
			var at := Vector3(.325+.02*j,1.343-.058*j,(.372+.009*j)*side)
			_oval(at,Vector3(.016,.016,.014),BRASS,1)
		_pipe([Vector3(-.121,1.505 if ass else 1.531,0.),Vector3(-.12,1.443 if ass else 1.483,.211*side),Vector3(-.119,1.316,.333*side),
			Vector3(-.109,1.109,.349*side),Vector3(-.09,.95,.277*side),Vector3(-.09,.813,0.)],
			[.029,.031,.031,.029,.028,.028],LEATHER,1,10)

func _brush() -> void:
	var start := vertices.size()
	for j in 12:
		var u := j/11.
		var r:float = [.086,.094,.081,.077,.079,.085,.086,.09,.082,.074,.056,.029][j]
		var center := p[8]+Vector3(-.246*(1.-pow(1.-u,4.)),-1.116*u,0.)
		if ass: r *= .36+.61*smoothstep(.53,.82,u)
		var tint := flank if ass and u<.62 else mane
		_section(center,Vector3.DOWN,r,r,Vector3(8,9,smoothstep(.31,.71,u)),tint,tint,tint,12)
	_stitch(start,12)
	for j in 19:
		var dz := .065*sin(j*5.21)
		_pipe([Vector3(-.994,.67,dz),Vector3(-1.01+.037*cos(j),.398,dz),
			Vector3(-1.062+.05*cos(j),.211+.116*sin(j*2.32),dz*1.13)],[.022,.021,.004],mane,9,6)

func _limb(i:int) -> void:
	var base := 10+4*i
	var hind := i>=2
	var start := vertices.size()
	var rows := [[0,-.43,.02,0,base,.0],[0,-.24,.134,0,base,.11],
		[0,.01,.185,0,base,.32],[0,.29,.172,0,base,.68],[0,.51,.144,0,base,.92],
		[0,.79,.108,base,base+1,.12],[0,.91,.096,base,base+1,.31],
		[0,1.,.091,base,base+1,.51],[1,.07,.09,base,base+1,.71],
		[1,.14,.09,base,base+1,.85],[1,.40,.082,base+1,base+2,.0],
		[1,.76,.051,base+1,base+2,.11],[1,.916,.06,base+1,base+2,.28],
		[1,1.,.062,base+1,base+2,.5],[2,.086,.056,base+1,base+2,.72],
		[2,.21,.042,base+1,base+2,.89],[2,.55,.039,base+2,base+3,.0],
		[2,.81,.041,base+2,base+3,.11],[2,.98,.053,base+2,base+3,.49],
		[2,1.13,.041,base+2,base+3,.93],[2,1.23,.046,base+2,base+3,1.]]
	for row in rows:
		var n:int = base+row[0]
		var at := _limb_centre(base,n,row[1])
		var r:float = row[2]
		if hind:r*=1.+.28*(1.-smoothstep(1.91,2.24,row[0]+row[1]))
		if n==base: at.z *= lerpf(.46,1.,smoothstep(-.32,.37,row[1]))
		if n==base+2: at.x += .04*smoothstep(1.,1.24,row[1])
		var tint := flank.lerp(mane,smoothstep(1.11,2.023,row[0]+row[1]))
		if (i==0 or ass) and at.y<.215: tint = cream.lightened(.27)
		var bind:=Vector3(row[3],row[4],row[5])
		if n==base:
			var emerge:=smoothstep(.03,.79,row[1])
			at.z*=lerpf(.79 if ass else .85,1.,emerge)
			r*=lerpf(.84,1.,emerge)
			if row[3]==0:
				bind.x=0. if hind else 1.
				bind.z=smoothstep(-.19,.58,row[1])
		_section(at,Vector3.DOWN,r,r*(.71 if n==base else .89),bind,
			tint,tint,tint.darkened(.24),14)
	_stitch(start,14)
	for j in range(start,start+7*14):
		_blend_root(j,p[base],SIDES,1.44)
	start = vertices.size()
	for j in 4:
		var at := p[base+3]+Vector3(.041+.011*j,-.066-.03*j,0.)
		var r := .059+.011*j
		_section(at,Vector3.DOWN,r,.84*r,Vector3(base+3,base+3,0.),
			Color("#493e35"),Color("#39312c"),Color("#25201c"),12,0.)
	_stitch(start,12)
