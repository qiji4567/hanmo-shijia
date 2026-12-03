extends RefCounted

const Almanac = preload("res://atlas/almanac.gd")
const COVER = preload("res://atlas/world_surface.jpg")
const CONDITIONS := ["晴","多云","雨","雾","雪"]
static var cover_image:Image
var fronts := FastNoiseLite.new()

func _init() -> void:
	fronts.frequency = 1.
	fronts.fractal_octaves = 3

static func surface_color(point:Vector2) -> Color:
	if cover_image == null: cover_image = COVER.get_image()
	var uv := Vector2(fposmod((point.x+180.)/360.,1.),clampf((90.-point.y)/180.,0.,1.))
	return cover_image.get_pixelv(Vector2i(uv*Vector2(cover_image.get_size())).min(cover_image.get_size()-Vector2i.ONE))

static func dryness(tint:Color) -> float:
	return smoothstep(.012,.15,tint.r-tint.g)*smoothstep(.19,.51,tint.r)

func sample(point:Vector2, hours:float, altitude:float, marine:bool) -> Dictionary:
	var lat := deg_to_rad(point.y)
	var latitude := absf(point.y)
	var solar := Almanac.sample(hours,point.y,point.x)
	var sun:Vector3 = solar.sun_dir
	var year_phase := fposmod(hours,Almanac.YEAR_HOURS)*TAU/Almanac.YEAR_HOURS+deg_to_rad(315.)
	var declination := rad_to_deg(asin(sin(deg_to_rad(23.44))*sin(year_phase)))
	var seasonal := sin(lat)*declination
	var ocean_flux := .48 if marine else 1.
	var mean_temp := 29.-52.*pow(absf(sin(lat)),1.72)-maxf(altitude,0.)*.0062
	var tint := surface_color(point)
	var dry := 0. if marine else dryness(tint)
	var vegetation := smoothstep(.0,.105,tint.g-tint.r)
	var moisture := .78 if marine else clampf(.50+vegetation*.32-dry*.44-latitude*.0017,.10,.87)
	var trade := 1.-smoothstep(23.,37.,latitude)
	var direction := lerpf(1.,-1.,trade)
	var west := deg_to_rad(point.x-hours*.32*direction)
	var coordinate := Vector3(cos(west)*cos(lat),sin(lat),sin(west)*cos(lat))
	var large := fronts.get_noise_3dv(coordinate*5.2+Vector3(7.4,0,18.2))
	var small := fronts.get_noise_3dv(coordinate*16.+Vector3(0,fposmod(hours,Almanac.YEAR_HOURS)*.008,0))
	var front := large*.77+small*.30
	var belt := .63+.27*exp(-pow((latitude-47.)/19.,2.))+.21*trade
	var storm := smoothstep(.15,.45,front+.17*moisture)*belt*smoothstep(.36,.70,moisture)
	var cloud := clampf(.20+moisture*.33+front*.88+storm*.44,.025,.99)
	var temp := mean_temp+seasonal*.93*ocean_flux+(maxf(0.,sun.y)-.32)*(7.2-4.2*cloud)*ocean_flux-front*2.6
	var rain := clampf(smoothstep(.49,.91,cloud)*smoothstep(.31,.73,moisture)+storm*.40,0.,1.)
	var fog := smoothstep(.56,.88,moisture)*smoothstep(.05,-.39,sun.y)*(1.-storm)
	var wind := Vector2(direction*(2.2+latitude*.038+storm*19.),small*13. + (4. if point.y>=0. else -4.)*storm)
	var snowpack := 0. if marine else smoothstep(.4,15.,-(mean_temp+seasonal*.93))*smoothstep(.23,.64,moisture)
	var snow := clampf(snowpack+rain*smoothstep(.8,-1.6,temp)*.46,0.,1.) if not marine else 0.
	var wetness := clampf(moisture*.31+rain*.71,0.,1.)
	var kind := 0
	if rain>.25: kind = 4 if temp<=.8 else 2
	elif fog>.51: kind = 3
	elif cloud>.39: kind = 1
	var result := {"kind":kind,"temp":temp,"humidity":moisture,"cloud":cloud,"precip":rain,
		"fog":fog,"wind":wind,"storm":storm,"snow":snow,"wetness":wetness,"marine":marine,
		"climate":climate_name(latitude,altitude,mean_temp,dry,vegetation,marine)}
	result.merge(solar)
	return result

static func climate_name(latitude:float, altitude:float, mean_temp:float, dry:float, vegetation:float, marine:bool) -> String:
	if marine:
		if latitude>=66.: return "极地海洋"
		return "热带海洋" if latitude<24. else "温带海洋"
	if latitude>=68. and mean_temp<-12.: return "极地冰原"
	if altitude>2900.: return "高山气候"
	if dry>.53: return "干旱沙漠"
	if latitude>=59.: return "寒带苔原"
	if latitude<24.: return "热带湿润" if vegetation>.66 else "热带草原"
	return "温带湿润" if vegetation>.61 else "温带草原"

static func strength(weather:Dictionary) -> float:
	if weather.has("storm"): return weather.storm
	var wind:Vector2 = weather.get("wind",Vector2.ZERO)
	return smoothstep(.50,.89,float(weather.get("precip",0.)))*smoothstep(4.,9.,wind.length())

static func caption(weather:Dictionary) -> String:
	var kind := precipitation_kind(weather)
	var rate:float = weather.precip
	if strength(weather)>.53:
		if kind==4: return "暴风雪"
		if kind==2: return "海上风暴" if weather.get("marine",false) else "雷暴"
	if kind==2:
		if rate<.24: return "绵绵细雨"
		if rate>.62: return "大雨"
		return "降雨"
	if kind==4: return CONDITIONS[4]
	return CONDITIONS[weather.kind]

static func precipitation_kind(weather:Dictionary) -> int:
	if float(weather.get("precip",0.))<.07: return 0
	return 4 if weather.kind==4 or float(weather.get("temp",10.))<=.8 else 2

static func wind_caption(speed:float) -> String:
	if speed<.45: return "静风"
	if speed<3.5: return "微风"
	if speed<6.5: return "和风"
	if speed<11.: return "劲风"
	return "强风" if speed<18. else "烈风"
