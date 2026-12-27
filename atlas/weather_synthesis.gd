extends RefCounted

const RATE := 22050
static var streams := {}

static func stream(name:String) -> AudioStreamWAV:
	if not streams.has(name):
		match name:
			"wind": streams[name] = wind_loop()
			"drizzle": streams[name] = rain_loop(false)
			"rain": streams[name] = rain_loop(true)
			"near_thunder": streams[name] = thunder(true)
			"far_thunder": streams[name] = thunder(false)
			"footstep": streams[name] = footstep_loop()
			"cloth": streams[name] = cloth_loop()
			"hoof": streams[name] = hoof_loop()
			"market": streams[name] = market_loop()
			"night": streams[name] = night_loop()
	return streams[name]

static func wind_loop() -> AudioStreamWAV:
	var frames := RATE*11
	var splice := RATE/3
	var samples := PackedVector2Array()
	samples.resize(frames+splice)
	var rng := RandomNumberGenerator.new()
	rng.seed = 504197
	var low := Vector2.ZERO
	var middle := Vector2.ZERO
	var leaves := Vector2.ZERO
	for i in samples.size():
		var t := float(i)/RATE
		var white := Vector2(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.))
		low = low.lerp(white,.024)
		middle = middle.lerp(white,.13)
		leaves = leaves.lerp(white,.39)
		var gust := .68+.19*sin(TAU*t/6.4)+.11*sin(TAU*t/2.6)
		var rustle := .64+.30*sin(TAU*t/.92+.83*sin(t*.85))
		var body := low*1.92+(middle-low)*.45
		samples[i] = body.lerp(Vector2.ONE*body.dot(Vector2(.49,.51)),.65)*gust+(leaves-middle)*.13*rustle
	return to_pcm(samples,frames,splice)

static func rain_loop(heavy:bool) -> AudioStreamWAV:
	var frames := RATE*9
	var splice := RATE/4
	var samples := PackedVector2Array()
	samples.resize(frames+splice)
	var rng := RandomNumberGenerator.new()
	rng.seed = 188047 if heavy else 809773
	var low := Vector2.ZERO
	var mid := Vector2.ZERO
	for i in samples.size():
		var noise := Vector2(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.))
		low = low.lerp(noise,.042)
		mid = mid.lerp(noise,.40)
		var hiss := (mid-low)*.26+(noise-mid)*.09
		samples[i] = hiss*(1. if heavy else .31)
	var impacts := 850 if heavy else 144
	for hit in impacts:
		var start := rng.randi_range(0,frames-1)
		var spread := rng.randf_range(-.88,.88)
		var pan := Vector2(sqrt(.5-.5*spread),sqrt(.5+.5*spread))
		var length := rng.randf_range(.010,.053 if heavy else .042)
		var pitch := rng.randf_range(440.,2400.)
		var amplitude := rng.randf_range(.055,.21 if heavy else .27)
		for frame in ceili(RATE*length):
			var t := float(frame)/RATE
			var shape := minf(t*1700.,1.)*exp(-t*(130. if heavy else 185.))
			var tap := .58*sin(TAU*pitch*t*(1.+t*9.))+.42*rng.randf_range(-1.,1.)
			samples[(start+frame)%frames] += pan*(tap*shape*amplitude)
	return to_pcm(samples,frames,splice)

static func thunder(near:bool) -> AudioStreamWAV:
	var frames := RATE*6
	var pcm := PackedByteArray()
	pcm.resize(frames*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 75549 if near else 144701
	var bass := 0.
	var mid := 0.
	var crack := 0.
	for i in frames:
		var t := float(i)/RATE
		var noise := rng.randf_range(-1.,1.)
		bass = lerpf(bass,noise,.012 if near else .008)
		mid = lerpf(mid,noise,.055 if near else .026)
		crack = lerpf(crack,noise,.46)
		var leading := (1.-exp(-t*(26. if near else 7.)))*exp(-t*2.45)
		var roll := leading*.82
		for arrival in [.24,.69,1.26,2.05]:
			var delay := maxf(0.,t-arrival)
			roll += delay*exp(-delay*3.7)*(.89-arrival*.24)
		var detail := (crack-mid)*exp(-t*(19. if near else 8.))*(.55 if near else .08)*minf(1.,t*550.)
		var pressure := (bass*4.5+(mid-bass)*1.03)*roll+detail
		pressure += .075*sin(TAU*(39.*t+1.8*sin(t*1.1)))*roll
		var sample := tanh(pressure*2.1)*.81*(1.-smoothstep(4.6,6.,t))
		pcm.encode_s16(i*2,roundi(sample*32767.))
	return wav(pcm,false,0)

static func footstep_loop() -> AudioStreamWAV:
	return impact_loop(804211, 7, .46, 90., 280., .16, .34)

static func hoof_loop() -> AudioStreamWAV:
	return impact_loop(190773, 8, .31, 70., 210., .22, .48)

static func cloth_loop() -> AudioStreamWAV:
	var frames := RATE*7
	var splice := RATE/4
	var samples := PackedVector2Array()
	samples.resize(frames+splice)
	var rng := RandomNumberGenerator.new()
	rng.seed = 551903
	var low := Vector2.ZERO
	var mid := Vector2.ZERO
	for i in samples.size():
		var t := float(i)/RATE
		var noise := Vector2(rng.randf_range(-1.,1.), rng.randf_range(-1.,1.))
		low = low.lerp(noise, .08)
		mid = mid.lerp(noise, .33)
		var rustle := .55 + .45 * sin(TAU * t * 1.7)
		samples[i] = (mid - low) * .22 * rustle
	return to_pcm(samples, frames, splice)

static func market_loop() -> AudioStreamWAV:
	var frames := RATE*9
	var splice := RATE/3
	var samples := PackedVector2Array()
	samples.resize(frames+splice)
	var rng := RandomNumberGenerator.new()
	rng.seed = 662441
	var low := Vector2.ZERO
	for i in samples.size():
		var t := float(i)/RATE
		var noise := Vector2(rng.randf_range(-1.,1.), rng.randf_range(-1.,1.))
		low = low.lerp(noise, .05)
		var voice := .11 * sin(TAU * (168. + 18. * sin(t * .7)) * t) + .07 * sin(TAU * 214. * t + 1.3)
		samples[i] = low * .55 + Vector2(voice, voice * .86)
	for hit in 36:
		var start := rng.randi_range(0, frames-1)
		var pan := rng.randf_range(-.7, .7)
		var stereo := Vector2(sqrt(.5 - .5 * pan), sqrt(.5 + .5 * pan))
		for frame in ceili(RATE * .04):
			var t := float(frame)/RATE
			samples[(start + frame) % frames] += stereo * rng.randf_range(-1., 1.) * exp(-t * 70.) * .12
	return to_pcm(samples, frames, splice)

static func night_loop() -> AudioStreamWAV:
	var frames := RATE*10
	var splice := RATE/3
	var samples := PackedVector2Array()
	samples.resize(frames+splice)
	var rng := RandomNumberGenerator.new()
	rng.seed = 773019
	var air := Vector2.ZERO
	for i in samples.size():
		var t := float(i)/RATE
		var noise := Vector2(rng.randf_range(-1.,1.), rng.randf_range(-1.,1.))
		air = air.lerp(noise, .03)
		var chirp := 0.
		var phase := fposmod(t, .37)
		if phase < .045:
			chirp = sin(TAU * (4200. + 600. * sin(t * 40.)) * t) * (1. - phase / .045) * .18
		samples[i] = air * .16 + Vector2(chirp, chirp * .7)
	return to_pcm(samples, frames, splice)

static func impact_loop(seed:int, seconds:int, gap:float, low_hz:float, high_hz:float, length:float, amp:float) -> AudioStreamWAV:
	var frames := RATE * seconds
	var splice := RATE / 4
	var samples := PackedVector2Array()
	samples.resize(frames + splice)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var dirt := Vector2.ZERO
	for i in samples.size():
		var noise := Vector2(rng.randf_range(-1.,1.), rng.randf_range(-1.,1.))
		dirt = dirt.lerp(noise, .18)
		samples[i] = dirt * .03
	var hits := int(seconds / gap)
	for hit in hits:
		var start := int((hit * gap + rng.randf_range(0., .03)) * RATE) % frames
		var pan := Vector2(.72, .68) if hit % 2 == 0 else Vector2(.68, .72)
		var pitch := rng.randf_range(low_hz, high_hz)
		for frame in ceili(RATE * length):
			var t := float(frame) / RATE
			var shape := minf(t * 900., 1.) * exp(-t * 18.)
			var tap := .62 * sin(TAU * pitch * t) + .38 * rng.randf_range(-1., 1.)
			samples[(start + frame) % frames] += pan * tap * shape * amp
	return to_pcm(samples, frames, splice)

static func to_pcm(samples:PackedVector2Array,frames:int,splice:int) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(frames*4)
	for i in frames:
		var sample := samples[i+splice]
		if i>=frames-splice:
			var offset := i-(frames-splice)
			sample = sample.lerp(samples[offset],smoothstep(0.,float(splice-1),float(offset)))
		pcm.encode_s16(i*4,roundi(clampf(sample.x,-.92,.92)*32767.))
		pcm.encode_s16(i*4+2,roundi(clampf(sample.y,-.92,.92)*32767.))
	return wav(pcm,true,frames)

static func wav(pcm:PackedByteArray,stereo:bool,loop_frames:int) -> AudioStreamWAV:
	var result := AudioStreamWAV.new()
	result.format = AudioStreamWAV.FORMAT_16_BITS
	result.mix_rate = RATE
	result.stereo = stereo
	result.data = pcm
	if loop_frames>0:
		result.loop_mode = AudioStreamWAV.LOOP_FORWARD
		result.loop_end = loop_frames
	return result
