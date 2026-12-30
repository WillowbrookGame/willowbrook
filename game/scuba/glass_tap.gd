extends RefCounted

static func make() -> AudioStreamWAV:
	# A short glass tap, with the higher partial fading first.
	var sound:=AudioStreamWAV.new()
	sound.format=AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate=22050
	var bytes:=PackedByteArray()
	bytes.resize(2*9261)
	for i in 9261:
		var t:=float(i)/sound.mix_rate
		var v:=sin(TAU*705*t)*exp(-13*t)+.38*sin(TAU*1907*t)*exp(-32*t)
		bytes.encode_s16(2*i,roundi(v*16400*smoothstep(0,.004,t)))
	sound.data=bytes
	return sound
