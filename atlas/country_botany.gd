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
	if detailed:grass.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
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
		var mid := foot + out*h*0.25 + Vector3.UP*h*0.71
		var tip := foot + out*h*rng.randf_range(0.42,0.76) + Vector3.UP*h
		var v := rng.randf_range(0.55,0.99)
		if detailed:
			grass.surface.set_uv2(Vector2(foot.x,foot.z))
			grass.leaf(foot,h,tip-foot-Vector3.UP*h,width*.83,Color("#556934").lerp(Color("#a7aa61"),v-.45),1.)
			continue
		b.tri(foot-width*edge,mid-edge*width*.68,foot+width*edge,Color(v*.57,v*.57,v*.57))
		b.tri(foot+width*edge,mid-edge*width*.68,mid+edge*width*.68,Color(v*.72,v*.72,v*.72))
		b.tri(mid-edge*width*.68,tip,mid+edge*width*.68,Color(v,v,v))
	if detailed:
		grass.surface.index()
		return grass.surface.commit()
	return b.finish()
