extends RefCounted
## Shared sections for the village figure. A section is (height, half-width, depth, centre Z).
var forms := {}

func _init() -> void:
	forms.head = _loft([
		[.005,.033,.039,-.025],[.025,.062,.061,-.019],[.066,.086,.082,-.008],
		[.105,.099,.093,.001],[.146,.099,.096,.006],[.192,.088,.084,.010],
		[.224,.064,.064,.012],[.240,.004,.007,.012]])
	forms.hair = _loft([
		[.139,.100,.096,.006],[.177,.098,.097,.007],[.207,.085,.087,.009],
		[.231,.060,.067,.013],[.245,.020,.026,.015],[.248,.001,.001,.015]], 0, true)
	forms.cap = _loft([[.158,.103,.102,.006],[.172,.110,.106,.006],[.210,.107,.104,.009],
		[.256,.082,.076,.021],[.272,.058,.051,.024],[.277,.001,.001,.025]])
	forms.cap_band = _loft([[.161,.105,.104,.006],[.182,.111,.108,.007]])
	forms.nose = _loft([[-.029,.009,.008,-.001],[-.023,.019,.012,-.004],
		[-.014,.016,.018,-.010],[.009,.011,.014,-.005],[.040,.009,.007,.003],[.049,.005,.002,.007]])
	forms.torso = _loft([[.704,.134,.089,.005],[.758,.153,.104,.010],[.835,.147,.108,.008],
		[.928,.127,.098,.004],[1.035,.132,.104,.003],[1.145,.158,.113,.001],
		[1.225,.183,.117,-.002],[1.293,.186,.105,.001],[1.322,.158,.096,.003],
		[1.346,.106,.080,.006],[1.367,.064,.058,.002],[1.395,.061,.057,0]])
	var inner_cut := [[.710,.220,.175,.004],[.753,.215,.170,.003],[.840,.200,.169,.003],[.893,.178,.146,0],[.957,.147,.118,0],
		[1.080,.160,.120,0],[1.176,.182,.128,0],[1.267,.193,.120,0],
		[1.312,.182,.113,.002],[1.337,.143,.094,.003],[1.370,.066,.060,0]]
	forms.inner = _loft(inner_cut,.020)
	var outer_cut := [[.627,.242,.174,.003],[.655,.238,.170,.003],[.750,.214,.168,.001],
		[.875,.171,.135,0],[.958,.159,.128,0],[1.027,.159,.129,0],
		[1.121,.180,.140,0],[1.209,.199,.142,0],[1.270,.206,.132,.002],
		[1.306,.193,.120,.004],[1.329,.161,.105,.004],[1.347,.103,.078,.002],[1.366,.065,.060,0]]
	forms.coat = _loft(outer_cut,.031)
	forms.hem = _loft([[.628,.244,.176,.003],[.650,.242,.174,.003]],.031)
	forms.sash = _loft([[.961,.163,.133,0],[.970,.163,.134,0],[1.012,.164,.134,0],
		[1.026,.163,.133,0]],.016)
	forms.thigh = _loft([[-.392,.047,.054,0],[-.340,.058,.066,.001],[-.236,.070,.078,.004],
		[-.105,.074,.088,.004],[.020,.070,.085,.006],[.095,.048,.067,.005]])
	forms.calf = _loft([[-.343,.034,.043,.007],[-.275,.036,.044,.009],[-.180,.049,.061,.018],
		[-.090,.057,.068,.013],[.012,.050,.059,0],[.046,.044,.054,0]])
	forms.trouser_top = _loft([[-.381,.072,.084,.002],[-.332,.076,.086,.003],[-.226,.085,.102,.003],
		[-.117,.096,.117,.004],[.049,.091,.118,.003],[.112,.074,.107,.004]],.035)
	forms.trouser_calf = _loft([[-.304,.041,.050,.007],[-.287,.049,.058,.008],
		[-.245,.059,.066,.011],[-.221,.075,.085,.012],[-.187,.072,.084,.010],[-.122,.069,.081,.008],[-.016,.072,.084,.002],
		[.025,.075,.086,.003]],.035)
	forms.binding = _loft([[-.326,.043,.052,.007],[-.310,.045,.054,.008],[-.284,.048,.057,.009],
		[-.271,.054,.063,.009],[-.265,.048,.058,.009],[-.254,.053,.062,.010],[-.240,.055,.064,.011]])
	forms.foot = _loft([[-.391,.040,.077,-.033],[-.380,.047,.096,-.037],
		[-.355,.047,.097,-.039],[-.334,.041,.069,-.020],[-.309,.035,.045,.003],[-.297,.033,.039,.008]])
	forms.sole = _loft([[-.397,.048,.101,-.042],[-.393,.057,.110,-.043],[-.375,.058,.111,-.043],
		[-.368,.054,.106,-.043]],.017)
	forms.shoe = _loft([[-.374,.057,.109,-.043],[-.359,.056,.109,-.043],[-.344,.051,.092,-.037],
		[-.332,.045,.071,-.017],[-.322,.041,.053,.001]],.026)
	forms.arm = _loft([[-.464,.028,.030,-.022],[-.412,.032,.036,-.019],[-.341,.041,.045,-.012],
		[-.270,.046,.050,-.004],[-.226,.041,.046,.001],[-.144,.051,.055,.003],
		[-.067,.062,.065,.002],[-.012,.063,.071,0],[.025,.048,.061,.002],[.046,.019,.030,.004]])
	forms.hand = _loft([[-.549,.011,.022,-.025],[-.534,.023,.032,-.025],
		[-.501,.030,.038,-.024],[-.471,.028,.036,-.023],[-.454,.027,.030,-.022]])
	forms.wrist_cuff = _loft([[-.465,.051,.057,-.022],[-.446,.051,.057,-.022],[-.397,.054,.059,-.018]],.016)
	forms.inner_sleeve = _loft([[-.465,.051,.057,-.022],[-.446,.051,.057,-.022],
		[-.305,.055,.062,-.008],[-.188,.065,.068,.002],[-.064,.073,.078,.002],
		[-.001,.073,.081,0],[.026,.062,.072,.001],[.048,.037,.046,.001],[.055,.009,.011,.001]],.016)
	forms.sleeve = _loft([[-.424,.070,.075,-.019],[-.394,.073,.076,-.016],
		[-.293,.072,.078,-.008],[-.186,.078,.082,.002],[-.085,.081,.088,.002],
		[-.025,.080,.084,.001],[.015,.065,.071,0],[.049,.037,.046,.001],[.057,.005,.009,.001]],.024)
	forms.cuff = _loft([[-.423,.071,.077,-.019],[-.404,.074,.078,-.017]],.024)
	forms.swaddle = _loft([[.22,.04,.04,0],[.27,.13,.11,0],[.42,.19,.15,.02],
		[.76,.23,.19,.015],[1.12,.235,.177,.006],[1.30,.180,.129,.008],[1.345,.093,.072,.008]],.019)
	# All front trim follows the cut's elliptical sections, including their folds.
	forms.inner_short = _facing(inner_cut,[[.052,1.365,.018],[.066,1.340,.024],[.048,1.298,.024],
		[.026,1.262,.023],[0,1.229,.021]],.005)
	forms.inner_long = _facing(inner_cut,[[-.052,1.365,.018],[-.066,1.340,.026],[-.048,1.298,.028],
		[-.026,1.262,.027],[0,1.229,.027],[.046,1.170,.027],[.091,1.11,.024],[.122,1.059,.019]],.007)
	forms.lapel_short = _facing(outer_cut,[[.052,1.366,.029],[.076,1.344,.035],[.062,1.300,.036],
		[.031,1.245,.036],[.000,1.198,.032]],.005)
	forms.lapel_long = _facing(outer_cut,[[-.052,1.366,.029],[-.076,1.344,.037],[-.062,1.300,.040],
		[-.035,1.251,.041],[.000,1.198,.042],[.045,1.139,.041],[.091,1.078,.038],
		[.131,1.017,.033]],.008)
	forms.inset = _facing(outer_cut,[[0,1.366,.102],[0,1.344,.141],[0,1.300,.116],
		[0,1.250,.059],[0,1.200,.001]],.002)
	forms.flap = _facing(outer_cut,[[.133,.984,.023],[.141,.924,.025],
		[.153,.841,.025],[.173,.745,.025],[.196,.644,.025]],.004)
	forms.sash_end = _facing(outer_cut,[[.119,1.006,.034],[.119,.961,.034],
		[.131,.899,.032],[.148,.839,.031],[.144,.809,.029]],.012)
	forms.shoe_strap = _shoe_laces()

func _shoe_laces() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.,1.]:
		# Braided straps cross over the instep and drop to the edge of the sole.
		var path := [Vector3(-.050*side,-.366,-.114),Vector3(-.031*side,-.344,-.116),
			Vector3(0,-.322,-.079),Vector3(.029*side,-.319,-.042),Vector3(.045*side,-.341,-.018),
			Vector3(.053*side,-.365,-.010)]
		for i in range(path.size()-1):
			for index in [[i,-1],[i+1,-1],[i,1],[i,1],[i+1,-1],[i+1,1]]:
				var v: Vector3 = path[index[0]]
				v.z += index[1]*.009
				s.set_normal(Vector3.UP)
				s.add_vertex(v)
	return s.commit()

func _front(cut: Array, x: float, y: float) -> float:
	for i in range(1,cut.size()):
		var below: Array = cut[i-1]
		var above: Array = cut[i]
		if y > above[0]: continue
		var t := clampf(inverse_lerp(below[0],above[0],y),0,1)
		var rx := lerpf(below[1],above[1],t)
		var rz := lerpf(below[2],above[2],t)
		var off := lerpf(below[3],above[3],t)
		var a := -acos(clampf(x/rx,-1,1))
		var fold := 1.+.031*(cos(7.*a)+.26*sin(11.*a))
		return off-rz*sqrt(maxf(0.,fold*fold-x*x/(rx*rx)))
	return 0.

func _facing(cut: Array, rows: Array, lift: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lines := []
	var samples := [rows[0]]
	for i in range(1,rows.size()):
		var previous: Array = rows[i-1]
		var next: Array = rows[i]
		var count := maxi(1,ceili(absf(previous[1]-next[1])/.008))
		for step in range(1,count+1):
			var k := float(step)/count
			samples.append([lerpf(previous[0],next[0],k),lerpf(previous[1],next[1],k),lerpf(previous[2],next[2],k)])
	for row in samples:
		var points := []
		for portion in [-.5,-.25,.0,.25,.5]:
			var x: float = row[0]+row[2]*portion
			var z := _front(cut,x,row[1])
			points.append(Vector3(x,row[1],z-lift))
		lines.append(points)
	for i in range(lines.size()-1):
		for j in 4:
			for a in [[i,j],[i+1,j],[i,j+1],[i,j+1],[i+1,j],[i+1,j+1]]:
				var point: Vector3 = lines[a[0]][a[1]]
				tool.set_normal(Vector3(point.x*5,.18,-1).normalized())
				tool.add_vertex(point)
	return tool.commit()

func _point(row: Array, angle: float, folds: float, hairline: float) -> Vector3:
	var ripple := 1. + folds * (cos(7. * angle) + .26 * sin(11. * angle))
	return Vector3(row[1]*cos(angle)*ripple, row[0] - hairline*sin(angle), row[3]+row[2]*sin(angle)*ripple)

func _loft(rows: Array, folds: float = 0., hair: bool = false) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	const SEGMENTS := 24
	for r in rows.size():
		var fringe := (.043 if r == 0 else .019 if r == 1 else .0) if hair else 0.
		for i in SEGMENTS:
			var angle := TAU*i/SEGMENTS
			var p := _point(rows[r],angle,folds,fringe)
			var tangent := _point(rows[r],angle+.004,folds,fringe)-_point(rows[r],angle-.004,folds,fringe)
			var slope := _point(rows[mini(r+1,rows.size()-1)],angle,folds,fringe)-_point(rows[maxi(0,r-1)],angle,folds,fringe)
			verts.append(p)
			normals.append(slope.cross(tangent).normalized())
			if r < rows.size()-1:
				var j := r * SEGMENTS + i
				var k := r * SEGMENTS + (i+1)%SEGMENTS
				indices.append_array(PackedInt32Array([j,k,j+SEGMENTS,k,k+SEGMENTS,j+SEGMENTS]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

