extends Node
## Short original, mono cues. Synthesis parameters below are audio waveform constants.
const RATE:=22050
var samples:={}
var step:=AudioStreamPlayer.new()
var effect:=AudioStreamPlayer.new()
var cursor:=0
var quiet:=false

func _ready():
	add_child(step)
	add_child(effect)
	var random:=RandomNumberGenerator.new()
	random.seed=preload("res://balance.tres").map_seed
	for key in ["snow","brush","wood","ready"]:
		var duration:float={"snow":0.26,"brush":0.31,"wood":0.34,"ready":0.89}[key]
		var data:=PackedByteArray()
		data.resize(2*ceili(RATE*duration))
		var low:=0.0
		var slow:=0.0
		for i in data.size()/2:
			var t:=float(i)/RATE
			var raw:=random.randf_range(-1,1)
			low+=0.22*(raw-low)
			slow+=0.07*(low-slow)
			var sample:=0.0
			match key:
				"snow":
					var crush:=exp(-pow((t-0.05)/0.043,2))+0.48*exp(-pow((t-0.145)/0.06,2))
					sample=crush*(1.2*slow+0.5*low+0.056*raw)
				"brush":
					sample=(low-slow)*0.8*sin(PI*t/duration)*(0.8+0.2*cos(43*t))
				"wood":
					sample=(0.54*raw+low)*exp(-120*t)
					sample+=(0.45*sin(TAU*234*t)+0.24*sin(TAU*407*t))*exp(-28*t)
					sample+=0.22*sin(TAU*106*t)*exp(-16*t)
				"ready":
					for n in 3:
						var u:=t-n*0.155
						if u>=0:
							var hz:float=[392.0,493.88,587.33][n]
							sample+=sin(TAU*hz*u)*0.38*exp(-6.4*u)*smoothstep(0,0.013,u)
			sample*=smoothstep(0,0.003,t)*smoothstep(0,0.035,duration-t)
			data.encode_s16(i*2,roundi(clampf(sample,-1,1)*32767))
		var wav:=AudioStreamWAV.new()
		wav.format=AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate=RATE
		wav.data=data
		samples[key]=wav

func silence(value:bool):
	quiet=value
	if value:
		step.stop()
		effect.stop()

func cue(key:String):
	if quiet: return
	var player:=step if key=="snow" else effect
	player.stream=samples[key]
	player.volume_db=-15.0 if key=="snow" else -12.0
	if key=="snow":
		cursor=(cursor+1)%4
		player.pitch_scale=[0.92,1.03,0.96,1.07][cursor]
	player.play()
