extends Node3D
## A travelling outfit built over the regular long robe. Its belt is bound to
## the same cloth as the facing, and the satchel swings from the belt ring.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const Wardrobe=preload("res://atlas/wardrobe.gd")
const BRASS=Color("#aa8450")
const HIDE=Color("#492819")
const EDGE=Color("#281d16")
const TWINE=Color("#ceaa71")
const BUN=Vector3(.003,.171,.061)
const HIP=Vector3(.136,.975,.117)
static var bindings:Mesh
static var metalwork:Mesh
static var leather:Mesh
static var tie:Mesh
static var mat:StandardMaterial3D
var bag:Node3D
var swing:=Vector2.ZERO
var rate:=Vector2.ZERO
var prior:=Vector3.INF
var prior_velocity:=Vector3.ZERO
var prior_t:=-INF
var peak:=0.

static func loop(b,center:Vector3,x:Vector3,y:Vector3,r:float,color:Color):
	for i in 24:
		var a=TAU*i/24.
		var c=TAU*(i+1)/24.
		b.tube(center+cos(a)*x+sin(a)*y,center+cos(c)*x+sin(c)*y,r,r,color,7)

static func waist(a:float,y:float):
	return Vector3(.172*cos(a),y,.151*sin(a))*(Vector3.ONE+Vector3(.025,0.,.025)*cos(5.*a+.3))

static func seam(b,from:Vector3,to:Vector3,count:int):
	for i in count:
		var a=from.lerp(to,i/float(count))
		var c=from.lerp(to,(i+.56)/float(count))
		b.tube(a,c,.0011,.0011,TWINE,5)

static func prepare():
	if metalwork:return
	mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.71
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var b=Builder.new()
	for i in 64:
		var a=i*TAU/64.
		var c=(i+1)*TAU/64.
		for y in [.963,.989]:
			b.tube(waist(a,y),waist(c,y),.002,.002,TWINE,6)
		if i%4==0:
			var p=waist(a,.976)
			var normal=Vector3(cos(a),0.,sin(a))
			b.tube(p-normal*.013,p+normal*.004,.008,.007,BRASS)
			b.ellipsoid(p+normal*.004,Vector3(.005,.005,.005),TWINE)
	b.tube(HIP+Vector3(-.013,.020,-.018),HIP-Vector3.UP*.027,.013,.010,HIDE)
	loop(b,HIP-Vector3.UP*.034,Vector3(.014,0.,-.012),Vector3.UP*.021,.004,BRASS)
	loop(b,Vector3(0.,.976,-.164),Vector3.RIGHT*.036,Vector3.UP*.023,.006,BRASS)
	metalwork=b.finish()
	b=Builder.new()
	# The bag's rest pivot is the lower rim of the bronze ring.
	b.tube(Vector3.ZERO,Vector3.DOWN*.059,.010,.015,HIDE)
	b.ellipsoid(Vector3(0.,-.120,.014),Vector3(.092,.083,.046),HIDE,22)
	b.ellipsoid(Vector3(0.,-.102,.032),Vector3(.094,.048,.035),Color("#663923"),22)
	loop(b,Vector3(0.,-.123,.015),Vector3.RIGHT*.091,Vector3.UP*.078,.004,EDGE)
	var prev=Vector3(-.09,-.105,.053)
	for k in 18:
		var u=(k+1)/18.
		var point=Vector3(lerpf(-.09,.09,u),-.105-.030*sin(u*PI),.053+.013*sin(u*PI))
		var top_left=Vector3(prev.x,-.094,prev.z+.002)
		var top_right=Vector3(point.x,-.094,point.z+.002)
		b.tri(prev,point,top_left,Color("#75452e"))
		b.tri(point,top_right,top_left,Color("#75452e"))
		b.tube(prev,point,.0024,.0024,EDGE,6)
		seam(b,prev+Vector3(0.,.004,.002),point+Vector3(0.,.004,.002),1)
		prev=point
	b.tube(Vector3(0.,-.085,.070),Vector3(0.,-.154,.063),.011,.010,EDGE,8)
	b.ellipsoid(Vector3(0.,-.133,.077),Vector3(.009,.009,.005),BRASS)
	leather=b.finish()
	b=Builder.new()
	var bun=BUN
	for k in 4:
		var r=.053-.002*k
		loop(b,bun-Vector3.UP*(.004+.005*k),Vector3.RIGHT*r,Vector3(0.,-.009,r+.001),.0038,Color("#ad6140") if k==1 else Color("#6b2624"))
	b.tube(bun+Vector3(-.091,-.013,-.020),bun+Vector3(.088,.013,.020),.004,.006,BRASS,10)
	b.ellipsoid(bun+Vector3(.088,.013,.020),Vector3(.010,.009,.009),BRASS,10)
	tie=b.finish()

func attach(suit:Node3D,head:Node3D):
	prepare()
	name="RoadGear"
	suit.add_child(self)
	var waist_band=Wardrobe.fitted_band(Wardrobe.cut_meshes(Wardrobe.ROAD_CUT).panels,6,.952,.999,.014)
	Wardrobe.mesh_part(suit,waist_band,Wardrobe.woven_binding(Color("#432c23"))).name="TravelBelt"
	Wardrobe.mesh_part(self,metalwork,mat).name="Fittings"
	bag=Wardrobe.mesh_part(self,leather,mat,HIP-Vector3.UP*.051)
	bag.name="TravelPouch"
	var bun=head.get_node("Topknot")
	bun.position=BUN
	bun.scale=Vector3(.106,.093,.109)
	head.get_node("BunTie").position=BUN+Vector3(0,-.023,.005)
	Wardrobe.mesh_part(head,tie,mat).name="HairCord"

# Laced gaiters are bound to the same blend of shin and knee as the
# trousers. The decorative seam follows the circumference of the leg.
func fit_leggings(legs:Array,gait):
	if not bindings:
		var b=Builder.new()
		var samples=PackedFloat32Array([-.521,-.502,-.487,-.47,-.448,-.424,-.4,-.378,-.356,-.334,-.311,-.306])
		for k in range(1,samples.size()):
			for i in 40:
				var a=TAU*i/40.
				var c=TAU*(i+1)/40.
				var l=shin(a,samples[k-1])
				var r=shin(c,samples[k-1])
				var u=shin(a,samples[k])
				var v=shin(c,samples[k])
				var tint=Color("#372c27") if k%2==0 else Color("#3d332e")
				b.tri(l,r,u,tint)
				b.tri(r,v,u,tint)
		for twist in [-1.,1.]:
			var prev=Vector3.ZERO
			for k in 87:
				var angle=twist*TAU*(k/39.+.04)
				var p=shin(angle,lerpf(-.498,-.324,k/86.))
				if k:b.tube(prev,p,.004,.004,Color("#95734b"),5)
				prev=p
		bindings=preload("res://atlas/resident_stride.gd").tailor(b.finish(),false)
	for leg in legs:
		if leg.has_node("LegWrap"):continue
		var wrap=Wardrobe.mesh_part(leg,bindings,mat)
		wrap.name="LegWrap"
		wrap.skin=gait.bindings
		wrap.skeleton=NodePath("../Stride")
		wrap.extra_cull_margin=.42

static func shin(a:float,y:float):
	var t=smoothstep(-.55,-.305,y)
	var r=.071+.025*t
	return Vector3(r*cos(a),y,(r+.005)*sin(a))

func present(t:float,gait):
	var d=gait.drape
	transform=d.get_bone_global_pose(0)*d.bindings[d.cut].get_bind_pose(0)
	var dt=t-prior_t
	prior_t=t
	var center=to_global(HIP)
	if not prior.is_finite() or dt<=0. or dt>.2 or center.distance_to(prior)>.64:
		swing=Vector2.ZERO
		rate=Vector2.ZERO
		prior_velocity=Vector3.ZERO
	else:
		var velocity=(center-prior)/dt
		var impulse=global_basis.inverse()*(velocity-prior_velocity)/dt
		prior_velocity=velocity
		var accel=Vector2(impulse.z,-impulse.x).limit_length(17.)
		var count=ceili(dt*100.)
		var step=dt/count
		for k in count:
			rate+=(-swing*69.+accel*2.9)*step
			rate*=exp(-6.5*step)
			swing=(swing+rate*step).limit_length(.41)
		peak=maxf(peak,swing.length())
	prior=center
	# Keep the flap outside the underlying coat when the knee rises.
	bag.rotation=Vector3(-.30-clampf(-swing.x,-.09,.32)-gait.sprint*.15,.77,.08+.55*swing.y)
