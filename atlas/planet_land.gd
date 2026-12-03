extends "res://atlas/country_land.gd"

# A local tangent frame retains metre precision at any longitude or latitude.
# Local +X points east and +Z south at the anchor, including on polar islands.
const R := 6371008.8
var anchor := Vector2.ZERO
var outward := Vector3.BACK
var east := Vector3.RIGHT
var south := Vector3.DOWN
const WorldWeather = preload("res://atlas/world_weather.gd")

func set_anchor(p:Vector2)->void:
	anchor=Vector2(103.+p.x/2.8,34.-p.y/2.4)
	var lon:=deg_to_rad(anchor.x)
	var lat:=deg_to_rad(anchor.y)
	outward=Vector3(sin(lon)*cos(lat),sin(lat),cos(lon)*cos(lat))
	east=Vector3(cos(lon),0,-sin(lon))
	south=east.cross(outward)
	reset_rings()
	if ground.shader!=null: configure_projection()

func configure_projection()->void:
	ground.set_shader_parameter("anchor_unit",outward)
	ground.set_shader_parameter("east_axis",east)
	ground.set_shader_parameter("south_axis",south)

func to_map(p:Vector2)->Vector2:
	var distance:=p.length()
	if distance<.001: return Vector2((anchor.x-103.)*2.8,(34.-anchor.y)*2.4)
	var arc:=distance/R
	var point:=outward*cos(arc)+(east*p.x+south*p.y)*(sin(arc)/distance)
	var lon:=anchor.x+wrapf(rad_to_deg(atan2(point.x,point.z))-anchor.x,-180.,180.)
	var lat:=rad_to_deg(atan2(point.y,Vector2(point.x,point.z).length()))
	return Vector2((lon-103.)*2.8,(34.-lat)*2.4)

func from_map(p:Vector2)->Vector2:
	var lon:=deg_to_rad(103.+p.x/2.8)
	var lat:=deg_to_rad(34.-p.y/2.4)
	var n:=Vector3(sin(lon)*cos(lat),sin(lat),cos(lon)*cos(lat))
	var dir:=Vector2(n.dot(east),n.dot(south))
	return dir.normalized()*R*atan2(dir.length(),n.dot(outward)) if dir.length()>.0000002 else Vector2.ZERO

func setup(source,location:Vector2,seed_value:int)->void:
	set_anchor(location)
	super.setup(source,location,seed_value)
	scale_m=Vector2.ONE*(DEG_M/2.8)
	ground.shader=preload("res://atlas/planet_wilderness.gdshader")
	configure_projection()
	ground.set_shader_parameter("world_biome",preload("res://atlas/planet_summer.jpg"))
	ground.set_shader_parameter("land_height_map",preload("res://atlas/planet_relief.png"))
	ground.set_shader_parameter("grass_scan",preload("res://atlas/surfaces/aerial_grass_rock.jpg"))
	ground.set_shader_parameter("soil_scan",preload("res://atlas/surfaces/brown_mud_dry.jpg"))
	ground.set_shader_parameter("soil_height_scan",preload("res://atlas/surfaces/brown_mud_dry_height.jpg"))
	ground.set_shader_parameter("water_sky",preload("res://atlas/surfaces/day_sky.hdr"))

func configure_stream() -> void:
	pass

func stream_bank_distance(_point:Vector2) -> float:
	return INF

func stream_apron(_point:Vector2) -> float:
	return 0.

func cover_at(map:Vector2,base:float,n:float,h:=Color(0.,0.,0.,-1.))->Color:
	var lat:=34.-map.y/2.4
	var c:=WorldWeather.surface_color(Vector2(103.+map.x/2.8,lat))
	# Summer canopy colour indicates persistent vegetation better than today's rain.
	# Tree line falls from the high tropical mountains toward sea level at the poles.
	var dry:=WorldWeather.dryness(c)
	var ice:=smoothstep(.62,.91,minf(c.r,minf(c.g,c.b)))
	var treeline:=lerpf(4250.,240.,smoothstep(20.,69.,absf(lat)))
	var cold:=maxf(smoothstep(treeline-380.,treeline+430.,base),smoothstep(64.,74.,absf(lat)))
	cold=maxf(ice,cold)
	var canopy:=clampf(.48+(c.g-c.r)*6.+n*.27,0.,1.)*(1.-dry)*(1.-cold)
	var water:=water_amount(h if h.a>=0. else hydro_at(map,base))
	return Color(canopy,dry,cold,lerpf(.35+.65*ice,0.,water))
