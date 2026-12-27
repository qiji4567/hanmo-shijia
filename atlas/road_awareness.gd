extends RefCounted
## A passing carriage draws the eyes before the shoulders. The driver and the
## horse share an identity here, even while their distant meshes switch out.
var selected:=0
var yaw:=0.
var pitch:=0.
var shoulder:=0.
var attention:=0.
var rate:=Vector2.ZERO
var dwell:=0.

func clear():
	selected=0
	yaw=0.
	pitch=0.
	shoulder=0.
	attention=0.
	rate=Vector2.ZERO
	dwell=0.

func watch(observer:Node3D,parties:Dictionary,dt:float):
	if dt<=0.:return
	if dt>.25:clear()
	var winner=0
	var rank=INF
	var angle=Vector2.ZERO
	var amount=0.
	var frame=observer.global_transform.affine_inverse()
	for party in parties.values():
		if not is_instance_valid(party) or not party.is_visible_in_tree() or party.driver==null:continue
		var at=frame*party.global_position
		if absf(at.y)>1.9 or at.length_squared()>72. or at.z>1.24:continue
		var cart=party.neck!=null
		var key=party.get_instance_id()
		var same=selected==key
		if not same and at.z>-.48:continue
		var range_m=Vector2(at.x,at.z).length()
		if range_m<.45 or range_m>(8. if cart else 4.1):continue
		var cost=range_m-(2.4 if same else 0.)-(.9 if cart else 0.)
		if cost>=rank:continue
		# The front of the team enters peripheral vision first.
		var focus=party.driver.global_position+Vector3.UP*1.52
		if cart:
			var muzzle=party.global_transform*Vector3(0.,1.51 if not party.donkey else 1.22,.93)
			focus=focus.lerp(muzzle,.76)
		var local=frame*focus-Vector3.UP*1.54
		var turn=atan2(-local.x,-local.z)
		if absf(turn)>2.10:continue
		var scale=1.-smoothstep(3.1 if cart else 1.4,7.6 if cart else 4.,range_m)
		scale*=1.-smoothstep(-.8,.96,at.z)
		scale*=1.-smoothstep(1.55,2.12,absf(turn))
		if scale<.002:continue
		rank=cost
		amount=scale*(1. if cart else .63)
		angle=Vector2(clampf(turn,-1.08,1.08),clampf(atan2(local.y,maxf(.43,Vector2(local.x,local.z).length())),-.22,.23))
		winner=key
	if winner!=selected:dwell=0.
	selected=winner
	dwell+=dt
	# After an encounter, return to the walking direction even if the road
	# clock is paused with a stationary party in front of the player.
	amount*=1.-smoothstep(2.55,3.7,dwell)
	var goal=angle*amount
	var look=Vector2(yaw,pitch)
	var n=maxi(1,ceili(dt*100.))
	var sub=dt/n
	for i in n:
		var response=12.8 if winner else 9.8
		rate+=((goal-look)*(response*response)-rate*(2.*response))*sub
		rate=rate.limit_length(3.15)
		look+=rate*sub
		shoulder=lerpf(shoulder,clampf(look.x*.247,-.24,.24),1.-exp(-7.*sub))
	yaw=look.x
	pitch=look.y
	attention=lerpf(attention,amount,1.-exp(-9.*dt))
