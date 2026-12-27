extends "res://tests/den_meal.gd"

# Four overlapping balls along the juvenile skull, cheek and snout,
# sized from the juvenile loft rings in woodland_skin.gd. Test every
# cross-pair, including the nose passing over a sibling's lowered brow.
const HEAD_SAMPLES:=[
	Vector4(.063,.003,0.,.165),Vector4(.146,-.006,0.,.13),
	Vector4(.22,-.027,0.,.08),Vector4(.277,-.036,0.,.058)]

func head_gap(one:Dictionary,two:Dictionary)->float:
	var a:Transform3D=one.body.transform*one.rig.get_bone_global_pose(one.rig.HEAD)
	var b:Transform3D=two.body.transform*two.rig.get_bone_global_pose(two.rig.HEAD)
	var result:=INF
	for start:Vector4 in HEAD_SAMPLES:
		var from:=a*Vector3(start.x,start.y,start.z)
		for end:Vector4 in HEAD_SAMPLES:
			var to:=b*Vector3(end.x,end.y,end.z)
			var radii:float=start.w*one.body.scale.y+end.w*two.body.scale.y
			result=minf(result,from.distance_to(to)-radii)
	return result

func run():
	for day in [40,60,144,249]:
		for count in [1,2,3,4]:
			var w:=setup(Journal.new(),"竹里村")
			w.sync_den(count)
			w.population.day=day
			w.population.range_state.last_hunt=day
			var mouths:={}
			var chewed:={}
			var widest:=0.
			var low:=INF
			var min_gap:=INF
			var clearance:=INF
			var before:=w.pack_fullness
			var finished:=false
			var latest:={}
			var spike:=0.
			# A single pup has no partner to keep eating during a swallow.
			for f in 20*24:
				var was:=w.sharing
				w.animate(f/24.,1./24.)
				var bites:=0
				for i in count:
					var pup:Dictionary=w.pups[i]
					var lip:Vector3=pup.body.transform*pup.rig.pup_lip()
					if latest.has(i):spike=maxf(spike,absf(lip.y-latest[i]))
					latest[i]=lip.y
					if pup.activity in ["低头接食","抬头咀嚼"]:
						for j in i:
							if w.pups[j].activity in ["低头接食","抬头咀嚼"]:
								clearance=minf(clearance,head_gap(pup,w.pups[j]))
					if pup.activity=="抬头咀嚼":
						assert(mouths.has(i))
						chewed[i]=true
					if pup.activity!="低头接食":continue
					bites+=1
					assert(w.morsel.visible and w.morsel.position.is_equal_approx(w.DEN_TABLE))
					var gap:=absf(lip.y-.041*w.morsel.scale.x)
					widest=maxf(widest,gap)
					low=minf(low,lip.y)
					mouths[i]=true
					for j in i:
						var sibling=w.pups[j]
						if sibling.activity!="低头接食":continue
						min_gap=minf(min_gap,lip.distance_to(sibling.body.transform*sibling.rig.pup_lip()))
				if was>w.sharing:assert(bites>0)
				if w.provided_day==day and not w.morsel.visible:
					finished=true
					break
			print("day ",day," count ",count," mouths ",mouths.size()," chew ",chewed.size()," max delta ",widest," low ",low," sibling gap ",min_gap," clearance ",clearance," spike ",spike," finished ",finished)
			if count>1:assert(is_finite(clearance) and clearance>=0.)
			assert(widest<.026 and low>.0)
			assert(finished and mouths.size()==count and chewed.size()==count)
			assert(is_equal_approx(w.pack_fullness,before-.034*count))
			w.free()
	print("PASS contact-gated feeding, separate swallowing, one debit from birth to dispersal")
	quit()
