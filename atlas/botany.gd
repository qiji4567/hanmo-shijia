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

func branch(a:Vector3,b:Vector3,root_radius:float,tip_radius:float,sides:int=5)->void:
	var frame:=ring((b-a).normalized())
	for i in sides:
		var u:=frame*Vector3(cos(i*TAU/sides),0,sin(i*TAU/sides))
		var v:=frame*Vector3(cos((i+1)*TAU/sides),0,sin((i+1)*TAU/sides))
		for n in [0,1,2,0,2,3]:
			var axis:Vector3=u if n in [0,3] else v
			var pos:Vector3=(a+axis*root_radius) if n<2 else (b+axis*tip_radius)
			bark.set_normal(axis)
			bark.add_vertex(pos)

func sprig(center:Vector3,width:Vector3,length:Vector3,tile:Vector2,shade:float)->void:
	var corners:=[center-width-length,center+width-length,center+width+length,center-width+length,center+Vector3.UP*width.length()*.23]
	var uvs:=[Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0),Vector2(.5,.5)]
	for i in 4:
		for n in [i,(i+1)%4,4]:
			foliage.set_uv((tile+uvs[n])*.5)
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
	branch(Vector3(0,-.09,0),Vector3.UP*.58+lean*.35,.07,.047)
	branch(Vector3.UP*.58+lean*.35,Vector3.UP*height+lean,.047,.008)
	if conifer:
		for whorl in 7:
			var level:float=.28+whorl*.194+random.randf_range(-.032,.032)
			var reach:float=.55*(1.0-whorl*.128)
			for i in 7:
				var theta:float=i*TAU/7+whorl*2.39+random.randf_range(-.24,.24)
				var out:=Vector3(cos(theta),0,sin(theta))
				var side:=Vector3(-out.z,0,out.x)
				var root:=Vector3.UP*level+lean*(level/height)
				var shoulder:=root+out*reach*.44+Vector3.UP*random.randf_range(.015,.09)
				var tip:=root+out*(reach*random.randf_range(.81,1.24))-Vector3.UP*(reach*random.randf_range(.06,.44))
				if i%2==0:
					branch(root,shoulder,.018,.011)
					branch(shoulder,tip,.011,.003,3)
				# Outward-facing fans are wide at the shoulder and tapered at the tip.
				var fan:=side*(.042+reach*.46)
				sprig((shoulder+tip)*.5,fan,(tip-shoulder)*.82,Vector2(1,0),.68+.30*level/height)
				sprig(shoulder,fan*.82,(shoulder-root)*.67+Vector3.UP*.08,Vector2(1,0),.74+.22*level/height)
				for flank:float in [-1.,1.]:
					var fork:=shoulder.lerp(tip,.35)
					var shoot:=out*reach*.28+side*reach*.37*flank+Vector3.UP*reach*random.randf_range(-.22,.16)
					sprig(fork+shoot*.45,fan*.52,shoot*.65,Vector2(1,0),random.randf_range(.56,.90))
		sprig(lean+Vector3.UP*(height-.10),Vector3.RIGHT*.07,Vector3.UP*.12,Vector2(1,0),.97)
		sprig(lean+Vector3.UP*(height-.10),Vector3.BACK*.07,Vector3.UP*.12,Vector2(1,0),.97)
	else:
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
				var width:=.46-.115*tier
				var crown:=out*width*.54+Vector3.UP*(.55+.42*tier)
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
