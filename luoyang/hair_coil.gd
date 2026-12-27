extends RefCounted
## Replace the angular rear locks on the two tied styles only.
## Keep imported side hair, hair cards, face, pins and ear fittings.
const SIDES=64
const ROWS=20

static func point(center:Vector3,r:Vector3,u:float,v:float,twist:float)->Vector3:
	var a=TAU*u
	var t=(v-.5)*PI
	var phase=12.*a+twist*t
	var fold=1.+cos(t)*(.025*sin(phase)+.009*sin(2.*phase))
	return center+r*Vector3(cos(t)*cos(a)*fold,sin(t),cos(t)*sin(a)*fold)

static func bundle(st:SurfaceTool,center:Vector3,r:Vector3,twist:float):
	var start=0
	for j in ROWS+1:
		var v=float(j)/ROWS
		for k in SIDES+1:
			var u=float(k)/SIDES
			var p=point(center,r,u,v,twist)
			var along=point(center,r,u+.0005,v,twist)-point(center,r,u-.0005,v,twist)
			var across=point(center,r,u,v+.0005,twist)-point(center,r,u,v-.0005,twist)
			var normal=across.cross(along).normalized() if j>0 and j<ROWS else Vector3.UP*signf(v-.5)
			var shade=.86+.125*sin(TAU*12.*u+twist*(v-.5)*PI)
			st.set_color(Color("38261e").darkened(1.-shade).srgb_to_linear())
			st.set_normal(normal)
			st.set_uv(Vector2(u+twist*(v-.5)/24.,v))
			st.add_vertex(p)
			if j>0 and k>0:
				for i in [start-SIDES-2,start-SIDES-1,start,start-SIDES-2,start,start-1]:st.add_index(i)
			start+=1

static func rebuild(source:Mesh,high:bool):
	var result=ArrayMesh.new()
	for i in source.get_surface_count():
		var mat=source.surface_get_material(i)
		var a=source.surface_get_arrays(i)
		if mat.resource_name=="Hair":
			var st=SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var base=0
			var indices=a[Mesh.ARRAY_INDEX]
			for k in range(0,indices.size(),3):
				var id=indices[k]
				if a[Mesh.ARRAY_VERTEX][id].z<.012:continue
				for q in 3:
					id=indices[k+q]
					st.set_normal(a[Mesh.ARRAY_NORMAL][id])
					st.set_color(a[Mesh.ARRAY_COLOR][id])
					st.set_uv(a[Mesh.ARRAY_TEX_UV][id])
					st.add_vertex(a[Mesh.ARRAY_VERTEX][id])
					st.add_index(base)
					base+=1
			# Append independent indexed bundles, offsetting their local indices.
			for upper in [false,true]:
				var coil=SurfaceTool.new()
				coil.begin(Mesh.PRIMITIVE_TRIANGLES)
				if upper:
					bundle(coil,Vector3(0.,.237,-.059),Vector3(.069,.058 if high else .051,.059),-5.)
				else:
					bundle(coil,Vector3(0.,.176,-.118),Vector3(.077,.078,.054),4.)
				var shape=coil.commit_to_arrays()
				for j in shape[Mesh.ARRAY_VERTEX].size():
					st.set_normal(shape[Mesh.ARRAY_NORMAL][j])
					st.set_color(shape[Mesh.ARRAY_COLOR][j])
					st.set_uv(shape[Mesh.ARRAY_TEX_UV][j])
					st.add_vertex(shape[Mesh.ARRAY_VERTEX][j])
				for idx in shape[Mesh.ARRAY_INDEX]:st.add_index(base+idx)
				base+=shape[Mesh.ARRAY_VERTEX].size()
			a=st.commit_to_arrays()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		result.surface_set_material(i,mat)
	return result
