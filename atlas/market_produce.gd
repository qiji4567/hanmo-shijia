extends RefCounted
## Five baskets on the existing fruit stall. The vendor's sample shares
## the first basket's shape and colours. Stock and prices live elsewhere.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const PAIRS=[
	["932d18","e8772c"],["b27c24","e9bc49"],["79852f","c3be56"],
	["611e31","b44338"],["963d16","e19025"]]
static var batches:Dictionary={}
static var finish:StandardMaterial3D

static func skin()->StandardMaterial3D:
	if finish==null:
		finish=StandardMaterial3D.new()
		finish.vertex_color_use_as_albedo=true
		finish.vertex_color_is_srgb=true
		finish.cull_mode=BaseMaterial3D.CULL_DISABLED
		finish.roughness=.39
	return finish

static func fruit(b,at:Vector3,kind:int,angle:float,r:float,leaf:bool):
	var face=Vector3(cos(angle),0,sin(angle))
	var axis=(Vector3.UP+.31*face).normalized()
	var side=face.cross(axis)
	var forward=axis.cross(side)
	var high:float=[.86,1.,1.19,1.03,.92][kind]
	var tint=Color(PAIRS[kind][0]).lerp(Color(PAIRS[kind][1]),.43+.34*cos(angle*4.2))
	var profile=[Vector2(0,-.91),Vector2(.57,-.83),Vector2(.91,-.48),Vector2(1,.04),Vector2(.94,.49),Vector2(.68,.83),Vector2(.34,.954),Vector2(0,.78)]
	var ring=[]
	var colors=[]
	var st:SurfaceTool=b.surface
	var sides=16
	st.set_smooth_group(0)
	for j in profile.size():
		var p:Vector2=profile[j]
		var width=p.x*(1.-.28*p.y if kind==2 else 1.)
		var level=[]
		var next_colors=[]
		for i in sides:
			var a=i*TAU/sides
			var radial=forward*cos(a)+side*sin(a)
			level.append(at+r*(radial*width*(1.+.031*cos(5.*a))+axis*high*p.y))
			var shade=.42*(1.-smoothstep(-.98,.68,p.y))+.29*float(j==7)
			var blush=.08*sin(a+angle)*width+.028*sin(a*3.+j)*width
			next_colors.append(tint.darkened(shade+blush))
		if j>0:
			for i in sides:
				var k=(i+1)%sides
				if j>1:
					st.set_color(colors[i])
					st.add_vertex(ring[i])
					st.set_color(colors[k])
					st.add_vertex(ring[k])
					st.set_color(next_colors[i])
					st.add_vertex(level[i])
				if j<7:
					st.set_color(next_colors[i])
					st.add_vertex(level[i])
					st.set_color(colors[k])
					st.add_vertex(ring[k])
					st.set_color(next_colors[k])
					st.add_vertex(level[k])
		ring=level
		colors=next_colors
	var base=at+axis*r*high*.74
	var tip=base+axis*.027+forward*.009
	b.tube(base,tip,.0036,.0023,Color("54341d"),5)
	if leaf:
		var a=tip-axis*.005
		var mid=a+.043*forward+.015*axis
		var end=a+.096*forward-.017*axis
		for s in [-1.,1.]:
			var edge=mid+side*.021*s-axis*.011
			var green=Color("627635") if s>0. else Color("465d23")
			b.tri(a,edge,mid,green)
			b.tri(mid,edge,end,green)

static func batch(style:int)->ArrayMesh:
	var b=Builder.new()
	var rng=RandomNumberGenerator.new()
	rng.seed=556+style
	for i in 5:
		var kind=0 if i==0 else 1+(i-1+style)%4
		var center=Vector3((i-2)*.67,0.,0.)
		for row in [[11,.218,1.073],[5,.099,1.074],[7,.144,1.17],[1,0.,1.17],[3,.068,1.26]]:
			var phase=rng.randf_range(0.,TAU)
			for n in row[0]:
				var a=phase+n*TAU/row[0]
				var pos=center+Vector3(row[1]*cos(a),row[2]+rng.randf_range(-.005,.005),row[1]*sin(a))
				fruit(b,pos,kind,rng.randf_range(0.,TAU),rng.randf_range(.058,.065),row[2]>1.1 and n%3==0)
	return b.finish()

static func dress(counter:MeshInstance3D,style:int):
	var original=counter.mesh
	var slot=-1
	for i in original.get_surface_count():
		if original.surface_get_material(i).resource_name=="pot":slot=i
	if slot<0:return
	if not batches.has(style):
		var detailed=ArrayMesh.new()
		var produce=batch(style)
		for i in original.get_surface_count():
			var data=produce.surface_get_arrays(0) if i==slot else original.surface_get_arrays(i)
			detailed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		# Identical bounds keep the two LOD switches synchronized.
		detailed.custom_aabb=original.get_aabb()
		batches[style]=detailed
	var close=MeshInstance3D.new()
	close.name="OrchardStall"
	close.mesh=batches[style]
	close.transform=counter.transform
	for i in original.get_surface_count():
		close.set_surface_override_material(i,skin() if i==slot else counter.get_surface_override_material(i))
	counter.visibility_range_begin=12.
	close.visibility_range_end=12.
	counter.get_parent().add_child(close,true)
