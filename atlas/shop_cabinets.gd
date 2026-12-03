extends RefCounted
## Fitted storage bays. The timber rails, the stocked bays and the recesses
## between vessels have separate depths and receive light in the game world.
const CABINET_ART = preload("res://atlas/surfaces/han_shop_cabinets.png")
const WIDTH := 3.04
const HEIGHT := 2.03
const RELIEF := .28
const COLUMNS := 100
const ROWS := 68
const SITE_BAYS := {"food":0,"tea":1,"market":1,"workshop":2,"office":3,"school":3,"guesthouse":3}
# Each row gives the silhouette bounds of the objects on one shelf, following
# the four photographed bays in the atlas. Bounds are in the bay's local UVs.
const STOCK := [
	[[.054,.07,.285,.319],[.282,.16,.443,.32],[.452,.19,.653,.32],[.647,.046,.954,.32],
	 [.059,.377,.226,.605],[.225,.409,.365,.607],[.351,.482,.74,.608],[.741,.35,.941,.609],
	 [.033,.675,.276,.952],[.271,.692,.482,.955],[.485,.662,.699,.952],[.699,.658,.951,.953]],
	[[.043,.178,.137,.284],[.134,.17,.235,.282],[.242,.178,.337,.284],[.34,.187,.449,.284],[.452,.17,.548,.284],[.552,.101,.647,.28],[.657,.139,.967,.284],
	 [.048,.365,.168,.608],[.173,.369,.29,.608],[.292,.398,.411,.609],[.415,.389,.567,.61],[.568,.359,.746,.61],[.742,.386,.946,.61],
	 [.035,.722,.238,.949],[.236,.721,.424,.949],[.428,.714,.551,.949],[.559,.750,.744,.949],[.748,.646,.947,.949]],
	[[.042,.125,.176,.282],[.172,.119,.271,.282],[.271,.146,.402,.282],[.415,.102,.546,.283],[.547,.133,.699,.281],[.716,.068,.778,.281],[.776,.14,.89,.28],
	 [.037,.373,.202,.611],[.207,.366,.386,.612],[.393,.418,.485,.611],[.501,.402,.592,.611],[.606,.359,.726,.612],[.737,.424,.938,.611],
	 [.036,.669,.275,.949],[.274,.752,.417,.949],[.417,.698,.552,.949],[.555,.733,.775,.95],[.779,.701,.952,.95]],
	[[.042,.206,.185,.286],[.193,.154,.422,.286],[.427,.185,.522,.284],[.55,.14,.748,.286],[.756,.159,.951,.286],
	 [.046,.355,.195,.618],[.207,.387,.322,.617],[.327,.422,.483,.615],[.492,.407,.679,.615],[.687,.345,.956,.616],
	 [.046,.703,.214,.946],[.222,.655,.411,.948],[.427,.693,.648,.948],[.678,.702,.951,.946]]
]

static func _depth(bay:int,u:float,v:float)->float:
	var edge:=minf(minf(u,1.-u),minf(v,1.-v))
	var depth:=RELIEF*(1.-smoothstep(.019,.038,edge))
	var upper:float=[.328,.294,.296,.291][bay]
	var lower:float=[.622,.624,.627,.627][bay]
	for plank:float in [upper,lower]:
		depth=maxf(depth,RELIEF*.96*(1.-smoothstep(.012,.025,absf(v-plank))))
	for bounds:Array in STOCK[bay]:
		if u<bounds[0] or v<bounds[1] or u>bounds[2] or v>bounds[3]: continue
		var x:=absf(2.*(u-bounds[0])/(bounds[2]-bounds[0])-1.)
		var y:float=(v-bounds[1])/(bounds[3]-bounds[1])
		var profile:=sqrt(maxf(0.,1.-x*x))*smoothstep(0.,.22,y)*(1.-smoothstep(.91,1.,y))
		depth=maxf(depth,profile*RELIEF*.93)
	return depth

static func _front(bay:int,material:StandardMaterial3D)->ArrayMesh:
	var vertices:=PackedVector3Array()
	var uvs:=PackedVector2Array()
	var indices:=PackedInt32Array()
	for row in ROWS+1:
		for column in COLUMNS+1:
			var u:=float(column)/COLUMNS
			var v:=float(row)/ROWS
			vertices.append(Vector3((u-.5)*WIDTH,(1.-v)*HEIGHT,_depth(bay,u,v)))
			var cell:=Vector2(bay%2,floori(bay/2.))
			uvs.append((cell+Vector2(.001+u*.998,.001+v*.998))*.5)
			if column==COLUMNS or row==ROWS: continue
			var top:=row*(COLUMNS+1)+column
			var bottom:=top+COLUMNS+1
			indices.append_array(PackedInt32Array([top,top+1,bottom,top+1,bottom+1,bottom]))
	var normals:=PackedVector3Array()
	for row in ROWS+1:
		for column in COLUMNS+1:
			var i:=row*(COLUMNS+1)+column
			var dx:=vertices[i+int(column<COLUMNS)]-vertices[i-int(column>0)]
			var dy:=vertices[i-(COLUMNS+1)*int(row>0)]-vertices[i+(COLUMNS+1)*int(row<ROWS)]
			normals.append(dx.cross(dy).normalized())
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,material)
	return mesh

static func furnish(parent:Node3D,land,sites:Array)->void:
	var material:=StandardMaterial3D.new()
	material.albedo_texture=CABINET_ART
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.roughness=.86
	material.metallic_specular=.26
	var wood:=StandardMaterial3D.new()
	wood.albedo_color=Color("#64462e")
	wood.albedo_texture=preload("res://atlas/surfaces/brown_planks_03.jpg")
	wood.roughness=.87
	var timber:=BoxMesh.new()
	timber.material=wood
	var fronts:Dictionary={}
	for site:Dictionary in sites:
		if not SITE_BAYS.has(site.id): continue
		var bay:int=SITE_BAYS[site.id]
		if not fronts.has(bay): fronts[bay]=_front(bay,material)
		var center:Vector2=site.building
		var base:=Transform3D(Basis(Vector3.UP,site.angle),Vector3(center.x,land.height_at(center.x,center.y),center.y))
		# Clear the clerks' formal wall hanging and the tea maker's left shelves.
		var offset_x:float=site.size.x*(.26 if site.id in ["food","tea","office","school","guesthouse"] else -.17)
		var cabinet:=MeshInstance3D.new()
		cabinet.mesh=fronts[bay]
		cabinet.transform=base.translated_local(Vector3(offset_x,.11,-site.size.y*.5+.33))
		cabinet.visibility_range_end=85.
		parent.add_child(cabinet)
		for side:float in [-1.,1.]:
			_add_timber(cabinet,timber,Vector3(side*(WIDTH+.047)*.5,HEIGHT*.5,RELIEF*.47),Vector3(.055,HEIGHT+.065,RELIEF*1.14))
		_add_timber(cabinet,timber,Vector3(0.,HEIGHT+.023,RELIEF*.47),Vector3(WIDTH+.12,.052,RELIEF*1.18))
		_add_timber(cabinet,timber,Vector3(0.,-.052,RELIEF*.48),Vector3(WIDTH,.105,RELIEF*1.06))

static func _add_timber(parent:Node3D,timber:BoxMesh,offset:Vector3,dimensions:Vector3)->void:
	var piece:=MeshInstance3D.new()
	piece.mesh=timber
	piece.position=offset
	piece.scale=dimensions
	piece.visibility_range_end=85.
	parent.add_child(piece)
