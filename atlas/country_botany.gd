extends RefCounted

const Botany = preload("res://atlas/botany.gd")
const Builder = preload("res://atlas/local_mesh_builder.gd")

# First-order scaffold, secondary forks and oblique foliage sprays occupy the
# same crown volume. XZ widths below are fractions of the adult tree height.
static func broadleaf(seed_value:int, distant:bool) -> Array:
	var b := Botany.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	b.bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fork := Vector3(0.035,0.48,-0.023)
	var leader := fork+Vector3(-0.09,0.62,0.05)
	b.branch(Vector3(0,-0.035,0),fork,0.041,0.031,7)
	b.branch(fork,leader,0.031,0.013,5)
	b.branch(leader,leader+Vector3(0.052,0.31,-0.04),0.013,0.002,4)
	# Long low boughs become shorter toward the crown, with several rounded
	# lobes instead of foliage attached only to the very ends of branches.
	for tier in 12:
		var u := (tier+0.5)/12.0
		var angle := tier*2.39996+rng.randf_range(-0.22,0.22)
		var out := Vector3(cos(angle),0,sin(angle))
		var side := Vector3(-out.z,0,out.x)
		var shoulder := fork.lerp(leader,u)
		var reach := rng.randf_range(0.85,1.10)*(0.40-0.19*u)
		var elbow := shoulder + out*reach*0.56 + Vector3.UP*(0.115+0.10*u)
		var end := elbow + out*reach*0.53 + Vector3.UP*rng.randf_range(0.09,0.18)
		b.branch(shoulder,elbow,0.022-0.009*u,0.012,4)
		b.branch(elbow,end,0.012,0.0045,4)
		for k in [-1,0,1]:
			var fan := end + side * (float(k)*reach*0.31) + Vector3.UP*rng.randf_range(0.03,0.14)
			var twig := elbow.lerp(end,0.6)
			b.branch(twig,fan,0.0058,0.0025,3)
			var count := 2 if distant else 6
			for j in count:
				var az := j*2.39996 + angle + float(k)
				var dir := Vector3(cos(az),0,sin(az))
				var tangent := Vector3(-dir.z,0,dir.x)
				var c := fan + dir*rng.randf_range(0.04,0.15) + Vector3.UP*rng.randf_range(-0.06,0.12)
				var width := rng.randf_range(0.18,0.26)*(1.25 if distant else 1.0)
				var tilt := rng.randf_range(0.34,0.85)
				var shade := clampf(0.43+(c.y-0.6)*0.56 + (c*Vector3(1,0,1)).length()*0.18,0.42,1.0)
				b.sprig(c,tangent*width,(Vector3.UP*tilt+dir*(1.-tilt))*width*1.55,Vector2.ZERO,shade)
	return [b.bark.commit(),b.foliage.commit()]

static func grass_tussock(detailed:=false) -> ArrayMesh:
	var grass:=preload("res://atlas/meadow_floor.gd").new()
	if detailed:
		grass.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		grass.bank_segments=5
		grass.midrib_scale=1.
		grass.surface.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_FLOAT)
	var b := Builder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1231
	# Blade strips bend in a fan; the vertex ramp darkens the bases between
	# culms. A clump covers around half a metre in ordinary meadow.
	for i in 22:
		var a := rng.randf()*TAU
		var out := Vector3(cos(a),0,sin(a))
		var edge := Vector3(-out.z,0,out.x)
		var foot := out*rng.randf_range(0.016,0.20)
		var h := rng.randf_range(0.09,0.38)
		var width := rng.randf_range(0.008,0.017)
		# Young leaves stand upright. Older outer blades fan further
		# from the centre and droop back below the arch in all three LODs.
		var spread:=smoothstep(.025,.19,foot.length())
		var curl:=1.-spread*(.32+.19*sin(3.*a+1.))
		var reach:=out*h*(rng.randf_range(.42,.76)+.39*spread)
		var mid:=foot+reach*.31+Vector3.UP*h*(.83-.23*spread)
		var tip:=foot+reach+Vector3.UP*h*curl
		var v := rng.randf_range(0.55,0.99)
		if detailed:
			grass.surface.set_uv2(Vector2(foot.x,foot.z))
			grass.leaf(foot,h,reach,width*.69,Color("#5d7138").lerp(Color("#bcc170"),v-.36),curl)
			continue
		b.surface.set_uv2(Vector2(foot.x,foot.z))
		b.tri(foot-width*edge,mid-edge*width*.68,foot+width*edge,Color(v*.57,v*.57,v*.57))
		b.tri(foot+width*edge,mid-edge*width*.68,mid+edge*width*.68,Color(v*.72,v*.72,v*.72))
		b.tri(mid-edge*width*.68,tip,mid+edge*width*.68,Color(v,v,v))
	if detailed:
		grass.surface.index()
		return grass.surface.commit()
	return b.finish()

# The walking layer has a three-triangle version of each curved leaf.
# Retain both root edges, the third bend and the actual tip. Reuse the
# sampled normals, colour, UV and contact anchor at each surviving point.
# The much more distant ground cover keeps its inexpensive tint material.
static func middle_tussock(close:ArrayMesh)->ArrayMesh:
	var source:=close.surface_get_arrays(0)
	var order:PackedInt32Array=source[Mesh.ARRAY_INDEX]
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ribs:PackedFloat32Array=source[Mesh.ARRAY_CUSTOM0]
	mesh.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_FLOAT)
	for base in range(0,order.size(),27):
		for offset in [0,13,2,2,13,17,13,25,17]:
			var point:=order[base+offset]
			var k:=point*4
			mesh.set_custom(0,Color(ribs[k],ribs[k+1],ribs[k+2],ribs[k+3]))
			mesh.set_color(source[Mesh.ARRAY_COLOR][point])
			mesh.set_normal(source[Mesh.ARRAY_NORMAL][point])
			mesh.set_uv(source[Mesh.ARRAY_TEX_UV][point])
			mesh.set_uv2(source[Mesh.ARRAY_TEX_UV2][point])
			mesh.add_vertex(source[Mesh.ARRAY_VERTEX][point])
	mesh.index()
	var result:=mesh.commit()
	result.custom_aabb=close.get_aabb()
	return result

# The base mesh and its optional near blades use the exact same roots and
# attachment nodes. Each root owns its wind phase and contact sample (UV2).
static func reed_bed(detail:bool) -> ArrayMesh:
	var stems := Builder.new()
	stems.surface.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_FLOAT)
	var grass := preload("res://atlas/meadow_floor.gd").new()
	grass.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	grass.surface.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_FLOAT)
	grass.bank_segments=8
	var rng := RandomNumberGenerator.new()
	rng.seed = 287
	for i in 11:
		var foot := Vector3(rng.randf_range(-.54,.54),0,rng.randf_range(-.45,.45))
		var tip := foot+Vector3(rng.randf_range(-.13,.13),rng.randf_range(.85,1.85),.1)
		var root := Vector2(foot.x,foot.z)
		var crown := tip+Vector3(.025,.21,.015)
		stems.surface.set_uv2(root)
		stems.surface.set_uv(Vector2.ZERO)
		grass.surface.set_uv2(root)
		var prev := foot
		for j in 4:
			var joint := foot.lerp(tip,.25+.19*j)
			var sweep := Vector3.RIGHT.rotated(Vector3.UP,2.4*i+3.03*j)
			var tone := Color("#657841").lerp(Color("#adba65"),.19*j)
			if not detail:
				reed_segment(stems.surface,prev,joint,.011-.001*j,.010-.001*j,tone)
				if j in [0,2]:
					stems.surface.set_custom(0,Color(joint.x,joint.y,joint.z,3.))
					var mid := joint+sweep*.27+Vector3.UP*.24
					var width := sweep.cross(Vector3.UP)*.024
					stems.tri(joint,mid+width,mid-width,tone)
					stems.tri(mid-width,mid+width,joint+sweep*.52+Vector3.UP*.17,tone)
			else:
				# A whole leaf pivots about this attachment, including both
				# edges of the folded base. UV2 still identifies the foot.
				grass.surface.set_custom(0,Color(joint.x,joint.y,joint.z,-1.))
				grass.leaf(joint,.51-.056*j,sweep*(.62-.074*j),.019,tone,.25+.17*j)
				grass.leaf(joint,.33,sweep.rotated(Vector3.UP,1.67)*.39,.012,tone,.63)
			prev = joint
		if not detail:
			reed_segment(stems.surface,prev,tip,.007,.005,Color("#9ea457"))
			reed_segment(stems.surface,tip,crown,.005,.002,Color("#aa8954"))
			continue
		for k in 29:
			var u := float(k)/29.
			var start := tip.lerp(crown,u)
			grass.surface.set_custom(0,Color(tip.x,tip.y,tip.z,-2.-u))
			var axis := Vector3.RIGHT.rotated(Vector3.UP,2.39996*k+i)
			var edge := axis.cross(Vector3.UP)*(.005-.002*u)
			var end := start+axis*(.013+.068*(1.-u))+Vector3.UP*(.102+.035*sin(i+k))
			var mid := start.lerp(end,.54)+axis*.012
			var gold := Color("#986137").lerp(Color("#f3dfb3"),.35*u+.17+.15*sin(k*2.1))
			var n := (axis+Vector3.UP*.36).normalized()
			# 4..5 identifies a plume, with no extra displacement at its base.
			grass.vertex(start,n,gold.darkened(.28),0.,4.)
			grass.vertex(mid-edge,n,gold,-1.,4.5)
			grass.vertex(mid+edge,n,gold,1.,4.5)
			grass.vertex(mid-edge,n,gold,-1.,4.5)
			grass.vertex(end,n,gold.lightened(.24),0.,5.)
			grass.vertex(mid+edge,n,gold,1.,4.5)
			for side:float in [-1.,1.]:
				var fine:=start.lerp(mid,.83)+edge*side*.52
				var whisker:=end+edge*side*(2.6+sin(i+k))+Vector3.UP*(.009+.012*sin(k*3.4+side))
				var fringe:=gold.lightened(.14+.09*cos(k+2.*side))
				grass.vertex(fine-edge*.31,n,gold,-1.,4.42)
				grass.vertex(whisker,n,fringe,0.,4.89)
				grass.vertex(fine+edge*.31,n,gold,1.,4.42)
	if not detail: return stems.finish()
	grass.surface.index()
	return grass.surface.commit()

# The same three points terminate one segment and start the next.
# Store the ring centre to bend both rings together in high winds.
static func reed_segment(surface:SurfaceTool,a:Vector3,b:Vector3,r0:float,r1:float,tint:Color)->void:
	surface.set_color(tint)
	for side in 3:
		for corner:int in [0,1,2,1,3,2]:
			var at:=a if corner%2==0 else b
			var radius:=r0 if corner%2==0 else r1
			var angle:=TAU*((side+int(corner>=2))%3)/3.
			surface.set_custom(0,Color(at.x,at.y,at.z,2.))
			surface.add_vertex(at+radius*Vector3(cos(angle),0.,sin(angle)))

# Short young grass at walking distance. Small fans share a root and the
# same trampling sample. Their tips have different reach and wind leverage.
static func young_grass()->ArrayMesh:
	var blade:=preload("res://atlas/meadow_floor.gd").new()
	blade.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	blade.simple=true
	var rng:=RandomNumberGenerator.new()
	rng.seed=61953
	for i in 21:
		var angle:=i*2.39996
		var radius:=sqrt((i+.5)/21.)*.39
		var root:=Vector3(cos(angle)*radius,-.005,sin(angle)*radius)
		blade.surface.set_uv2(Vector2(root.x,root.z))
		var size:=rng.randf_range(.036,.103)
		var green:=Color("#647d38").lerp(Color("#a4a954"),rng.randf())
		if i%6==0:green=green.lerp(Color("#bd9860"),.53)
		for j in 3:
			var direction:=angle+j*2.04+rng.randf_range(-.42,.42)
			var h:=size*rng.randf_range(.63,1.15)
			var lean:=h*(.28+.36*j)
			var offset:=Vector3(cos(direction),0.,sin(direction))*lean
			blade.leaf(root,h,offset,rng.randf_range(.0017,.0038),green,.94-.15*j)
	blade.surface.index()
	return blade.surface.commit()
