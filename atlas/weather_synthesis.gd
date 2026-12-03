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
