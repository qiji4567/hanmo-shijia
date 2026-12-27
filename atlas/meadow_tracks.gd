extends RefCounted
## Contact in the two clearings. R relaxes after a step, G regrows over game
## days. These local marks last for a visit. The persistent food budget belongs
## to the whole herd's range and is independent of render distance or FPS.
const Wader=preload("res://atlas/wader_rig.gd")
const Rig = preload("res://atlas/woodland_rig.gd")
const AREA := Rect2(-78.,46.,128.,80.)
const PIXELS := 4
const INTERVAL := .10
var image:Image
var texture:ImageTexture
var earlier:ImageTexture
var blend:=1.
var area:=AREA
var cells := {}
# B/A encode the horizontal direction of a bent stem in district metres.
var bends := {}
var texture_dirty:=false
var previous := Vector3.INF
var pending := 0.
var last_hour := -1

func _init(bounds:=AREA):
	area=bounds
	image=Image.create(roundi(area.size.x*PIXELS),roundi(area.size.y*PIXELS),false,Image.FORMAT_RGBA8)
	image.fill(Color(0.,0.,.5,.5))
	texture = ImageTexture.create_from_image(image)
	earlier = ImageTexture.create_from_image(image)

func clear() -> void:
	cells.clear()
	bends.clear()
	previous=Vector3.INF
	pending=0.
	last_hour=-1
	blend=1.
	image.fill(Color(0.,0.,.5,.5))
	flush()

func flush() -> void:
	texture.update(image)
	texture_dirty=false

func paint(k:Vector2i, v:Vector2) -> void:
	texture_dirty=true
	var dir:Vector2=bends.get(k,Vector2.ZERO)
	image.set_pixelv(k,Color(v.x,v.y,.5+.5*dir.x,.5+.5*dir.y))

func stamp(at:Vector3, radius:float, step:float, bite:float, travel:=Vector2.ZERO, axis:=Vector2.ZERO, length_ratio:=1.) -> void:
	var center := Vector2(at.x,at.z)
	if not area.has_point(center): return
	center = (center-area.position)*PIXELS
	var r := radius*PIXELS
	for y in range(maxi(1,floori(center.y-r)),mini(image.get_height()-1,ceili(center.y+r))):
		for x in range(maxi(1,floori(center.x-r)),mini(image.get_width()-1,ceili(center.x+r))):
			var radial:=Vector2(x+.5,y+.5)-center
			# Stretch sample distances along the short axis of the support ellipse.
			if length_ratio>1.:
				radial+=(radial-axis*radial.dot(axis))*(length_ratio-1.)
			var weight := 1.-smoothstep(.1,r,radial.length())
			if weight<=.001: continue
			var k := Vector2i(x,y)
			var v:Vector2 = cells.get(k,Vector2.ZERO)
			if weight*step>=v.x:
				var outward:=radial/r
				var push := (outward+travel*.82).normalized()
				var old:Vector2=bends.get(k,Vector2.ZERO)
				# Standing still holds down a blade already folded by a foot.
				if old==Vector2.ZERO or not travel.is_zero_approx() or v.x<.05:
					bends[k]=(push+old*v.x*.44).normalized()
				v.x=weight*step
			v.y = minf(1.,v.y+bite*weight)
			cells[k] = v
			paint(k,v)

func cropped(point:Vector3) -> float:
	var p := Vector2(point.x,point.z)
	if not area.has_point(p): return 0.
	return image.get_pixelv(Vector2i((p-area.position)*PIXELS)).g

func relax(dt:float,hours:int) -> void:
	for k:Vector2i in cells.keys():
		var v:Vector2 = cells[k]
		v.x = maxf(0.,v.x-.47*dt-.17*hours)
		v.y = maxf(0.,v.y-hours/48.)
		if v.x==0.: bends.erase(k)
		if v==Vector2.ZERO: cells.erase(k)
		else: cells[k]=v
		paint(k,v)

# Resample quick strides to avoid gaps. Changing camera or travelling
# between distant sites must not draw a footprint across the whole map.
func passage(at:Vector3) -> void:
	if at.is_finite():
		var delta:=at-previous if previous.is_finite() else Vector3.ZERO
		var travel:=Vector2(delta.x,delta.z)
		if travel.length()>1.6: travel=Vector2.ZERO
		var count:=maxi(1,ceili(travel.length()/.19))
		for i in count:
			var p:=at-Vector3(travel.x,0.,travel.y)*float(i)/count
			stamp(p,.52,.96,0.,travel.normalized())
	previous=at

# A single moving field serves every loaded country tile. Shift by whole
# texels, preserving overlapping prints when the camera crosses a boundary.
func recenter(focus:Vector2, grid:=16.) -> bool:
	var origin:=(focus/grid).round()*grid-area.size*.5
	if origin==area.position:return false
	var offset:=Vector2i((area.position-origin)*PIXELS)
	area.position=origin
	blend=1.
	var old_cells:=cells
	var old_bends:=bends
	cells={}
	bends={}
	image.fill(Color(0.,0.,.5,.5))
	texture_dirty=true
	var bounds:=Rect2i(1,1,image.get_width()-2,image.get_height()-2)
	for key:Vector2i in old_cells:
		var pixel:=key+offset
		if not bounds.has_point(pixel):continue
		cells[pixel]=old_cells[key]
		if old_bends.has(key):bends[pixel]=old_bends[key]
		paint(pixel,cells[pixel])
	return true

func tick(dt:float,now:int,observer:Vector3) -> float:
	pending += dt
	# Blend only what the renderer sees. Gameplay always reads the latest
	# stamp, even when leaves are still bending towards that footprint.
	blend=minf(1.,blend+dt/INTERVAL)
	if pending+1.e-8<INTERVAL and now==last_hour: return -1.
	# Carry the fraction of the frame after a scheduled sample. Discarding
	# it turns ten contacts per second into eight at 24 Hz. Spend only the
	# consumed time on recovery and grazing, including across a clock jump.
	var elapsed:=pending
	pending=0.
	if now==last_hour and dt<INTERVAL:
		pending=maxf(0.,elapsed-INTERVAL)
		elapsed-=pending
	if dt>0. and dt<INTERVAL and abs(now-last_hour)<=1 and (observer.is_finite() or not cells.is_empty() or texture_dirty):
		earlier.update(image)
		blend=pending/INTERVAL
	else:
		blend=1.
	var hours := maxi(0,now-last_hour) if last_hour>=0 else 0
	last_hour = now
	relax(elapsed,hours)
	var amount := minf(elapsed,.25)*.7
	passage(observer)
	return amount

# The cheek touches tall stems before the nose reaches edible grass.
# Sweep along the head, not the direction of travel: a grazing animal can
# turn its head without moving its feet. This contact never spends forage.
func brush_head(body:Node3D,rig:Rig,offset:Vector3,ground:float,height_at:Callable)->void:
	var skull:=body.transform*rig.get_bone_global_pose(Rig.HEAD)
	var nose:=body.transform*rig.muzzle_point()
	if minf(skull.origin.y,nose.y)>ground+.62:return
	var axis:=Vector2(skull.basis.x.x,skull.basis.x.z).normalized()
	var width:=clampf(.44*body.scale.y,.33,.55)
	for i in 3:
		var point:=nose.lerp(skull.origin,float(i)*.42)
		var at:=point+offset
		if not area.has_point(Vector2(at.x,at.z)):continue
		var floor_y:float=height_at.call(Vector2(point.x,point.z)) if height_at.is_valid() else ground
		var height:=point.y-floor_y
		var reach:=.075+.026*i
		var load:=1.-smoothstep(.11,.37,height-reach*body.scale.y)
		if load<.02 or height<-.08:continue
		stamp(at,width+.032*i,.88*load,0.,axis*.32)

func trace(member:Dictionary,amount:float,offset:=Vector3.ZERO,ground:=0.,height_at:Callable=Callable()) -> void:
	var body:Node3D=member.body
	var rig:Rig=member.rig
	var size:=body.scale.y
	# Track the haunch and breast, including their translation across the
	# ground when the animal rolls. The root is then outside the rib cage.
	var fallen:bool=not member.get("alive",true)
	var depth:float=(ground-body.position.y)/size
	var load_body:=smoothstep(.16,.39 if rig.wolf else .51,depth)
	if fallen:load_body=smoothstep(.64,1.38,member.get("roll",1.43))
	if load_body>0.:
		var hip:=body.transform*rig.get_bone_global_pose(Rig.PELVIS).origin
		var chest:=body.transform*rig.get_bone_global_pose(Rig.RIBS).origin
		var axis:=Vector2(chest.x-hip.x,chest.z-hip.z).normalized()
		var extent:=maxf(1.32/PIXELS,(.83 if fallen else .71)*size)
		var width:=maxf(1.12/PIXELS,(.54 if fallen else .42)*size)
		stamp(hip.lerp(chest,.68)+offset,extent,load_body,0.,Vector2.ZERO,axis,extent/width)
		if load_body>=.99:
			member.last_track=body.position
			return
	var last:Vector3=member.get("last_track",body.position)
	member.last_track=body.position
	var drift:=Vector2(body.position.x-last.x,body.position.z-last.z)
	var direction:=drift.normalized() if drift.length()>.025 and drift.length()<2. else Vector2.ZERO
	# Small paws can fall between all four sample centres. Spread the
	# pressure over at least one texel and reduce its peak for juveniles.
	var radius:=maxf(1.12/PIXELS,.31*size)
	var load:=.84*minf(1.,sqrt(.31*size/radius))
	for j in 4:
		var foot:=rig.get_bone_global_pose(Rig.LEGS+Rig.JOINTS*j+3)
		var hoof:=body.transform*rig.sole_point(foot)
		var soil:float=height_at.call(Vector2(hoof.x,hoof.z)) if height_at.is_valid() else ground
		var height:=(hoof.y-soil)/maxf(size,.001)
		var weight:=1.-smoothstep(.009,.084,height)
		if weight>.001:stamp(hoof+offset,radius,load*weight,0.,direction)
	if not fallen and (rig.graze>.44 or load_body>.09):
		brush_head(body,rig,offset,ground,height_at)
	if not fallen and not rig.wolf and rig.graze>.83 and member.get("water_trip",0.)==0.:
		var muzzle := body.transform*rig.muzzle_point()
		var soil:float=height_at.call(Vector2(muzzle.x,muzzle.z)) if height_at.is_valid() else ground
		if member.has("tuft"):
			var tuft:Vector2=member.tuft
			if not tuft.is_finite() or tuft.distance_squared_to(Vector2(muzzle.x,muzzle.z))>.28*.28:return
		if muzzle.y-soil>=-.02*size and muzzle.y-soil<.24*size:
			muzzle+=offset
			var before:=cropped(muzzle)
			stamp(muzzle,.42*size,.34,amount)
			var after:=cropped(muzzle)
			if before<.77 and after>before:rig.take_grass(1.-before)
			if member.has("shift_left") and after>.68 and member.shift_left<=0.:
				# The current mouthful is gone. Reach for adjacent, less
				# disturbed grass rather than cropping the same bare spot.
				var step := body.basis.x
				var left := step.rotated(Vector3.UP,.76)
				var right := step.rotated(Vector3.UP,-.76)
				var ahead := step if cropped(muzzle+step)<.22 else left
				if cropped(muzzle+right)<cropped(muzzle+ahead): ahead=right
				member.shift = ahead
				member.shift_left = 2.4

# The small joints press the turf without subtracting from the grazing
# budget. A low downstroke parts a larger patch below each wrist.
func trace_wader(bird:Dictionary,offset:=Vector3.ZERO,height_at:Callable=Callable())->void:
	if not bird.has("rig") or not bird.rig.visible:return
	var actor:Node3D=bird.body
	var centre:=actor.position+offset
	if not area.has_point(Vector2(centre.x,centre.z)):return
	var rig:Wader=bird.rig
	var base:float=height_at.call(Vector2(actor.position.x,actor.position.z)) if height_at.is_valid() else 0.
	var altitude:=actor.position.y-base
	if altitude>1.35:return
	if altitude<.46:
		for foot in [Wader.FOOT_L,Wader.FOOT_R]:
			var toe:=actor.transform*(rig.get_bone_global_pose(foot)*Vector3(.056,-.006,0.))
			var weight:=1.-smoothstep(.006,.041,toe.y-base)
			if weight>.01:stamp(toe+offset,.255,.49*weight,0.)
		if rig.dip>.60:
			var tip:=actor.transform*(rig.get_bone_global_pose(Wader.SKULL)*Vector3(.275,-.009,0.))
			var touch:=1.-smoothstep(.013,.105,tip.y-base)
			if touch>.01:stamp(tip+offset,.24,.43*touch,0.,Vector2(actor.basis.x.x,actor.basis.x.z))
	var impulse:=rig.spread*maxf(0.,-cos(rig.beat))*(1.-smoothstep(.35,1.35,altitude))
	if impulse>.04:
		for wrist in [Wader.LEFT_TIP,Wader.RIGHT_TIP]:
			var joint:=actor.transform*rig.get_bone_global_pose(wrist).origin
			var out:=Vector2(joint.x-actor.position.x,joint.z-actor.position.z)
			stamp(joint+offset,.56,.52*impulse,0.,out.normalized())

func update(life, dt:float, observer:Vector3) -> void:
	var amount:=tick(dt,life.history.hour,observer)
	if amount<0.:return
	for group in [life.animals,life.wolves,life.pups]:
		for member:Dictionary in group:
			if member.has("body"):trace(member,amount)
	for bird in life.birds:trace_wader(bird)
	flush()
