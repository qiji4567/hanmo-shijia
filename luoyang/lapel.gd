extends RefCounted
## Continue both embroidered plackets up and around the nape. Cross-sections
## run from the pale lining to the outside piping, in ribcage bind space.
const SECTIONS=[
	[Vector3(.035,1.451,.0864),Vector3(.078,1.451,.0314)],
	[Vector3(.042,1.464,.075),Vector3(.0855,1.449,.018)],
	[Vector3(.051,1.475,.052),Vector3(.088,1.448,-.003)],
	[Vector3(.059,1.481,.025),Vector3(.084,1.448,-.023)],
	[Vector3(.062,1.484,0.),Vector3(.076,1.448,-.043)],
	[Vector3(.059,1.485,-.029),Vector3(.062,1.449,-.063)],
	[Vector3(.047,1.486,-.051),Vector3(.044,1.449,-.077)],
	[Vector3(.026,1.486,-.064),Vector3(.023,1.449,-.084)],
	[Vector3(0.,1.486,-.068),Vector3(0.,1.449,-.086)]
]
const EDGE=[-.12,-.088,-.033,0.,.06,.124,.16,.46,.74,.9,.93,.98,1.,1.06]
const RIDGE=[-.008,.001,.003,.0034,.004,.003,.003,.005,.004,.002,.003,.003,.001,-.008]
static func extend(a:Array):
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var tangents:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
	var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
	var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var dye=Color.BLACK
	for i in v.size():
		if v[i].distance_squared_to(Vector3(.045,1.451,.0808))<.0000001:
			dye=colors[i]
			break
	var lining=Color("ead4ad").srgb_to_linear()
	var braid=Color("c79855").srgb_to_linear()
	var shades=[lining.darkened(.67),lining.darkened(.32),lining,lining,braid,braid,dye,dye.lightened(.014),dye,dye,braid,braid,dye,dye.darkened(.55)]
	var width=EDGE.size()
	for side in [-1,1]:
		for row in SECTIONS.size():
			var section=SECTIONS[row]
			var middle=section[0].lerp(section[1],.5)
			var outward=Vector3(middle.x,.045,middle.z).normalized()
			for k in width:
				var point=section[0].lerp(section[1],EDGE[k])
				if row==0:
					point.z=lerpf(.0864,.0314,EDGE[k])+.009*sin(PI*EDGE[k])+.013
					if side<0:point.z-=.008
				point+=outward*RIDGE[k]
				point.x*=side
				var normal=Vector3(outward.x*side,outward.y,outward.z)
				if k==0:normal=Vector3(-normal.x,normal.y,-normal.z)
				var tangent=normal.cross(Vector3.UP).normalized()
				var end=v.size()
				v.append(point)
				n.append(normal)
				tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,1.]))
				colors.append(shades[k])
				uv.append(Vector2(EDGE[k]*.17,.24+row*.058))
				if k>0 and row>0:
					var idx=PackedInt32Array([end-width-1,end-1,end,end-width-1,end,end-width])
					if side<0:idx.reverse()
					indices.append_array(idx)
	a[Mesh.ARRAY_VERTEX]=v
	a[Mesh.ARRAY_NORMAL]=n
	a[Mesh.ARRAY_TANGENT]=tangents
	a[Mesh.ARRAY_COLOR]=colors
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_INDEX]=indices
