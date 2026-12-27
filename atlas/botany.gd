extends RefCounted

# Sprigs follow a branched skeleton. The small atlas preserves a detailed
# silhouette with a few bent surfaces per shoot, even in a dense wood.
var bark:=SurfaceTool.new()
var foliage:=SurfaceTool.new()
var random:=RandomNumberGenerator.new()

func ring(axis:Vector3)->Basis:
	var side:=axis.cross(Vector3.FORWARD)
	if side.length_squared()<.0001: side=axis.cross(Vector3.RIGHT)
	side=side.normalized()
	return Basis(side,axis,side.cross(axis).normalized())

func branch(a:Vector3,b:Vector3,root_radius:float,tip_radius:float,sides:int=5,
		start_flex:float=0.,end_flex:float=0.,phase:float=0.)->void:
	var frame:=ring((b-a).normalized())
	for i in sides:
		var u:=frame*Vector3(cos(i*TAU/sides),0,sin(i*TAU/sides))
		var v:=frame*Vector3(cos((i+1)*TAU/sides),0,sin((i+1)*TAU/sides))
		for n in [0,1,2,0,2,3]:
			var axis:Vector3=u if n in [0,3] else v
			var pos:Vector3=(a+axis*root_radius) if n<2 else (b+axis*tip_radius)
			bark.set_normal(axis)
			bark.set_uv2(Vector2(start_flex if n<2 else end_flex,phase))
			bark.add_vertex(pos)

func sprig(center:Vector3,width:Vector3,length:Vector3,tile:Vector2,shade:float,
		start_flex:float=0.,end_flex:float=0.,phase:float=0.)->void:
	var corners:=[center-width-length,center+width-length,center+width+length,center-width+length,center+Vector3.UP*width.length()*.23]
	var uvs:=[Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0),Vector2(.5,.5)]
	for i in 4:
		for n in [i,(i+1)%4,4]:
			foliage.set_uv((tile+uvs[n])*.5)
			foliage.set_uv2(Vector2(lerpf(start_flex,end_flex,uvs[n].y),phase))
			foliage.set_color(Color(shade,shade,shade))
			var normal:Vector3=(Vector3.UP*1.6+(corners[n]-center)).normalized()
			foliage.set_normal(normal)
			foliage.add_vertex(corners[n])

func tree(conifer:bool,seed_value:int)->Array:
	random.seed=seed_value
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	var height:=1.68 if conifer else 1.30
	var lean:=Vector3(random.randf_range(-.085,.085),0,random.randf_range(-.10,.10))
	if conifer:
		pine(lean,height)
		bark.index()
		foliage.index()
	else:
		branch(Vector3(0,-.09,0),Vector3.UP*.58+lean*.35,.07,.047)
		branch(Vector3.UP*.58+lean*.35,Vector3.UP*height+lean,.047,.008)
		for i in 13:
			var theta:=i*2.39996+random.randf_range(-.23,.23)
			var o:=Vector3(cos(theta),0,sin(theta))
			var side:=Vector3(-o.z,0,o.x)
			var fraction:=float(i)/13
			var split:=Vector3.UP*(.32+.67*fraction)+lean*.4
			var reach:=.28+.30*sin(fraction*PI+.55)
			var fork:=split+o*(reach*.69)+Vector3.UP*(.28+.12*random.randf())
			branch(split,fork,.032-.011*fraction,.015)
			for j in [-1,0,1]:
				var tip:Vector3=fork+o*(reach*.62)+side*j*.13+Vector3.UP*random.randf_range(.12,.34)
				branch(fork,tip,.015,.004)
				# Fine forks break up the blunt outline when the canopy is bare.
				var twig:Vector3=tip+o*.07+side*.055*j+Vector3.UP*.13
				branch(tip,twig,.006,.0018,3)
				branch(tip.lerp(twig,.4),twig+side*.07-Vector3.UP*.035,.003,.001,3)
				var span:=random.randf_range(.20,.32)
				sprig(tip,side*span,(Vector3.UP*.68+o*.70)*span,Vector2.ZERO,clampf(.55+tip.y*.28,.66,1))
				if j==0:
					sprig(tip+Vector3.UP*.09,o*span,(side*.72+Vector3.UP*.58)*span,Vector2.ZERO,.87)
	return [bark.commit(),foliage.commit()]

# Four tapered clusters take the same number of triangles as a rectangular
# sprig. Their tips point around the shoot and the two rear clusters start
# further up the stem. The silhouette survives alpha mipmap filtering.
func needle_spray(root:Vector3, tip:Vector3, across:Vector3, shade:float)->void:
	var stem:=tip-root
	var axis:=stem.normalized()
	var side:=across.slide(axis).normalized()
	var up:=axis.cross(side)
	var span:=across.length()
	var phase:=root.dot(Vector3(17.1,37.2,-14.8))
	for i in 4:
		var angle:=phase+i*2.39996
		var aim:=side*cos(angle)+up*sin(angle)
		var base:=root+stem*(.06*i)
		var edge:=axis.cross(aim)*span*(.52+.09*sin(angle))
		var point:=base+stem*(.68+.22*cos(1.3*angle))+aim*span*(1.03+.27*sin(2.*angle))
		if i==0: point=tip+aim*span*.39
		var normal:=(Vector3.UP+aim*.67).normalized()
		var color:=shade*(.90+.09*cos(angle))
		var points:=[base-edge,base+edge,point]
		var uvs:=[Vector2(.526,.486),Vector2(.974,.486),Vector2(.75,.009)]
		for j in 3:
			var c:=color*(1.09 if j==2 else .94)
			foliage.set_uv(uvs[j])
			foliage.set_uv2(Vector2(0.,-2.-fposmod(angle,TAU)))
			foliage.set_normal(normal)
			foliage.set_color(Color(c,c,c))
			foliage.add_vertex(points[j])

# The leader bears staggered whorls. Each lateral starts on an actual
# piece of wood, curves outwards and carries its own two ranks of needles.
func pine(lean:Vector3,height:float)->void:
	var collar:=Vector3.UP*.098
	var leader:=Vector3.UP*height+lean
	branch(Vector3.DOWN*.065,collar,.061,.043,8)
	branch(collar,leader,.043,.006,7)
	for i in 6:
		var angle:=i*TAU/6.+random.randf_range(-.29,.29)
		var root:=Vector3(cos(angle),0,sin(angle))*random.randf_range(.12,.20)
		branch(collar*.78,root*.50+Vector3.UP*.019,.024,.017,5)
		branch(root*.50+Vector3.UP*.019,root-Vector3.UP*.016,.017,.006,4)
	for tier in 8:
		var age:=float(tier)/7.
		var count:=random.randi_range(5,7)
		for j in count:
			var angle:=tier*2.19+TAU*j/count+random.randf_range(-.22,.22)
			var out:=Vector3(cos(angle),0,sin(angle))
			var side:=Vector3(-out.z,0,out.x)
			var base:=collar.lerp(leader,.20+.707*age+random.randf_range(-.048,.048))
			var reach:=random.randf_range(.34,.46)*(1.-.72*age)
			var sweep:=.049*sin(2.7*angle+age*15.)
			var elbow:=base+out*reach*.53+Vector3.UP*(lerpf(-.038,.074,age)+.56*sweep)
			var tip:=base+out*reach+side*reach*random.randf_range(-.21,.21)+Vector3.UP*(lerpf(-.048,.14,age)+sweep)
			var thick:=lerpf(.013,.005,age)
			branch(base,elbow,thick,thick*.62,4)
			branch(elbow,tip,thick*.62,.002,3)
			var shade:=.65+.26*age+random.randf_range(-.07,.05)
			for k in 5:
				var u:=(k+.3)/5.
				var joint:=base.lerp(elbow,.43+.57*u*2.) if u<.5 else elbow.lerp(tip,(u-.5)*1.54)
				var sign_side:=1. if k%2 else -1.
				var extent:=reach*random.randf_range(.24,.40)
				var twig:=joint+(out*.78+side*sign_side*(1.-.42*u))*extent
				twig.y+=random.randf_range(-.035,.047)+.041*age
				branch(joint,twig,.004,.0015,3)
				var fan:=(side-out*sign_side*.72+Vector3.UP*random.randf_range(-.77,.77)).normalized()
				var width:=.021+extent*.33
				needle_spray(joint,joint.lerp(twig,1.49),fan*width*1.23,shade)
				if k%2==0:
					var bud:=twig+Vector3.UP*.049+out*width
					needle_spray(twig,twig.lerp(bud,1.33),side*width*.81,shade+.05)
			var bud:=tip+out*.074+Vector3.UP*.05
			needle_spray(elbow.lerp(tip,.79),tip.lerp(bud,1.46),side*.069,shade+.06)
	for i in 5:
		var out:=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5.)
		needle_spray(leader-Vector3.UP*.13,leader+out*.061+Vector3.UP*.05,out.cross(Vector3.UP)*.042,.97)

func distant_trunk()->ArrayMesh:
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	branch(Vector3.DOWN*.06,Vector3.UP*.84,.054,.027,4)
	return bark.commit()

func distant_boughs(drooping:bool=false)->ArrayMesh:
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crotch:=Vector3(.035,.55,.025)
	branch(Vector3.DOWN*.03,crotch,.067,.044,4)
	for i in 5:
		var angle:=i*2.39996
		var out:=Vector3(cos(angle),0,sin(angle))
		var side:=Vector3(-out.z,0,out.x)
		var knuckle:=crotch+out*.30+Vector3.UP*(.29+.04*i)
		var tip:=knuckle+out*.18+side*.09+Vector3.UP*.21
		branch(crotch,knuckle,.035,.018,3)
		branch(knuckle,tip,.018,.006,3)
		if drooping:
			branch(tip,tip+out*.06+Vector3.DOWN*.38,.006,.0015,3)
		else:
			branch(knuckle,knuckle+out*.10-side*.18+Vector3.UP*.31,.015,.003,3)
	return bark.commit()

func distant_tree(conifer:bool)->ArrayMesh:
	foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var t:=i*TAU/5
		var out:=Vector3(cos(t),0,sin(t))
		var side:=Vector3(-out.z,0,out.x)
		if conifer:
			# Three narrowing tiers leave gaps between the needle-bearing boughs.
			for tier in 3:
				var width:=.36-.097*tier
				var crown:=out*width*.54+Vector3.UP*(.67+.36*tier)
				sprig(crown,side*width,Vector3.UP*.32-out*width*.66,Vector2(1,0),.73+.095*tier)
		else:
			sprig(out*.24+Vector3.UP*.91,side*.52,Vector3.UP*.43-out*.27,Vector2.ZERO,.88)
	if not conifer: sprig(Vector3.UP*1.18,Vector3.RIGHT*.49,Vector3.BACK*.49,Vector2.ZERO,.94)
	return foliage.commit()

func grass(flowers:bool)->ArrayMesh:
	foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var theta:=i*PI/3
		var out:=Vector3(cos(theta),0,sin(theta))
		sprig(Vector3.UP*.18,out*.26,Vector3.UP*.24,Vector2(1 if flowers else 0,1),.90)
	return foliage.commit()

func rock(seed_value:int)->ArrayMesh:
	random.seed=seed_value
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lower:=[]
	var upper:=[]
	var middle:=[]
	for i in 8:
		var angle:=TAU*i/8+random.randf_range(-.12,.12)
		var rad:=random.randf_range(.37,.65)
		var pos:=Vector3(cos(angle)*rad,0,sin(angle)*rad*.68)
		lower.append(pos*.81+Vector3.DOWN*.13)
		middle.append(pos+Vector3.UP*random.randf_range(.08,.21))
		upper.append(pos*random.randf_range(.40,.71)+Vector3(.04,random.randf_range(.23,.41),0))
	for i in 8:
		var j:=(i+1)%8
		var triangles:=[lower[i],middle[i],middle[j],lower[i],middle[j],lower[j],middle[i],upper[i],upper[j],middle[i],upper[j],middle[j],upper[i],Vector3(.04,.38,0),upper[j]]
		for t in range(0,triangles.size(),3):
			var a:Vector3=triangles[t]
			var b:Vector3=triangles[t+1]
			var c:Vector3=triangles[t+2]
			var n:Vector3=(c-a).cross(b-a).normalized()
			var reverse:=n.dot((a+b+c)/3-Vector3.UP*.1)<0
			if reverse: n=-n
			for pos in ([a,c,b] if reverse else [a,b,c]):
				surface.set_normal(n)
				surface.add_vertex(pos)
	return surface.commit()




# Camphor crowns rise above a straight bole. The broader banyan branches start
# lower, send roots down from their shoulders and spread into a flatter crown.
func evergreen_tree(banyan: bool, seed_value: int) -> Array:
	random.seed = seed_value
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fork := Vector3(.03, .43 if banyan else .66, .02)
	branch(Vector3.DOWN*.035, fork, .10 if banyan else .065, .054, 7)
	for i in 12:
		var theta := i * 2.39996 + random.randf_range(-.18, .18)
		var out := Vector3(cos(theta), 0, sin(theta))
		var side := Vector3(-out.z, 0, out.x)
		var t := float(i)/11.
		var reach := lerpf(.80, .28, t) if banyan else lerpf(.50, .12, t)
		var crown_height := lerpf(.91, 1.17, t) if banyan else lerpf(1.04, 1.52, t)
		var shoulder := fork + out * reach * .60 + Vector3.UP * (.27 + .17*t)
		branch(fork, shoulder, .044, .026, 5)
		if banyan and i % 3 == 0:
			branch(shoulder, Vector3(shoulder.x+.01, 0, shoulder.z), .018, .012, 4)
		for j in [-1, 0, 1]:
			var tip: Vector3 = out * reach + side * j * .16 + Vector3.UP * crown_height
			branch(shoulder, tip, .025, .006, 4)
			var width := random.randf_range(.24, .34)
			sprig(tip, side*width, (out*.82+Vector3.UP*.55)*width, Vector2.ZERO, .84 + .12*t)
			sprig(tip+Vector3.UP*.075, out*width, (side*.67+Vector3.UP*.61)*width, Vector2.ZERO, .92)
	return [bark.commit(), foliage.commit()]

func distant_evergreen(banyan: bool) -> ArrayMesh:
	foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width := .84 if banyan else .57
	var height := .42 if banyan else .59
	var base := .94 if banyan else 1.12
	for i in 7:
		var theta := i * TAU/7.
		var out := Vector3(cos(theta), 0, sin(theta))
		var side := Vector3(-out.z, 0, out.x)
		sprig(Vector3.UP*base+out*width*.49, side*width*.73, Vector3.UP*height-out*width*.48, Vector2.ZERO, .88)
	sprig(Vector3.UP*(base+height*.53), Vector3.RIGHT*width*.76, Vector3.BACK*width*.76, Vector2.ZERO, .95)
	return foliage.commit()
