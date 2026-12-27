extends SceneTree
const Wildlife=preload("res://atlas/local_wildlife.gd")
const Journal=preload("res://atlas/field_journal.gd")
func _initialize():run.call_deferred()
func run():
	for town in ["邺","竹里村"]:
		var book:=Journal.new()
		var life:=Wildlife.new()
		root.add_child(life)
		life.build(190)
		life.sync_population(book.herd_for(town,190,60))
		life.bind_life_history(book.town_history(town))
		life.hour=10.
		life.history.hour=1450
		life.animate(0.,0.)
		var original:=life.pack_fullness
		var nearest:=INF
		var sibling:=INF
		var interrupted:=0.
		var frozen:=0.
		var ready:=false
		for f in 600:
			var gap:=12.-7.6*smoothstep(14.,76.,f)+8.6*smoothstep(98.,153.,f)
			var foot:=life.WOLF_DEN+Vector3.FORWARD*gap
			if f==288:
				interrupted=life.sharing
				assert(interrupted>0.)
			if f>=288 and f<385:
				foot=life.WOLF_DEN+Vector3.FORWARD.rotated(Vector3.UP,PI*smoothstep(288.,352.,f))*6.
			life.animate(f/24.,1./24.,foot)
			if f==288:frozen=life.morsel.scale.x
			if f>=289 and f<385:
				assert(life.sharing==interrupted and life.morsel.scale.x==frozen)
			if f==384:
				var behind:=0
				for p in life.pups:
					if p.body.position.z<life.WOLF_DEN.z:behind+=1
				print(town," relocated ",behind," of ",life.pups.size())
				ready=behind==life.pups.size()
			if f<48 or f>215:continue
			for i in life.pups.size():
				var loc:Vector3=life.pups[i].body.position
				for wolf in life.wolves:
					var axis:Vector3=wolf.body.basis.x.normalized()
					var pt:Vector3=wolf.body.position
					var hit:=Geometry3D.get_closest_point_to_segment(loc,pt-.43*axis,pt+.35*axis)
					nearest=minf(nearest,loc.distance_to(hit))
				for j in i:
					sibling=minf(sibling,loc.distance_to(life.pups[j].body.position))
		print(town," adult centre line ",nearest," sibling ",sibling," sharing ",life.sharing)
		assert(nearest>.245 and sibling>.17)
		assert(ready and life.sharing==0. and life.provided_day==60)
		assert(is_equal_approx(life.pack_fullness,original-.034*life.pups.size()))
		assert(book.town_history(town)["狼/1"].any(func(row):return "守" in row.text or "脚步" in row.text))
		assert(Journal.new().restore(book.snapshot(),1450))
		life.free()
	print("PASS moving visitor, interrupted meal, spacing, one food charge, persistent guard entry")
	quit()
