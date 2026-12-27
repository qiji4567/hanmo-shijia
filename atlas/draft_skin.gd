extends "res://atlas/woodland_skin.gd"
## Independent equine loft. The shared section builder supplies normals, ring
## stitching and two-bone weights for each continuous strip of hide.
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
	for ring in rings:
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
			cream.lerp(muzzle,mask),24,2.)
		if x>=.32 and x<=.90:
			crest.append([center+Vector3.BACK.cross(axis)*depth,blend])
	_stitch(start,24)
	for i in range(crest.size()-1):
		var a:Vector3 = crest[i][0]
		var b:Vector3 = crest[i+1][0]
		for j in 7:
			var u := j/7.
			var at := a.lerp(b,u)
			var k := float(i*7+j)
			var side := 1. if j%3 else -1.
			var fall := (.12+.041*sin(k*3.23))
			var tip := Vector3(-.08,-fall,.123*side)
			if ass: tip = Vector3(-.055,.071+.015*sin(k*3.),.025*side)
			var lock := vertices.size()
			var blend:Vector3 = crest[i if j<4 else i+1][1]
			_section(at-Vector3.UP*.042,Vector3.UP,.046,.032,blend,mane,mane,mane,7)
			_section(at+Vector3(-.025,.035,side*.042),Vector3.UP,.032,.025,blend,mane,mane,mane,7)
			_section(at+tip,Vector3.UP,.006,.005,blend,mane,mane,mane,7)
			_stitch(lock,7)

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
		var nose := snout+Vector3(.013,.024,.089*s)
		_oval(nose,Vector3(.039,.03,.023),muzzle.darkened(.18),4)
		_oval(nose+Vector3(.009,.006,.008*s),Vector3(.029,.021,.018),Color("#241813"),4)
		var eye := p[4]+Vector3(.167,.012,.141*s)
		if ass: eye.z = .15*s
		_oval(eye-Vector3(.009,-.006,.014*s),Vector3(.059,.038,.023),cream if ass else back,4,1.)
		_oval(eye,Vector3(.038,.023,.017),Color("#271c19"),4,4.)
		_oval(eye+Vector3(.007,0.,s*.009),Vector3(.027,.018,.014),Color("#503523"),4,4.)
		_oval(eye+Vector3(.008,.001,s*.019),Vector3(.02,.012,.007),Color("#130f0e"),4,4.)
		_oval(eye+Vector3(.018,.008,s*.025),Vector3(.006,.004,.003),Color("#fff8e0"),4,4.)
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
		[0,.79,.108,base,base+1,.12],[0,1.,.088,base,base+1,.51],
		[1,.14,.09,base,base+1,.85],[1,.40,.082,base+1,base+2,.0],
		[1,.76,.051,base+1,base+2,.11],[1,1.,.062,base+1,base+2,.5],
		[2,.21,.042,base+1,base+2,.89],[2,.55,.039,base+2,base+3,.0],
		[2,.81,.041,base+2,base+3,.11],[2,.98,.053,base+2,base+3,.49],
		[2,1.13,.041,base+2,base+3,.93],[2,1.23,.046,base+2,base+3,1.]]
	for row in rows:
		var n:int = base+row[0]
		var at := p[n].lerp(p[n+1],row[1])
		var r:float = row[2]
		if hind and n<base+2: r *= 1.28
		if n==base: at.z *= lerpf(.46,1.,smoothstep(-.32,.37,row[1]))
		if n==base+2: at.x += .04*smoothstep(1.,1.24,row[1])
		var tint := flank.lerp(mane,smoothstep(1.11,2.023,row[0]+row[1]))
		if (i==0 or ass) and at.y<.215: tint = cream.lightened(.27)
		_section(at,Vector3.DOWN,r,r*(.71 if n==base else .89),Vector3(row[3],row[4],row[5]),
			tint,tint,tint.darkened(.24),14)
	_stitch(start,14)
	start = vertices.size()
	for j in 4:
		var at := p[base+3]+Vector3(.041+.011*j,-.066-.03*j,0.)
		var r := .059+.011*j
		_section(at,Vector3.DOWN,r,.84*r,Vector3(base+3,base+3,0.),
			Color("#493e35"),Color("#39312c"),Color("#25201c"),12,0.)
	_stitch(start,12)
