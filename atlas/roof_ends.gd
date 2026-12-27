extends RefCounted
## One shared mesh, batched by neighbourhood so invisible blocks are culled.
const WIDTH=.26
const BLOCK=16.
static var tile:ArrayMesh
var batches={}
var count=0

static func point(st:SurfaceTool,p:Vector3,n:Vector3,uv:Vector2):
	st.set_normal(n)
	st.set_uv(uv)
	st.add_vertex(p)

static func shape():
	if tile:return tile
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center=Vector3(0.,.004,.178)
	for k in 16:
		var a=k*TAU/16.
		var b=(k+1)*TAU/16.
		var u=Vector3(cos(a),sin(a),0.)
		var v=Vector3(cos(b),sin(b),0.)
		var p=center+u*.078
		var q=center+v*.078
		var x=Vector2(u.x,u.y)*.5+Vector2.ONE*.5
		var y=Vector2(v.x,v.y)*.5+Vector2.ONE*.5
		point(st,center,Vector3.BACK,Vector2(.5,.5))
		point(st,q,Vector3.BACK,y)
		point(st,p,Vector3.BACK,x)
		# Lower half is just the terracotta disc. Upper half runs up the roof.
		var rise=Vector3.FORWARD*(.51 if k<8 else .042)
		var uv=Vector2(2.,0.)
		var uv2=Vector2(2.06,0.)
		point(st,p,u,uv)
		point(st,q,v,uv2)
		point(st,p+rise,u,uv+Vector2.DOWN*.51)
		point(st,q,v,uv2)
		point(st,q+rise,v,uv2+Vector2.DOWN*.51)
		point(st,p+rise,u,uv+Vector2.DOWN*.51)
	# A shallow concave pan runs under the raised cover, ending short
	# of the medallion. Adjacent tile pans overlap along their edges.
	for i in 6:
		var x=-.141+i*.047
		var a=Vector3(x,.019-.041*sin(absf(x)*11.),.131)
		var b=Vector3(x+.047,.019-.041*sin(absf(x+.047)*11.),.131)
		var back=Vector3.FORWARD*.5
		var normal=(b-a).cross(back).normalized()
		point(st,a,normal,Vector2(2.,0.))
		point(st,a+back,normal,Vector2(2.,.5))
		point(st,b,normal,Vector2(2.04,0.))
		point(st,b,normal,Vector2(2.04,0.))
		point(st,a+back,normal,Vector2(2.,.5))
		point(st,b+back,normal,Vector2(2.04,.5))
	st.index()
	tile=st.commit()
	return tile

func strip(a:Vector3,b:Vector3,outward:Vector3,slope:float):
	var row=b-a
	var size=roundi(row.length()/WIDTH)
	if size<1:return
	var tangent=(row*signf(row.cross(Vector3.UP).dot(outward))).normalized()
	var z=(outward-Vector3.UP*slope).normalized()
	var normal=z.cross(tangent).normalized()
	var basis=Basis(tangent,normal,tangent.cross(normal))
	var block=Vector2i(floori(a.x/BLOCK),floori(a.z/BLOCK))
	if not batches.has(block):batches[block]=[]
	for k in size:
		batches[block].append(Transform3D(basis,a+row*((k+.5)/size)+normal*.023))
	count+=size

func finish(parent:Node,material:Material):
	var root=Node3D.new()
	root.name="RoofEnds"
	parent.add_child(root)
	for key in batches:
		var tiles=batches[key]
		var group=MultiMeshInstance3D.new()
		var mesh=MultiMesh.new()
		mesh.transform_format=MultiMesh.TRANSFORM_3D
		mesh.mesh=shape()
		mesh.instance_count=tiles.size()
		for i in tiles.size():mesh.set_instance_transform(i,tiles[i])
		group.multimesh=mesh
		group.material_override=material
		group.visibility_range_end=31.
		group.visibility_range_end_margin=3.
		root.add_child(group)
	root.set_meta("tile_count",count)
	batches.clear()
