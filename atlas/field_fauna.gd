extends RefCounted

const Builder = preload("res://atlas/animal_mesh_builder.gd")
const ANIMALS := {
	"hare": {"form":"existing","size":Vector2i(1,1),"spacing":0.8},
	"pika": {"form":"existing","size":Vector2i(3,6),"spacing":0.58},
	"boar": {"form":"existing","size":Vector2i(4,8),"spacing":1.85},
	"fox": {"form":"existing","size":Vector2i(1,1),"spacing":1},
	"mallard": {"form":"waterfowl","size":Vector2i(4,8),"spacing":0.88},
	"gull": {"form":"existing_flyer","size":Vector2i(4,8),"spacing":1.5},
	"dragonfly": {"form":"existing_flyer","size":Vector2i(2,4),"spacing":0.45},
	"butterfly": {"form":"existing_flyer","size":Vector2i(2,5),"spacing":0.4},
	"pheasant": {"form":"land_bird","size":Vector2i(3,6),"spacing":1.15,"scale":1.0,"tint":Color("#9c623a")},
	"muntjac": {"form":"hoof","size":Vector2i(1,1),"spacing":2.0,"scale":0.66,"tint":Color("#a8653b")},
	"macaque": {"form":"primate","size":Vector2i(5,9),"spacing":1.55,"scale":1.0,"tint":Color("#857156")},
	"tit": {"form":"bird","size":Vector2i(3,6),"spacing":0.85,"scale":0.32,"tint":Color("#a3a14c")},
	"sparrow": {"form":"bird","size":Vector2i(5,9),"spacing":0.68,"scale":0.3,"tint":Color("#9a6745")},
	"quail": {"form":"land_bird","size":Vector2i(2,5),"spacing":0.52,"scale":0.48,"tint":Color("#8f754d")},
	"weasel": {"form":"crawler","size":Vector2i(1,1),"spacing":1.0,"scale":1.0,"tint":Color("#a36932")},
	"blue_sheep": {"form":"hoof","size":Vector2i(4,8),"spacing":2.25,"scale":1.0,"tint":Color("#8c8679")},
	"yak": {"form":"bovid","size":Vector2i(3,7),"spacing":3.2,"scale":1.16,"tint":Color("#392f2a")},
	"snowcock": {"form":"land_bird","size":Vector2i(3,6),"spacing":1.1,"scale":0.93,"tint":Color("#989184")},
	"gazelle": {"form":"hoof","size":Vector2i(3,7),"spacing":2.3,"scale":0.87,"tint":Color("#b89a6c")},
	"jerboa": {"form":"hopper","size":Vector2i(1,1),"spacing":0.8,"scale":0.28,"tint":Color("#ba9871")},
	"sandgrouse": {"form":"bird","size":Vector2i(4,8),"spacing":1.25,"scale":0.6,"tint":Color("#b39869")},
	"egret": {"form":"wading_bird","size":Vector2i(2,5),"spacing":2.1,"scale":1.0,"tint":Color("#eee8d6")},
	"teal": {"form":"duck","size":Vector2i(4,8),"spacing":0.85,"scale":0.76,"tint":Color("#9b9883")},
	"frog": {"form":"frog","size":Vector2i(3,6),"spacing":0.42,"scale":1.0,"tint":Color("#627047")},
	"crucian": {"form":"fish","size":Vector2i(6,12),"spacing":0.3,"scale":0.85,"tint":Color("#a6a89a")},
	"grass_carp": {"form":"fish","size":Vector2i(5,9),"spacing":0.58,"scale":1.5,"tint":Color("#707e59")},
	"silver_carp": {"form":"fish","size":Vector2i(6,10),"spacing":0.55,"scale":1.35,"tint":Color("#b2baba")},
	"anchovy": {"form":"fish","size":Vector2i(8,14),"spacing":0.22,"scale":0.62,"tint":Color("#9fabb0")},
	"mackerel": {"form":"fish","size":Vector2i(6,12),"spacing":0.45,"scale":1.26,"tint":Color("#657f83")},
	"yellow_croaker": {"form":"fish","size":Vector2i(6,12),"spacing":0.32,"scale":0.86,"tint":Color("#c0a16a")},
	"tern": {"form":"bird","size":Vector2i(4,7),"spacing":1.25,"scale":0.75,"tint":Color("#d4d8d4")},
	"zebra": {"form":"equid","size":Vector2i(5,10),"spacing":3.2,"scale":1.38,"tint":Color("#ded7c5")},
	"wildebeest": {"form":"bovid","size":Vector2i(6,11),"spacing":3.2,"scale":1.16,"tint":Color("#6a6258")},
	"meerkat": {"form":"crawler","size":Vector2i(5,8),"spacing":0.75,"scale":0.72,"tint":Color("#a28963")},
	"flamingo": {"form":"wading_bird","size":Vector2i(5,9),"spacing":2.15,"scale":1.32,"tint":Color("#df9c9b")},
	"lemur": {"form":"primate","size":Vector2i(4,8),"spacing":1.3,"scale":0.87,"tint":Color("#aaa498")},
	"bison": {"form":"bovid","size":Vector2i(5,10),"spacing":3.55,"scale":1.38,"tint":Color("#614631")},
	"pronghorn": {"form":"hoof","size":Vector2i(4,8),"spacing":2.5,"scale":1.05,"tint":Color("#a9845e")},
	"caribou": {"form":"hoof","size":Vector2i(4,8),"spacing":2.9,"scale":1.2,"tint":Color("#8d7d65")},
	"prairie_dog": {"form":"hopper","size":Vector2i(4,8),"spacing":0.64,"scale":0.58,"tint":Color("#a68455")},
	"capybara": {"form":"bovid","size":Vector2i(4,8),"spacing":1.7,"scale":0.58,"tint":Color("#917049")},
	"guanaco": {"form":"camelid","size":Vector2i(4,8),"spacing":2.5,"scale":1.07,"tint":Color("#a87957")},
	"macaw": {"form":"bird","size":Vector2i(2,5),"spacing":1.35,"scale":0.81,"tint":Color("#ba3c3c")},
	"roe": {"form":"hoof","size":Vector2i(2,4),"spacing":1.85,"scale":0.86,"tint":Color("#a47750")},
	"chamois": {"form":"hoof","size":Vector2i(3,7),"spacing":2.1,"scale":0.89,"tint":Color("#847050")},
	"starling": {"form":"bird","size":Vector2i(5,9),"spacing":0.8,"scale":0.47,"tint":Color("#53516c")},
	"kangaroo": {"form":"hopper","size":Vector2i(4,8),"spacing":2.05,"scale":2.15,"tint":Color("#918374")},
	"wallaroo": {"form":"hopper","size":Vector2i(1,3),"spacing":1.8,"scale":1.6,"tint":Color("#665c53")},
	"emu": {"form":"ratite","size":Vector2i(2,5),"spacing":2.65,"scale":1.0,"tint":Color("#8c8070")},
	"cockatoo": {"form":"bird","size":Vector2i(3,7),"spacing":1.15,"scale":0.74,"tint":Color("#eee6ce")},
	"adelie": {"form":"penguin","size":Vector2i(5,10),"spacing":0.9,"scale":1.0,"tint":Color("#313843")},
	"herring": {"form":"fish","size":Vector2i(8,14),"spacing":0.32,"scale":0.98,"tint":Color("#849da3")},
	"sardine": {"form":"fish","size":Vector2i(8,14),"spacing":0.25,"scale":0.76,"tint":Color("#9eabb2")},
	"skipjack": {"form":"fish","size":Vector2i(5,9),"spacing":0.76,"scale":1.62,"tint":Color("#697e97")},
	"krill": {"form":"shrimp","size":Vector2i(10,16),"spacing":0.095,"scale":1.0,"tint":Color("#af786e")},
	"arctic_cod": {"form":"fish","size":Vector2i(6,12),"spacing":0.31,"scale":0.86,"tint":Color("#7e8d82")},
	"goose": {"form":"duck","size":Vector2i(5,9),"spacing":1.25,"scale":1.4,"tint":Color("#a29882")},
	"chital": {"form":"hoof","size":Vector2i(4,8),"spacing":2.5,"scale":1.04,"tint":Color("#aa754e")},
	"peafowl": {"form":"land_bird","size":Vector2i(2,5),"spacing":1.5,"scale":1.42,"tint":Color("#277276")},
	"muskox": {"form":"bovid","size":Vector2i(4,8),"spacing":2.5,"scale":0.95,"tint":Color("#4d423a")},
	"petrel": {"form":"bird","size":Vector2i(3,7),"spacing":1.8,"scale":1.0,"tint":Color("#716758")},
	"crab": {"form":"crab","size":Vector2i(2,5),"spacing":0.52,"scale":1.0,"tint":Color("#777357")},
}

static func mesh(id:String, wing:int = 0) -> ArrayMesh:
	var profile:Dictionary = ANIMALS[id]
	var tint:Color = profile.tint
	var b := Builder.new()
	b.surface.set_uv2(Vector2.ZERO)
	match profile.form:
		"bird", "land_bird", "wading_bird", "ratite", "duck", "penguin":
			bird(b,id,profile.form,tint,wing)
		"fish", "shrimp":
			swimmer(b,id,tint)
		"frog", "crab":
			bank_animal(b,profile.form,tint)
		_:
			mammal(b,id,profile.form,tint)
	return b.finish()

# A bowed rachis and asymmetric vanes give the outer primaries separate tips.
static func flight_feather(b,base:Vector3,tip:Vector3,width:float,tint:Color)->void:
	var axis := tip-base
	var across := Vector3(-axis.z,0,axis.x).normalized()*width
	var last := base
	var left := base
	var right := base
	for i in 4:
		var u := (i+1)/4.
		var spread := sin(PI*u)*.73+(1.-u)*.27
		var centre := base+axis*u+Vector3.UP*sin(PI*u)*width*.42
		var l := centre+across*spread-Vector3.UP*spread*width*.22
		var r := centre-across*spread*.74-Vector3.UP*spread*width*.16
		b.tri(last,centre,l,tint)
		b.tri(last,l,left,tint)
		b.tri(last,right,r,tint.darkened(.075))
		b.tri(last,r,centre,tint.darkened(.075))
		last=centre
		left=l
		right=r

static func bird(b, id:String, form:String, tint:Color, wing:int) -> void:
	var dark := Color("#363532")
	var pale := tint.lightened(.36)
	if wing != 0:
		var tip := Vector3(-.22,.025,wing*.61)
		var joint := Vector3(-.012,.052,wing*.31)
		b.tri(Vector3(.10,0,0),joint,Vector3(-.19,0,0),tint)
		b.tri(joint,Vector3(-.19,0,0),Vector3(-.24,.025,wing*.27),pale)
		var outer := Color("#354491") if id=="macaw" else tint.darkened(.28)
		for i in 8:
			var u := i/7.
			var quill := joint+Vector3(-.13*u,-.01*u,-wing*.075*u)
			var end := tip+Vector3(-.125*u,-.024*sin(PI*u),-wing*.20*pow(u,1.32))
			flight_feather(b,quill,end,.026,outer.lerp(tint,.26*u))
		return
	var height := .245
	var neck := .13
	var bill := .07
	match form:
		"bird": height = 0.
		"duck": height = .10
		"wading_bird":
			height = .55
			neck = .32
			bill = .16
		"ratite":
			height = .89
			neck = .69
		"penguin":
			height = .32
			neck = .27
	var belly := Vector3(.22,.115,.11)
	if form == "ratite": belly = Vector3(.45,.265,.235)
	if form == "penguin": belly = Vector3(.126,.29,.129)
	if form in ["bird","land_bird","duck"]:
		b.loft([Vector4(-belly.x*1.2,height+.025,.012,.013),
			Vector4(-belly.x*.80,height+.016,belly.y*.56,belly.z*.61),
			Vector4(-belly.x*.37,height,belly.y*.93,belly.z*.95),
			Vector4(belly.x*.17,height,belly.y,belly.z),
			Vector4(belly.x*.55,height+.014,belly.y*.84,belly.z*.84),
			Vector4(belly.x*.80,height+.038,belly.y*.56,belly.z*.51)],
			tint,pale,16)
	else:
		b.ellipsoid(Vector3(0,height,0),belly,tint,14)
	if form == "penguin":
		b.ellipsoid(Vector3(.053,height,0),Vector3(.085,.238,.112),Color("#eeeadb"),12)
	var shoulder := Vector3(belly.x*.54,height+.044,0)
	var head := Vector3(belly.x*.80,height+neck,0)
	b.tube(shoulder,head,.057,.032,tint,9)
	var face := tint
	if id == "peafowl": face = Color("#26527c")
	if id in ["pheasant","snowcock","tit"]: face = tint.darkened(.51)
	b.ellipsoid(head,Vector3(.068,.055,.051),face)
	if form == "duck":
		b.ellipsoid(head+Vector3(.078,-.016,0),Vector3(.057,.014,.031),Color("#aa8745"))
	else:
		var tip := head+Vector3(bill+.035,-.017,0)
		if id == "flamingo": tip.y -= .044
		b.tube(head+Vector3(.052,-.006,0),tip,.022,.004,Color("#ba965b") if id == "egret" else dark)
	if id in ["cockatoo","peafowl"]:
		for plume in 4:
			b.tube(head+Vector3(-.022,.037,0),head+Vector3(-.038-plume*.012,.10-plume*.008,0),.01,.002,Color("#ecc94b") if id == "cockatoo" else face)
	for side in [-1,1]:
		if id in ["sparrow","tit","pheasant"]:
			var cheek := Color("#deceac") if id!="pheasant" else Color("#ac493a")
			b.ellipsoid(head+Vector3(.015,-.003,side*.044),Vector3(.034,.023,.010),cheek,12)
			if id=="sparrow":
				b.ellipsoid(head+Vector3(-.001,-.002,side*.052),Vector3(.010,.009,.004),dark,10)
		b.ellipsoid(head+Vector3(.03,.014,side*.044),Vector3(.008,.008,.006),dark,7)
		if form in ["land_bird","wading_bird","ratite","penguin"]:
			var joint := Vector3(-.037,height*.40,side*belly.z*.65)
			var foot := Vector3(.008,.024,joint.z)
			b.tube(Vector3(.01,height,foot.z),joint,.024 if form == "ratite" else .011,.011,dark)
			b.tube(joint,foot,.012,.008,dark)
			b.tube(foot,foot+Vector3(.087,0,side*.012),.014,.004,dark)
		if form != "bird":
			b.ellipsoid(Vector3(-.03,height,side*belly.z*.78),Vector3(belly.x*.78,belly.y*.55,.049),pale)
		if form != "penguin":
			var tail := .46 if id in ["pheasant","macaw","peafowl"] else .27
			b.tri(Vector3(-.1,height+.031,side*.045),Vector3(-tail,height+.026,side*.031),
				Vector3(-belly.x,height+.061,-side*.062),face)

static func swimmer(b,id:String,tint:Color) -> void:
	if id == "krill":
		for i in 6:
			var p := Vector3(.075-i*.029,-i*.004,0)
			b.ellipsoid(p,Vector3(.021,.016-i*.0015,.014),tint.lightened(i*.035),8)
			for side in [-1,1]:
				b.tube(p,p+Vector3(-.025,-.024,side*.019),.003,.0007,tint,4)
		for side in [-1,1]:
			b.tube(Vector3(.08,.004,0),Vector3(.139,.012,side*.034),.0018,.0004,tint,4)
		return
	var depth := .086 if id in ["crucian","silver_carp","yellow_croaker"] else .056
	var width := .043 if depth > .07 else .034
	b.loft([Vector4(-.242,0,.015,.007),Vector4(-.13,0,depth*.65,width*.58),
		Vector4(.018,0,depth,width),Vector4(.125,.002,depth*.65,width*.85),
		Vector4(.192,-.008,.016,.013)],tint.darkened(.18),tint.lightened(.48),12)
	var fin := tint.darkened(.31)
	b.tri(Vector3(-.22,0,0),Vector3(-.31,.081,0),Vector3(-.289,0,0),fin)
	b.tri(Vector3(-.22,0,0),Vector3(-.289,0,0),Vector3(-.31,-.068,0),fin)
	b.tri(Vector3(.035,depth,0),Vector3(-.065,depth+.043,0),Vector3(-.132,depth*.6,0),fin)
	for side in [-1,1]:
		b.ellipsoid(Vector3(.145,.015,side*width*.70),Vector3(.012,.01,.007),Color("#282a28"),8)
		b.tri(Vector3(.035,-.023,side*width),Vector3(-.078,-.06,side*width*1.43),Vector3(-.05,-.013,side*width*.89),fin)
		if id in ["mackerel","sardine","skipjack"]:
			for i in 6:
				b.ellipsoid(Vector3(.07-i*.036,depth*.44,side*width*(.87-i*.035)),Vector3(.009,.011,.006),fin,6)

static func bank_animal(b, form:String, tint:Color) -> void:
	var frog := form == "frog"
	b.ellipsoid(Vector3(0,.043,0),Vector3(.074,.039,.059 if frog else .092),tint,12)
	for side in [-1,1]:
		var eye := Vector3(.049,.07,side*.034)
		b.ellipsoid(eye,Vector3.ONE*.015,tint.lightened(.27))
		b.ellipsoid(eye+Vector3(.009,.005,0),Vector3.ONE*.008,Color("#262821"))
		for leg in (2 if frog else 5):
			var hip := Vector3(.042-leg*.026,.044,side*.041)
			var knee := hip+Vector3(-.019,.012,side*(.035 if frog else .056))
			var foot := knee+Vector3(.03,-.047,side*.03)
			b.tube(hip,knee,.019 if frog else .010,.007,tint)
			b.tube(knee,foot,.009,.004,tint.darkened(.14))
		if frog:
			for i in 3:
				b.ellipsoid(Vector3(-.037+i*.024,.073,side*.029),Vector3(.010,.005,.009),tint.darkened(.42),6)
		else:
			var claw := Vector3(.106,.045,side*.085)
			b.tube(Vector3(.048,.039,side*.061),claw,.017,.012,tint)
			for prong in [-1,1]:
				b.tube(claw,claw+Vector3(.034,.005,prong*.014),.013,.004,tint.darkened(.18))

static func mammal(b,id:String,form:String,tint:Color) -> void:
	var height := .75
	var length := .63
	var girth := .22
	var neck := .23
	var face := .135
	match form:
		"bovid":
			height = .83
			girth = .32
			neck = .03
		"equid":
			height = .88
			neck = .33
		"camelid":
			height = .82
			neck = .66
		"primate","hopper":
			height = .34
			length = .26
			girth = .14
			neck = .26
			face = .09
		"crawler":
			height = .19
			length = .32
			girth = .091
			neck = .11
			face = .065
	if id == "capybara":
		height = .71
		girth = .43
		face = .24
	var dark := tint.darkened(.46)
	var pale := tint.lightened(.44)
	var hump := girth*1.3 if id in ["bison","muskox","yak","wildebeest"] else girth
	b.loft([Vector4(-length,height,girth*.61,girth*.53),Vector4(-length*.63,height,girth,girth*.89),
		Vector4(-length*.16,height,girth*.89,girth),Vector4(length*.55,height+(hump-girth)*.5,hump,girth*.90),
		Vector4(length*.77,height+neck*.35,girth*.45,girth*.57)],tint,pale,12)
	var head := Vector3(length*.79+(face*.37),height+neck,0)
	b.tube(Vector3(length*.43,height,0),head,girth*.66,face*.70,tint,12)
	b.ellipsoid(head,Vector3(face*1.18,face,face*.78),tint,12)
	var muzzle := head+Vector3(face*.94,-face*.42,0)
	b.ellipsoid(muzzle,Vector3(face*.63,face*.46,face*.62),dark,10)
	for side in [-1,1]:
		var ear := head+Vector3(-.034,face*.65,side*face*.57)
		var ear_length := .16 if form == "equid" or id == "kangaroo" else .076
		b.tube(ear,ear+Vector3(-.032,ear_length,side*.043),face*.29,.009,tint)
		b.ellipsoid(head+Vector3(face*.37,face*.21,side*face*.71),Vector3(face*.13,face*.13,.014),Color("#272321"),7)
		for rear in [true,false]:
			b.surface.set_uv2(Vector2(1. if (side>0)==rear else 2.,height))
			var hip := Vector3(length*(-.60 if rear else .49),height,side*girth*.67)
			var knee := Vector3(hip.x+(.051 if rear else -.013),height*.47,hip.z)
			var foot := Vector3(knee.x-(.064 if rear else 0.),.035,knee.z)
			if form == "hopper":
				knee.x += .11
				foot.x += .13
				if not rear: foot.y = height*.57
			var muscular := girth*(.43 if rear else .34)
			var stifle := hip.lerp(knee,.50)+Vector3(.085 if rear else -.028,0,0)
			b.tube(hip,stifle,muscular,muscular*.72,tint,12)
			b.ellipsoid(stifle,Vector3(muscular*.73,muscular*.88,muscular*.62),tint,12)
			b.tube(stifle,knee,muscular*.68,girth*.17,tint,12)
			b.tube(knee,foot,girth*.17,girth*.095,tint.darkened(.21),10)
			b.ellipsoid(foot,Vector3(girth*.28,.027,girth*.14),dark,10)
		b.surface.set_uv2(Vector2.ZERO)
		if id in ["blue_sheep","gazelle","muntjac","chamois","pronghorn","wildebeest","yak","bison","muskox","roe","caribou","chital"]:
			var wide := form == "bovid" or id == "blue_sheep"
			var root := head+Vector3(-.027,face*.73,side*face*.52)
			var bend := root+Vector3(-.03,.085,side*(.16 if wide else .04))
			var tip := bend+Vector3(-.084,.06,side*.027)
			b.tube(root,bend,.035,.022,dark)
			b.tube(bend,tip,.022,.005,dark)
			if id in ["roe","caribou","chital"]:
				b.tube(bend,bend+Vector3(.07,.12,side*.045),.020,.004,dark)
		if id in ["zebra","chital","pronghorn"]:
			for i in 9:
				var x := length*(-.64+i*.137)
				var marks := Vector3(.019,.136,.021) if id == "zebra" else Vector3(.021,.022,.016)
				var shade := dark if id == "zebra" else pale
				if id == "chital" or id == "zebra" or i>6:
					b.ellipsoid(Vector3(x,height+.022+(i%2)*.073,side*girth*.88),marks,shade,6)
	if id == "capybara": return
	var tail := Vector3(-length,height+.03,0)
	var end := tail+Vector3(-.19,-height*.58,0)
	if id in ["kangaroo","wallaroo","jerboa","meerkat","weasel","macaque","lemur"]:
		end = tail+Vector3(-length*.95,height*.1,.07)
	var sections := 7 if id == "lemur" else 2
	for i in sections:
		var shade := pale if id == "lemur" and i%2 == 0 else dark
		b.tube(tail.lerp(end,float(i)/sections),tail.lerp(end,float(i+1)/sections),.045-i*.005,maxf(.009,.04-i*.005),shade)
