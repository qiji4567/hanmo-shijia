extends RefCounted
## Turn the imported border back into the sleeve. Each loop inherits the
## actual bias-cut profile of the garment, including the split UV seam.
const DEPTH=[.0013,.0017,.0012,-.0015,-.006,-.017,-.028,-.041,-.055]
const WIDTH=[.994,.972,.948,.925,.871,.794,.732,.671,.598]
const SHADE=[.77,.9,.83,.5,.35,.29,.21,.12,.07]
static func extend(a:Array):
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var t:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
	var color:PackedColorArray=a[Mesh.ARRAY_COLOR]
	var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var rim=[]
	for k in v.size():
		if v[k].y<-.264:rim.append(k)
	if rim.is_empty():return
	rim.sort_custom(func(left,right):return uv[left].x<uv[right].x)
	var previous=rim
	var linen=Color("dbc499").srgb_to_linear()
	for row in DEPTH.size():
		var next=[]
		for j in rim.size():
			var k=rim[j]
			var p=v[k]
			var band=Vector3(p.x,0.,p.z-.008)
			var d=DEPTH[row]
			var inner=p+Vector3.DOWN*d+band*(WIDTH[row]-1.)
			var angle=PI*clampf((row+.44)/3.68,0.,1.)
			var normal=band.normalized()*cos(angle)+Vector3.DOWN*sin(angle)
			var tangent=Vector3(normal.z,0.,-normal.x).normalized()
			var shade=color[k] if row<2 else linen
			var tip=v.size()
			v.append(inner)
			n.append(normal)
			t.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,1.]))
			color.append(shade.darkened(1.-SHADE[row]))
			uv.append(uv[k]+Vector2(0.,absf(d)*2.+minf(.016,.003*row)))
			next.append(tip)
			if j>0:
				indices.append_array(PackedInt32Array([previous[j-1],previous[j],tip,previous[j-1],tip,next[j-1]]))
		previous=next
	a[Mesh.ARRAY_VERTEX]=v
	a[Mesh.ARRAY_NORMAL]=n
	a[Mesh.ARRAY_TANGENT]=t
	a[Mesh.ARRAY_COLOR]=color
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_INDEX]=indices
