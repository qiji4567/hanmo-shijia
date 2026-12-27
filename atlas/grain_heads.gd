extends RefCounted
## High detail lives on the same field coordinates as the cheap distant stand.
## UV2 material slots 7/8/9 remain leaves, grain and stalk after reaping.
const RANGE=17.

static func plant(b,p:Vector3,h:float,side:Vector3,tint:Color,rice:bool):
	var across=Vector3(-side.z,0.,side.x)
	var top=p+Vector3.UP*h+side*.055
	# Two narrow crossed strips keep stems visible from either side.
	for axis in [side,across]:
		b.quad(p-axis*.007,p+axis*.007,top+axis*.003,top-axis*.003,tint,9.)
	for i in (5 if rice else 4):
		var direction=side.rotated(Vector3.UP,i*(2.22 if rice else 2.91))
		var width=direction.cross(Vector3.UP)*(.008 if rice else .014)
		var base=p.lerp(top,.095+i*.135)
		var mid=base+direction*.105+Vector3.UP*h*.193
		var bend=mid+direction*.11+Vector3.UP*(.073 if rice else .031)
		var tip=bend+direction*.108-Vector3.UP*(.037 if rice else .128)
		b.tri(base,mid-width,mid+width,tint,7.)
		b.quad(mid-width,bend-width*.68,bend+width*.68,mid+width,tint,7.)
		b.tri(bend-width*.68,tip,bend+width*.68,tint,7.)
	if rice:
		for j in 4:
			var root=top-Vector3.UP*.031*j
			var branch=side.rotated(Vector3.UP,(j-1.5)*.61)
			var nod=root+branch*(.081+.012*j)+Vector3.UP*.016
			var tail=nod+branch*.054-Vector3.UP*(.093+.013*j)
			b.tri(root,nod+across*.004,nod-across*.004,tint,8.)
			for k in 5:
				var at=nod.lerp(tail,k*.2)
				var end=nod.lerp(tail,(k+1)*.2)
				var bulge=at.lerp(end,.53)+across*(.009 if k%2 else -.009)
				b.tri(at,bulge,end,tint,8.)
				b.tri(at,bulge+branch*.006,end,tint.lightened(.16),8.)
		return
	var last=[]
	for j in 8:
		var u=j/7.
		var at=top+side*(.119*u*(2.-u))-Vector3.UP*(.212*u*u-.02*u)
		var normal=(side*(.424*u-.02)+Vector3.UP*(.238*(1.-u))).normalized()
		var radius=.0035+.015*pow(sin(PI*u) if j<7 else 0.,.53)
		var line=[at+across*radius,at+normal*radius,at-across*radius,at-normal*radius]
		if j>0:
			for k in 4:
				var n=(k+1)%4
				var color=tint.darkened(.084*(j%2)+.066*k)
				b.quad(last[k],line[k],line[n],last[n],color,8.)
			var s=1. if j%2 else -1.
			var barb=at+across*s*radius
			b.tri(barb+normal*.004,barb+across*s*.014-Vector3.UP*.027,barb-normal*.004,tint,8.)
		last=line

static func install(far:MultiMeshInstance3D,mesh:Mesh):
	var near=far.get_node_or_null("EarDetail")
	if near==null:
		near=MultiMeshInstance3D.new()
		near.name="EarDetail"
		# Allocate the instance layout before copying. The headless renderer
		# may expose an empty packed buffer for a valid stand.
		var source:MultiMesh=far.multimesh
		var detail:=MultiMesh.new()
		detail.transform_format=source.transform_format
		detail.use_colors=source.use_colors
		detail.use_custom_data=source.use_custom_data
		detail.instance_count=source.instance_count
		var points:PackedVector3Array=far.get_meta("grain_origins",PackedVector3Array())
		var transforms:=source.buffer
		if not transforms.is_empty():
			detail.buffer=transforms
		else:
			for i in source.instance_count:
				detail.set_instance_transform(i,Transform3D(Basis.IDENTITY,points[i]) if i<points.size() else source.get_instance_transform(i))
		near.multimesh=detail
		near.material_override=far.material_override
		near.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Identical boxes give both draw calls the same distance threshold.
		var bounds=mesh.get_aabb().grow(.32)
		var extent=source.get_aabb().grow(.32)
		for i in points.size():
			var block=Transform3D(Basis.IDENTITY,points[i])*bounds
			extent=block if i==0 else extent.merge(block)
		far.custom_aabb=extent
		near.custom_aabb=extent
		far.visibility_range_begin=RANGE
		near.visibility_range_end=RANGE
		far.add_child(near)
	near.multimesh.mesh=mesh
