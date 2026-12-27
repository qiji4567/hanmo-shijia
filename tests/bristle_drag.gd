extends SceneTree
const Litter=preload("res://atlas/hall_litter.gd")
func _initialize():run.call_deferred()
func run():
	var room=Node3D.new()
	root.add_child(room)
	var totals=[]
	var paths=[]
	for hz in [24,60]:
		var pile=Litter.new()
		pile.fit(room,772)
		var at=pile.pos.duplicate()
		var dt=1./hz
		var axis=Vector3(.16,.0,-1.).normalized()
		for i in hz:
			pile.move_stalks(Vector3(-.62+i*dt,.05,-.65),axis,dt,false)
		assert(at==pile.pos and pile.peak==.0 and pile.total==0)
		pile.move_stalks(Vector3(-.76,.0,-.65),axis,.37,true)
		pile.move_stalks(Vector3(.38,.0,-.65),axis,.0,true)
		assert(at==pile.pos and pile.total==0)
		for i in hz:
			pile.move_stalks(Vector3(.38-i*dt,.0,-.65),axis,dt,true)
		var struck=pile.total
		for i in hz*2:
			pile.move_stalks(Vector3(-.62+i*dt*.5,.066,-.65),axis,dt,false)
		assert(pile.total==struck and not pile.queued)
		var reach=0.
		for i in at.size():
			var travel=pile.pos[i]-at[i]
			if pile.hits[i]==0:
				assert(travel==Vector2.ZERO)
			else:
				assert(travel.x<.0)
				reach=minf(reach,travel.x)
			assert(absf(pile.pos[i].x)<1.15 and pile.pos[i].y<-.22)
		print(hz," Hz contacts ",struck," max left shift ",reach," net travel ",pile.sweep_distance)
		assert(pile.total>15 and pile.total<pile.COUNT and reach<-.35)
		paths.append(pile.sweep_distance)
		totals.append(struck)
		pile.free()
	assert(absi(totals[0]-totals[1])<5 and absf(paths[0]-paths[1])<2.6)
	room.free()
	print("PASS swept floor segment, air return, frame skip, friction and untouched leaves")
	quit()
