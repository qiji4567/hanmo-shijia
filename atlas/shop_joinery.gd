extends RefCounted
## Interior finish follows the shell's actual planes. Each shop uses one mesh
## for its limewash panels, plinths, posts, door leaves and shutter frames.
enum Finish {PLASTER, DOOR, SHUTTER, ELM}
const Shutter=preload("res://atlas/guest_shutter.gd")
const ART = preload("res://atlas/surfaces/han_shop_joinery.png")
const FLOOR_HEIGHT=.047
const UV_CORNERS := [Vector2(0,1),Vector2(1,1),Vector2(0,0),Vector2(1,0)]
var surface:SurfaceTool

func _quad(frame:Transform3D,w:float,h:float,finish:Finish,uv_box:=Rect2(0,0,1,1),flip:=false)->void:
	var cell:=Vector2(int(finish)%2,floori(float(finish)/2.))
	for i:int in [0,2,1,1,2,3]:
		var corner:Vector2=UV_CORNERS[i]
		var point:=Vector3((corner.x-.5)*w,(.5-corner.y)*h,0.)
		var uv:=Vector2(1.-corner.x,corner.y) if flip else corner
		uv=uv_box.position+uv*uv_box.size
		surface.set_normal(frame.basis.z)
		surface.set_uv((cell+Vector2(.003,.003)+uv*.994)*.5)
		surface.add_vertex(frame*point)

func _rail(frame:Transform3D,length_m:float,width:float,depth:float,variation:float)->void:
	# Front and returns use the same section of the timber, with grain along its length.
	var strip:=Rect2(.03,variation,.94,clampf(width/length_m,.055,.65))
	_quad(frame.translated_local(Vector3.BACK*depth*.5),length_m,width,Finish.ELM,strip)
	for side:float in [-1.,1.]:
		var edge:=frame.translated_local(Vector3.UP*side*width*.5).rotated_local(Vector3.RIGHT,-side*PI*.5)
		_quad(edge,length_m,depth,Finish.ELM,strip)
		var end:=frame.translated_local(Vector3.RIGHT*side*length_m*.5).rotated_local(Vector3.UP,side*PI*.5)
		_quad(end,depth,width,Finish.ELM,Rect2(.53,.31,.12,.15))

func _wall(frame:Transform3D,width:float,height:float,bays:int)->void:
	var span:=width/bays
	for i in bays:
		var center:float=(i+.5)*span-width*.5
		_quad(frame.translated_local(Vector3(center,height*.5,0.)),span,height,Finish.PLASTER,Rect2(.02 if i%2 else .09,.018,.88,.978),bool(i%2))
	for i in range(1,bays):
		var post:=frame.translated_local(Vector3(i*span-width*.5,height*.5,.044)).rotated_local(Vector3.BACK,PI*.5)
		_rail(post,height,.138,.104,.18+(i%3)*.12)
	_rail(frame.translated_local(Vector3(0,height-.12,.066)),width,.20,.121,.24)

func _door(frame:Transform3D)->void:
	const DOOR_WIDTH:=1.49
	const DOOR_HEIGHT:=2.06
	for side:int in 2:
		var leaf:=frame.translated_local(Vector3((side-.5)*DOOR_WIDTH*.5,DOOR_HEIGHT*.5,.029))
		_quad(leaf,DOOR_WIDTH*.5-.012,DOOR_HEIGHT,Finish.DOOR,Rect2(side*.5,0.,.5,1.))
	for side:float in [-1.,1.]:
		var jamb:=frame.translated_local(Vector3(side*(DOOR_WIDTH+.12)*.5,DOOR_HEIGHT*.5,.055)).rotated_local(Vector3.BACK,PI*.5)
		_rail(jamb,DOOR_HEIGHT,.12,.115,.42)
	_rail(frame.translated_local(Vector3(0.,DOOR_HEIGHT+.083,.06)),DOOR_WIDTH+.44,.168,.14,.14)
	_rail(frame.translated_local(Vector3(0.,.047,.072)),DOOR_WIDTH+.18,.09,.174,.34)

func _window(frame:Transform3D)->void:
	const W:=1.64
	const H:=1.09
	_quad(frame,W,H,Finish.SHUTTER)
	for side:float in [-1.,1.]:
		_rail(frame.translated_local(Vector3(0,side*H*.50,.03)),W+.12,.066,.10,.17)
	for i in range(1,9):
		var x:=(-.5+i/9.)*W
		_rail(frame.translated_local(Vector3(x,0,.024)).rotated_local(Vector3.BACK,PI*.5),H-.108,.023,.037,.57)
	for i in range(1,4):
		_rail(frame.translated_local(Vector3(0,(-.5+i/4.)*H,.032)),W-.105,.025,.039,.41)

func _ceiling(w:float,d:float,height:float)->void:
	# Rows of exposed roof boards taper with the hipped roof. Their underside
	# faces the shop. Heavier crossbeams sit under the boards at the two eaves.
	var half:=d*.5
	var rows:=ceili(half/.22)
	var rise:=1.16
	var pitch:=atan2(rise,half)
	for side:float in [-1.,1.]:
		for i in rows:
			var t:float=(i+.5)/rows
			var frame:=Transform3D(Basis(Vector3.RIGHT,PI*.5+side*pitch),Vector3(0.,height+.037+rise*t,side*half*(1.-t)))
			var length_m:=w-d*.69*t
			var plank_width:=Vector2(half,rise).length()/rows-.007
			_quad(frame,length_m,plank_width,Finish.ELM,Rect2(.02+posmod(i,4)*.043,.045+posmod(i,7)*.101,.78,.11),bool(i%2))
		for weight:float in [.08,.55,.95]:
			var frame:=Transform3D(Basis.IDENTITY,Vector3(0.,height-.07+rise*weight,side*half*(1.-weight)))
			_rail(frame,w-d*.69*weight,.14,.17,.26)
		# Close both hipped ends up to their meeting line with the long slopes.
		var reach:=d*.345
		var slope:=atan2(rise,reach)
		for i in rows:
			var t:float=(i+.5)/rows
			var basis:=Basis(Vector3.UP,side*.5*PI)*Basis(Vector3.RIGHT,.5*PI+slope)
			var center:=Vector3(side*(w*.5-reach*t),height+rise*t+.037,0.)
			var length_m:=d*(1.-t)+.02
			_quad(Transform3D(basis,center),length_m,Vector2(reach,rise).length()/rows+.004,Finish.ELM,Rect2(.20,.075+posmod(i,7)*.10,.56,.08),bool(i%2))

func furnish(parent:Node3D,land,sites:Array)->void:
	var material:=StandardMaterial3D.new()
	material.albedo_texture=ART
	material.roughness=.87
	material.metallic_specular=.24
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for site:Dictionary in sites:
		var w:float=site.size.x
		var d:float=site.size.y
		var formal:bool=site.id in ["office","school","guard"]
		var height:=5.15 if site.id=="guesthouse" else (3.85 if formal else 3.)
		var rear:=Transform3D(Basis.IDENTITY,Vector3(0.,0.,-d*.5+.273))
		surface=SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_wall(rear,w-.46,height,4)
		_ceiling(w,d,height)
		for side:float in [-1.,1.]:
			var flank:=Transform3D(Basis(Vector3.UP,-side*PI*.5),Vector3(side*(w*.5-.231),0.,-.45))
			if site.id=="guesthouse":
				for panel in Shutter.panels(d,height,.01,side):
					var at=panel.get_center()
					var uv=Rect2((panel.position.x+d*.5)/d,1.-panel.end.y/height,panel.size.x/d,panel.size.y/height)
					_quad(flank.translated_local(Vector3(side*(at.x+.45),at.y,.0)),panel.size.x,panel.size.y,Finish.PLASTER,uv)
				_rail(flank.translated_local(Vector3(0,height-.12,.066)),d-.92,.20,.121,.24)
			else:
				_wall(flank,d-.92,height,2)
				_window(flank.translated_local(Vector3((-.74 if side>0. else .74),1.62,.087)))
		var door_x:=w*.17 if site.id in ["workshop","market"] else (-w*.14 if formal else 0.)
		_door(rear.translated_local(Vector3(door_x,0.,.073)))
		var mesh:=surface.commit()
		mesh.surface_set_material(0,material)
		var finish:=MeshInstance3D.new()
		finish.name="ShopJoinery_"+str(site.id)
		finish.mesh=mesh
		var mid:Vector2=site.building
		finish.transform=Transform3D(Basis(Vector3.UP,site.angle),Vector3(mid.x,land.height_at(mid.x,mid.y),mid.y))
		finish.visibility_range_end=110.
		parent.add_child(finish)
		_lay_floor(finish,site,formal,land)
		if site.id=="guesthouse":
			var shutter=Shutter.new()
			shutter.fit(finish,w)
			land.set_meta("guest_shutter",shutter)
			var other=Shutter.new()
			other.fit(finish,w,-1.)
			land.set_meta("opposite_shutter",other)

func _lay_floor(parent:Node3D,site:Dictionary,formal:bool,land)->void:
	var material:=ShaderMaterial.new()
	material.shader=preload("res://atlas/shop_floor.gdshader")
	material.set_shader_parameter("pavers",preload("res://atlas/surfaces/shop_floor_bricks.png"))
	material.set_shader_parameter("floor_clay",preload("res://atlas/surfaces/shop_floor_earth.png"))
	material.set_shader_parameter("dimensions",site.size)
	material.set_shader_parameter("paved",1. if formal or site.id=="guesthouse" else 0.)
	if site.id=="food":
		var fixtures:=preload("res://atlas/city_workstations.gd").fixtures(site)
		material.set_shader_parameter("bakery",true)
		material.set_shader_parameter("hearth",fixtures.oven)
		material.set_shader_parameter("bench",fixtures.knead)
	var plane:=PlaneMesh.new()
	plane.size=site.size+Vector2(.06,.22)
	plane.material=material
	var floor_mesh:=MeshInstance3D.new()
	floor_mesh.mesh=plane
	floor_mesh.position.y=FLOOR_HEIGHT
	floor_mesh.visibility_range_end=110.
	parent.add_child(floor_mesh)
	# The visible brick or clay veneer sits above the structural plinth.
	# Sample its top plane for feet, floor tools and the player camera.
	var thickness=.011
	var skin=Basis.from_scale(Vector3(plane.size.x,thickness,plane.size.y))
	var center=floor_mesh.position-Vector3.UP*thickness*.5
	land.street_surfaces.append(parent.transform*Transform3D(skin,center))
