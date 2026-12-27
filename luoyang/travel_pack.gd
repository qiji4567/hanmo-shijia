extends Node3D
## Worn gear only. Cargo, ownership and journey distance live in the road book.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const KNOT=Vector3(.041,.047,.152)
const TONES=[Color("425555"),Color("8e623f"),Color("63593d"),Color("454860")]
static var shared={}
var sack=MeshInstance3D.new()
var offset=Vector2.ZERO
var velocity=Vector2.ZERO
var last=Vector3.INF
var prior=Vector3.ZERO

static func tie(b,points:Array,color:Color,width:float):
	for i in range(1,points.size()):
		var a:Vector3=points[i-1]
		var z:Vector3=points[i]
		b.tube(a,z,width,width,color,9)
		b.ellipsoid(z,Vector3.ONE*width,color,8)

static func straps(shade:Color):
	var b=Builder.new()
	for side in [-1,1]:
		var line=[Vector3(side*.119,.066,-.166),Vector3(side*.121,.167,-.079),
			Vector3(side*.118,.209,-.025),Vector3(side*.117,.216,.026),
			Vector3(side*.112,.183,.087),Vector3(side*.092,.125,.119),KNOT]
		for i in [-1,0,1]:
			var row=[]
			for p in line:row.append(p+Vector3.RIGHT*.011*i)
			tie(b,row,shade.lightened(.14 if i==0 else .06),.009)
		tie(b,[KNOT,KNOT+Vector3(.036*side,-.032,.009),KNOT+Vector3(.04*side,-.086-.03*side,-.011)],shade,.012)
	b.ellipsoid(KNOT,Vector3(.034,.029,.028),shade.lightened(.12),16)
	b.tube(KNOT-Vector3(.013,.021,.007),KNOT+Vector3(.013,.021,.007),.026,.025,shade,14)
	return b.finish()

static func bundle(shade:Color,rolled:bool):
	var b=Builder.new()
	var rows=[Vector3(-.154,.02,.016),Vector3(-.145,.122,.072),Vector3(-.116,.17,.093),
		Vector3(-.058,.182,.106),Vector3(.018,.177,.102),Vector3(.086,.149,.091),
		Vector3(.135,.091,.074),Vector3(.159,.024,.02)]
	var last_row=[]
	for j in rows.size():
		var p=rows[j]
		var ring=[]
		for k in 48:
			var a=TAU*k/48.
			var fold=1.+(.026+.048*smoothstep(.0,.164,p.x))*sin(9.*a+p.x*5.)+.02*cos(a*7.+j*.6)
			ring.append(Vector3(p.y*cos(a)*fold,p.x,p.z*sin(a)*fold))
		if j>0:
			for k in 48:
				var m=(k+1)%48
				var c=shade.lightened(.017*(j+sin(k*1.18)))
				if j in [2,6]:c=c.darkened(.19)
				b.tri(last_row[k],ring[k],ring[m],c)
				b.tri(last_row[k],ring[m],last_row[m],c)
		if j==0 or j==rows.size()-1:
			for k in 48:b.tri(Vector3(0,p.x,0),ring[k],ring[(k+1)%48],shade.darkened(.15))
		last_row=ring
	var cord=Color("ba9159")
	for s in [-1,1]:
		tie(b,[Vector3(s*.117,.093,.048),Vector3(s*.098,.128,-.044),Vector3(s*.092,.036,-.094),
			Vector3(s*.074,-.108,-.089),Vector3(s*.074,-.148,-.045),Vector3(s*.078,-.145,.045)],cord,.006)
	if rolled:
		var c=Vector3(0.,-.096,-.139)
		# Reed ribs, concentric cut edges and binding around both pieces.
		var straw=Color("b68a53")
		for k in 48:
			var u=k*TAU/48.
			var v=(k+1)*TAU/48.
			var a=Vector3(0,cos(u),sin(u))
			var z=Vector3(0,cos(v),sin(v))
			var x=Vector3.RIGHT*.213
			var tint=straw.darkened(.09+.07*cos(k*3.1))
			b.tri(c+a*.058-x,c+z*.058-x,c+a*.058+x,tint)
			b.tri(c+z*.058-x,c+z*.058+x,c+a*.058+x,tint)
			b.tube(c+a*.058-x,c+a*.058+x,.0016,.0016,straw.darkened(.23),5)
			for side in [-1,1]:
				var end=c+x*side
				for j in 8:
					var r=.058-j*.00725
					var inner=r-.00725
					var edge=straw.darkened(.47 if j%2 else .16)
					b.tri(end+a*r,end+z*r,end+a*inner,edge)
					if j<7:b.tri(end+z*r,end+a*inner,end+z*inner,edge)
		for s in [-1,1]:
			b.tube(c+Vector3.RIGHT*.083*s,c+Vector3.RIGHT*.101*s,.061,.061,Color("533824"),20)
			tie(b,[Vector3(s*.092,.036,-.094),Vector3(s*.092,-.047,-.177),
				Vector3(s*.092,-.096,-.201),Vector3(s*.092,-.147,-.173),
				Vector3(s*.078,-.162,-.086),Vector3(s*.074,-.148,-.045)],cord,.006)
	return b.finish()

func fit(variant:int,surface:Material):
	var code=posmod(variant,8)
	if not shared.has(code):
		var shade=TONES[code%4]
		shared[code]=[straps(shade),bundle(shade,code%2==0)]
	var yoke=MeshInstance3D.new()
	yoke.mesh=shared[code][0]
	sack.mesh=shared[code][1]
	for piece in [yoke,sack]:
		piece.material_override=surface
		add_child(piece)

func move(body,dt:float):
	var chest=body.rig.get_bone_global_pose(body.rig.CHEST)
	transform=chest
	var now=global_position
	if last==Vector3.INF or last.distance_to(now)>.65 or dt>.16 or dt<=0.:
		offset=Vector2.ZERO
		velocity=Vector2.ZERO
		prior=Vector3.ZERO
	else:
		var speed=(now-last)/dt
		var impulse=global_basis.orthonormalized().inverse()*(prior-speed).limit_length(.65)
		velocity+=Vector2(impulse.x,impulse.y)*.58
		prior=speed
		var steps=ceili(dt*90.)
		for k in steps:
			velocity-=(185.*offset+15.*velocity)*(dt/steps)
			offset=(offset+velocity*(dt/steps)).limit_length(.036)
	last=now
	sack.position=Vector3(offset.x,-.055+offset.y,-.215-.24*absf(offset.y))
	sack.rotation=Vector3(-.06+offset.y*2.,offset.x*2.,offset.x*3.)
