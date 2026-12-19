extends Node

var voices: Array[AudioStreamPlayer] = []
var samples: Dictionary = {}
var index := 0

func _ready() -> void:
	for i in 4:
		var speaker := AudioStreamPlayer.new()
		add_child(speaker)
		voices.append(speaker)

func play_tone(hz: int) -> void:
	if not samples.has(hz):
		var wave := AudioStreamWAV.new()
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate = 22050
		var data := PackedByteArray()
		data.resize(6400)
		for i in 3200:
			var t := i/22050.0
			var phase := TAU*hz*t
			var sample := sin(phase)+0.35*sin(phase*2.04)+0.18*sin(phase*4.1)
			data.encode_s16(i*2, int(sample * 6500 * exp(-t*40) * minf(1.0,t*700)))
		wave.data = data
		samples[hz] = wave
	if DisplayServer.get_name() == "headless":
		return
	voices[index].stream = samples[hz]
	voices[index].play()
	index = (index+1)%voices.size()
