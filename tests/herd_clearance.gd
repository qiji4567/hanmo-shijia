extends SceneTree
const Clearance=preload("res://atlas/herd_clearance.gd")

func _initialize():run.call_deferred()

func member(x:float,z:float,size:float)->Dictionary:
	var body:=Node3D.new()
	body.position=Vector3(x,0.,z)
	body.scale=Vector3.ONE*size
	root.add_child(body)
	return {"body":body,"alive":true,"velocity":Vector3.ZERO}

func cross_path(hz:int,reverse:bool)->Vector3:
	var a:=member(-3.,0.,1.12)
	var b:=member(3.,0.,.76)
	var members:=[b,a] if reverse else [a,b]
	var c:=Clearance.new()
	var closest:=INF
	var changes:=0
	var side:=0
	var dt:=1./hz
	for frame in hz*2:
		c.sample(members)
		for i in 2:
			var who:Dictionary=members[i]
			var body:Node3D=who.body
			var direction:=Vector3.RIGHT if is_same(who,a) else Vector3.LEFT
			var step:=c.steer(i,direction*8.,5.,true,-1).normalized()*dt*5.
			var next:=c.limit_step(i,body.position,body.position+step)
			who.velocity=(next-body.position)/dt
			assert(who.velocity.length()<=5.001)
			if is_same(who,a) and absf(who.velocity.z)>.05:
				var now:=signi(roundi(who.velocity.z*100.))
				if side!=0 and side!=now:changes+=1
				side=now
			body.position=next
		closest=minf(closest,a.body.position.distance_to(b.body.position))
	print(hz," Hz nearest ",closest," reversals ",changes," position ",a.body.position)
	assert(closest>=.65*(1.12+.76)-.001 and changes<=1)
	assert(a.body.position.x>4. and b.body.position.x< -4.)
	var result:Vector3=a.body.position
	a.body.free()
	b.body.free()
	return result

func run():
	for hz in [15,24,60]:
		assert(cross_path(hz,false).is_equal_approx(cross_path(hz,true)))
	var calf:=member(0.,0.,.64)
	var dam:=member(-1.,-5.,.92)
	var c:=Clearance.new()
	c.sample([dam,calf])
	var path:=c.steer(1,Vector3.RIGHT*8.,4.65,true,0)
	assert(path.z< -2. and path.x>6. and is_equal_approx(path.length(),8.))
	dam.alive=false
	c.sample([dam,calf])
	assert(c.steer(1,Vector3.RIGHT*8.,4.65,true,0)==Vector3.RIGHT*8.)
	assert(c.nearby[1].is_empty())
	dam.body.free()
	calf.body.free()
	print("PASS opposing deer keep space and speed, stable sides, live dam only")
	quit()
