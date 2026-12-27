extends RefCounted
## Local coordinates follow CityHousing.BASE. The outer walls still flank
## the existing opening at x = +/-1.90, in front of the registered door.
const STONE=Color(.40,.386,.344,.344)
const RIDGE=Color(.205,.216,.224,.124)
const THATCH=Color(.53,.432,.268,.78)
const BRONZE=Color(.52,.393,.186,.912)
const IRON=Color(.22,.181,.146,.91)
const SHADE=Color(.152,.109,.080)
const WALK=5.75
var wood:Color
var crossbar:Color
var cap:Color
var kind:int
var rural:bool
var belt:int
var top:float
var half:float
var depth:float
var st:SurfaceTool

func configure(variety:int,rank:int,region:int):
	kind=variety
	rural=rank<3
	belt=region
	wood=[Color("#573826"),Color("#473223"),Color("#5c4030"),Color("#4a3022"),Color("#68432d")][kind]
	if rural:wood=wood.lightened(.045)
	crossbar=wood.darkened(.08)
	crossbar.a=.622
	cap=THATCH if rural else RIDGE
	top=(2.47 if rural else 2.59)+.023*(kind-2)
	half=2.34 if rural else 2.55
	depth=.84 if belt==1 else (.54 if belt==2 else .71)

func triangle(a:Vector3,b:Vector3,c:Vector3,facing:Vector3,color:Color):
	var n=(c-a).cross(b-a)
	var flip=n.dot(facing)<.0
	st.set_normal((-n if flip else n).normalized())
	st.set_color(color)
	st.add_vertex(a)
	st.add_vertex(c if flip else b)
	st.add_vertex(b if flip else c)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,facing:Vector3,color:Color):
	triangle(a,b,c,facing,color)
	triangle(a,c,d,facing,color)

func block(p:Vector3,size:Vector3,color:Color,axes:=Basis.IDENTITY):
	var x=axes.x*size.x*.5
	var y=axes.y*size.y*.5
	var z=axes.z*size.z*.5
	for sign_side:float in [-1.,1.]:
		var q=p+x*sign_side
		quad(q-y-z,q-y+z,q+y+z,q+y-z,x*sign_side,color)
		q=p+y*sign_side
		quad(q-x-z,q+x-z,q+x+z,q-x+z,y*sign_side,color)
		q=p+z*sign_side
		quad(q-x-y,q+x-y,q+x+y,q-x+y,z*sign_side,color)

func beam(a:Vector3,b:Vector3,w:float,h:float,color:Color):
	var along=(b-a).normalized()
	var side=Vector3.UP.cross(along).normalized()
	block((a+b)*.5,Vector3(w,h,a.distance_to(b)),color,Basis(side,along.cross(side),along))

func upright(p:Vector3,lo:float,hi:float,r:float,r2:float,color:Color,count:=12):
	for k in count:
		var a=k*TAU/count
		var b=(k+1)*TAU/count
		var u=Vector3(cos(a),.0,sin(a))
		var v=Vector3(cos(b),.0,sin(b))
		var bottom=p+Vector3.UP*lo
		var head=p+Vector3.UP*hi
		quad(bottom+u*r,bottom+v*r,head+v*r2,head+u*r2,u+v,color)
		triangle(head+u*r2,head,head+v*r2,Vector3.UP,color)

# Gate posts, roof and masonry support stay readable from across the street.
func street(street_tool:SurfaceTool):
	st=street_tool
	for side:float in [-1.,1.]:
		var post=Vector3(1.92*side,0.,WALK)
		block(post+Vector3.UP*.172,Vector3(.48,.36,.57),STONE)
		block(post+Vector3.UP*.351,Vector3(.405,.086,.465),STONE.lightened(.12))
		block(post+Vector3.UP*(top*.5+.087),Vector3(.277,top-.27,.315),wood)
		block(post+Vector3.UP*(top-.211),Vector3(.45,.14,.484),crossbar)
		block(post+Vector3.UP*(top-.119),Vector3(.72,.124,.355),crossbar)
		var edge=Vector3(side*4.62,0.,WALK)
		block(edge+Vector3.UP*.167,Vector3(5.38,.364,.458),STONE)
		block(edge+Vector3.UP*1.818,Vector3(5.39,.091,.457),crossbar)
		block(edge+Vector3.UP*1.889,Vector3(5.46,.11,.561),cap)
		var run=Vector3(side*7.15,.0,.10)
		block(run+Vector3.UP*.128,Vector3(.45,.324,11.55),STONE)
		block(run+Vector3.UP*1.877,Vector3(.49,.14,11.50),cap)
	block(Vector3(0.,.119,-5.55),Vector3(14.69,.30,.45),STONE)
	block(Vector3(0.,1.877,-5.55),Vector3(14.70,.14,.49),cap)
	block(Vector3(0.,top-.205,WALK),Vector3(4.37,.243,.244),crossbar)
	block(Vector3(0.,top-.058,WALK),Vector3(4.64,.091,.297),wood)
	for side:float in [-1.,1.]:
		var a=Vector3(-half,top,WALK+side*depth)
		var b=Vector3(half,top,WALK+side*depth)
		var c=Vector3(half,top+.30,WALK)
		var d=Vector3(-half,top+.30,WALK)
		var drop=Vector3.DOWN*(.118 if rural else .072)
		quad(a,b,c,d,Vector3.UP,cap)
		quad(a+drop,b+drop,c+drop,d+drop,Vector3.DOWN,SHADE)
		quad(a+drop,b+drop,b,a,Vector3.BACK*side,cap.darkened(.18))
		quad(a+drop,d+drop,d,a,Vector3.LEFT,crossbar)
		quad(b+drop,c+drop,c,b,Vector3.RIGHT,crossbar)
	block(Vector3(.0,top+.339,WALK),Vector3(half*2.+.12,.123,.185),cap.darkened(.17))

# The crowns rise above the bed of flat pan tiles. A closed disc and a
# lower lip catch sunlight at the end of each run.
func covers(a:Vector3,b:Vector3,back:Vector3,pitch:float,r:float):
	var axis=(b-a).normalized()
	var count=maxi(2,roundi(a.distance_to(b)/pitch))
	var up=back.cross(axis).normalized()
	if up.y<.0:up=-up
	for k in count:
		var center=a.lerp(b,(k+.5)/count)
		var tone=RIDGE.lightened(.026+.066*fposmod(.618*k+.29*kind,1.))
		for i in 10:
			var t=TAU*i/10.
			var s=TAU*(i+1)/10.
			var u=axis*cos(t)+up*sin(t)
			var v=axis*cos(s)+up*sin(s)
			var p=center+u*r
			var q=center+v*r
			var to=back if i<5 else back.normalized()*.048
			quad(p,q,q+to,p+to,u+v,tone)
			triangle(center,p,q,-back,tone.darkened(.14))
			if i<5:
				var ring=-back.normalized()*.011
				quad(p,p+ring,q+ring,q,u+v,tone.lightened(.052))
				quad(p+ring,q+ring,center+v*(r*.78)+ring,center+u*(r*.78)+ring,-back,tone.lightened(.11))

func fittings():
	var y=top-.226
	for side:float in [-1.,1.]:
		var x=side*1.92
		var at=Vector3(x,.0,WALK)
		block(at+Vector3.UP*(y+.14),Vector3(.374,.18,depth*1.85),crossbar)
		for offset in [-.418,.418]:
			block(at+Vector3(offset,.0,.0)+Vector3.UP*(y+.152),Vector3(.182,.14,.34),wood)
		beam(at+Vector3(.0,y-.401,.0),at+Vector3(-side*.618,y,.0),.117,.11,crossbar)
		beam(at+Vector3(.0,y-.357,.025),at+Vector3(.0,y+.042,depth*.81),.107,.081,crossbar)
		for t in [.425,1.774,y-.27]:
			block(at+Vector3.UP*t,Vector3(.302,.048,.351),IRON)
		block(at+Vector3.UP*.387,Vector3(.327,.106,.38),wood.darkened(.24))
		var face=Vector3(x,.0,WALK+.209)
		block(at+Vector3.UP*1.078,Vector3(.288,1.46,.406),wood.lightened(.024))
		block(face+Vector3.UP*1.61,Vector3(.112,.216,.027),BRONZE.darkened(.34))
		for dy in [-.079,.0,.079]:
			block(face+Vector3(.0,1.61+dy,.022),Vector3(.037,.036,.022),BRONZE)
		# Small stone footings and vertical wall end boards shade the seams.
		for px in [3.27,5.93,7.115]:
			var edge=Vector3(side*px,.0,WALK)
			block(edge+Vector3.UP*1.071,Vector3(.119,1.488,.434),wood)
			block(edge+Vector3.UP*.254,Vector3(.247,.242,.514),STONE)
		if not rural:
			covers(Vector3(side*2.013,1.961,6.086),Vector3(side*7.298,1.961,6.086),Vector3(.0,.043,-.56),.211,.046)
	for i in 13:
		var x=lerpf(-half+.11,half-.11,i/12.)
		for side:float in [-1.,1.]:
			beam(Vector3(x,top+.176,WALK),Vector3(x,top-.129,WALK+side*(depth-.042)),.069,.085,crossbar)
	for side:float in [-1.,1.]:
		block(Vector3(.0,top-.149,WALK+side*(depth-.187)),Vector3(half*2.+.01,.083,.115),crossbar)
		if not rural:
			covers(Vector3(-half,top+.006,WALK+side*(depth+.094)),Vector3(half,top+.006,WALK+side*(depth+.094)),Vector3(.0,.302,-side*(depth+.076)),.217,.064)
		else:
			for j in 7:
				var x=lerpf(-half+.12,half-.12,j/6.)
				beam(Vector3(x,top+.36,WALK),Vector3(x,top+.04,WALK+side*(depth+.024)),.043,.038,wood)
		var end=Vector3(side*(half+.045),top+.406,WALK)
		block(end,Vector3(.104,.139,.185),cap)
		block(end+Vector3.UP*.084,Vector3(.166,.052,.196),cap.lightened(.065))

func handle(p:Vector3):
	var center=p+Vector3(0.,-.046,.054)
	var tint=BRONZE.lightened(.08)
	for i in 18:
		var a=TAU*i/18.
		var b=TAU*(i+1)/18.
		var r=Vector3(cos(a),sin(a),0.)
		var s=Vector3(cos(b),sin(b),0.)
		var u=p+r*.063
		var v=p+s*.063
		triangle(p,u,v,Vector3.BACK,tint)
		quad(u,v,v-Vector3.BACK*.019,u-Vector3.BACK*.019,r+s,BRONZE)
		for j in 6:
			var k=TAU*j/6.
			var l=TAU*(j+1)/6.
			var p0=Vector2(.053+.009*cos(k),.009*sin(k))
			var p1=Vector2(.053+.009*cos(l),.009*sin(l))
			var outward=(r+s).normalized()*cos((k+l)*.5)+Vector3.BACK*sin((k+l)*.5)
			quad(center+r*p0.x+Vector3.BACK*p0.y,center+s*p0.x+Vector3.BACK*p0.y,
				center+s*p1.x+Vector3.BACK*p1.y,center+r*p1.x+Vector3.BACK*p1.y,outward,tint)
	block(p+Vector3(0.,.007,.029),Vector3(.031,.043,.064),BRONZE)

func leaves():
	var door:float=[0.,-1.2,1.03,.62,-.74][kind]
	var face=4.04 if belt!=2 else 4.33
	var panel=Vector3(door,0.,face+.117)
	var board=wood.lightened(.055)
	board.a=.62
	block(panel+Vector3(0.,2.23,.012),Vector3(1.978,.104,.245),crossbar)
	block(panel+Vector3(0.,2.298,.021),Vector3(2.13,.049,.318),board)
	for side:float in [-1.,1.]:
		var middle=panel+Vector3(side*.352,.0,.0)
		block(middle+Vector3(-side*.319,1.156,.0),Vector3(.046,1.761,.041),wood)
		block(middle+Vector3(side*.31,1.156,.0),Vector3(.068,1.761,.041),wood)
		for height in [.38,.881,1.812]:
			block(middle+Vector3(.0,height,.013),Vector3(.683,.091,.047),board)
			for k in [-.269,.0,.269]:
				block(middle+Vector3(k,height,.045),Vector3(.024,.028,.025),IRON)
		handle(panel+Vector3(side*.148,1.20,.044))
		var x=side*3.64
		for k in 6:
			block(Vector3(x+(k-2.5)*.216,1.73,face+.146),Vector3(.022,.775,.047),wood.darkened(.119))
		for y in [1.411,2.047]:
			block(Vector3(x,y,face+.144),Vector3(1.45,.038,.056),crossbar)
		block(Vector3(x,2.289,face+.101),Vector3(1.88,.093,.29),crossbar)

func fine()->ArrayMesh:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	fittings()
	leaves()
	st.index()
	return st.commit()
