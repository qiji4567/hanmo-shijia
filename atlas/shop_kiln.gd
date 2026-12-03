extends RefCounted
## Earthen vault facing local +Z. The mouth, chamber and flue are hollow.

static func prepare(architecture)->void:
	var shell:=SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Each section describes the half-width and rise above the arch spring.
	var sections:=[
		Vector3(.38,.50,-.96),Vector3(.78,.74,-.79),Vector3(.99,.85,-.48),
		Vector3(1.02,.86,-.02),Vector3(.98,.82,.34),Vector3(.78,.70,.74),
		Vector3(.60,.59,1.03)
	]
	for i in range(sections.size()-1):
		for j in 18:
			var lo:=PI*j/18.
			var hi:=PI*(j+1)/18.
			_quad(shell,_arc(sections[i],lo),_arc(sections[i+1],lo),_arc(sections[i+1],hi),_arc(sections[i],hi))
		for side:float in [-1.,1.]:
			var a:=Vector3(side*sections[i].x,.62,sections[i].z)
			var b:=Vector3(side*sections[i+1].x,.62,sections[i+1].z)
			_quad(shell,a-Vector3.UP*.18,b-Vector3.UP*.18,b,a)
	architecture._shapes["kiln_shell"]=_finish(shell)
	var chamber:=SurfaceTool.new()
	chamber.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 16:
		var lo:=PI*j/16.
		var hi:=PI*(j+1)/16.
		var front:=Vector3(.414,.40,1.07)
		var rear:=Vector3(.67,.57,-.64)
		_quad(chamber,_arc(front,hi),_arc(rear,hi),_arc(rear,lo),_arc(front,lo))
		_triangle(chamber,Vector3(0,.55,rear.z),_arc(rear,lo),_arc(rear,hi))
	for side:float in [-1.,1.]:
		_quad(chamber,Vector3(side*.414,.47,1.07),Vector3(side*.67,.47,-.64),Vector3(side*.67,.62,-.64),Vector3(side*.414,.62,1.07))
	architecture._shapes["kiln_chamber"]=_finish(chamber)
	# This wedge forms an individual voussoir, repeated along the arch ring.
	var block:=SurfaceTool.new()
	block.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner:=.42
	var outer:=.604
	var angle:=PI/11.*.485
	var back:=[Vector3(inner*cos(-angle),inner*sin(-angle),-.10),Vector3(outer*cos(-angle),outer*sin(-angle),-.10),Vector3(outer*cos(angle),outer*sin(angle),-.10),Vector3(inner*cos(angle),inner*sin(angle),-.10)]
	var fore:Array=back.map(func(v): return v+Vector3.BACK*.20)
	_quad(block,fore[0],fore[1],fore[2],fore[3])
	_quad(block,back[3],back[2],back[1],back[0])
	for j in 4: _quad(block,back[j],back[(j+1)%4],fore[(j+1)%4],fore[j])
	architecture._shapes["arch_brick"]=_finish(block)
	var flue:=CylinderMesh.new()
	flue.radial_segments=12
	flue.height=1.
	flue.bottom_radius=.53
	flue.top_radius=.47
	flue.cap_top=false
	flue.cap_bottom=false
	architecture._shapes["flue_pipe"]=flue

static func _arc(profile:Vector3,angle:float)->Vector3:
	return Vector3(profile.x*cos(angle),.62+profile.y*sin(angle),profile.z)

static func _quad(tool:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3)->void:
	_triangle(tool,a,b,c)
	_triangle(tool,a,c,d)

static func _triangle(tool:SurfaceTool,a:Vector3,b:Vector3,c:Vector3)->void:
	var normal:=(c-a).cross(b-a).normalized()
	if normal.length_squared()<.1: return
	for p:Vector3 in [a,b,c]:
		tool.set_normal(normal)
		tool.set_uv(Vector2(p.x+p.z*.33,p.y+p.z*.49))
		tool.add_vertex(p)

static func _finish(tool:SurfaceTool)->ArrayMesh:
	tool.index()
	return tool.commit()

static func lay(a,oven:Transform3D)->void:
	# Footing courses leave an uneven mortar seam and a stone ledge at the mouth.
	a._box("fire_dark",oven,Vector3(0,.22,.01),Vector3(1.96,.45,1.98))
	for course in 3:
		for side:float in [-1.,1.]:
			for j in 4:
				a._box("oven_brick" if (course+j)%3 else "fired_clay",oven,
					Vector3(side*.99,.081+course*.148,-.72+j*.48),Vector3(.10,.136,.46))
		for j in 5:
			a._box("fired_clay" if j%3 else "oven_brick",oven,
				Vector3((j-2)*.390,.081+course*.148,1.004),Vector3(.379,.136,.088))
	a._box("fire_dark",oven,Vector3(0,.465,.10),Vector3(2.10,.10,2.12))
	a._part("kiln_coating","kiln_shell",oven,Vector3.ZERO,Vector3.ONE)
	a._part("oven_soot","kiln_chamber",oven,Vector3.ZERO,Vector3.ONE)
	for j in 11:
		var angle:=PI*(j+.5)/11.
		var ring:=oven.translated_local(Vector3(0,.62,1.051)).rotated_local(Vector3.BACK,angle)
		a._part("fired_clay" if j in [1,6,8] else "oven_brick","arch_brick",ring,Vector3(0,0,.008*sin(j*4.3)),Vector3.ONE)
	for side:float in [-1.,1.]:
		a._box("oven_brick",oven,Vector3(side*.508,.551,1.048),Vector3(.185,.143,.22))
	# Charred pieces are well behind the lip. Their cracks glow within the stove.
	for j in 11:
		var at:=Vector3(-.34+.12*(j%6),.56+.032*(j%3),.54-(j/6)*.25+.043*sin(j*2.45))
		a._part("hot_coal","flatbread",oven,at,Vector3(.19,.092,.17))
	var chimney:=oven.translated_local(Vector3(-.32,0,-.56))
	a._box("fired_clay",chimney,Vector3(0,1.37,0),Vector3(.81,.39,.79))
	# Short, socketed earthenware sections form a tapered smoke flue.
	for j in 7:
		var at:=Vector3(.035*sin(j*.9),1.75+j*.59,.033*cos(j*.85))
		var span:=.72-j*.025
		a._part("fire_dark" if j>=5 else "fired_clay","flue_pipe",chimney,at,Vector3(span,.65,span))
		a._part("oven_soot" if j>=5 else "oven_brick","flue_pipe",chimney,at+Vector3.UP*.24,Vector3(span+.08,.112,span+.08))
	a._part("oven_soot","steamer",chimney,Vector3(0,5.61,0),Vector3(.70,.19,.70))
