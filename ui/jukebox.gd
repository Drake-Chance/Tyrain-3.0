extends RefCounted

const Score = preload("res://world/score.gd")
const ENTRY = Rect2(1031,808,341,54)
const SWITCH = Rect2(1099,784,267,54)
const TRANSPORT = Rect2(863,784,220,54)
const REPEAT = Rect2(643,784,204,54)
const BARS = 66
var track = 0
var effect = 0
var fx = false
var repeat = false
var paused = false
var position = 0.0
var meter = null
var amplitude = PackedFloat32Array()
var listener = null

func enter(game):
	fx = false
	amplitude.resize(BARS)
	amplitude.fill(0)
	if DisplayServer.get_name()!="headless" and listener==null:
		# Measure the actual mix only while this page is open.
		listener = AudioEffectSpectrumAnalyzer.new()
		listener.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_2048
		AudioServer.add_bus_effect(0,listener)
		meter = AudioServer.get_bus_effect_instance(0,AudioServer.get_bus_effect_count(0)-1)
	activate(game)

func detach():
	if listener:
		for i in AudioServer.get_bus_effect_count(0):
			if AudioServer.get_bus_effect(0,i)==listener:
				AudioServer.remove_bus_effect(0,i)
				break
		listener = null
		meter = null

func exit(game):
	detach()
	game.stop_audio()
	game.music.preview = -1
	game.set_music()

func activate(game):
	position = 0.0
	if paused and game.music.current>=0:
		game.music.players[game.music.current].stop()
		game.music.players[game.music.current].stream_paused = false
	paused = false
	if fx:
		game.stop_audio()
		game.music.preview = -2
		game.set_music()
		game.sfx(Score.EFFECTS.keys()[effect])
	else:
		game.music.preview = track
		game.music.players[track].stream_paused = false
		if game.music.current==track:
			game.music.players[track].stop()
			game.music.current = -1
		game.set_music()

func choose(game,id):
	if fx:
		effect = posmod(id,Score.EFFECTS.size())
	else:
		track = posmod(id,Score.TRACKS.size())
	activate(game)

func transport(game):
	if fx:
		activate(game)
		return
	paused = not paused
	game.music.players[track].stream_paused = paused

func update(game,dt):
	if not fx and not paused:
		var player = game.music.players[track]
		if player.playing:
			var playhead = player.get_playback_position()
			if not repeat and playhead+1.0<position:
				choose(game,track+1)
			else:
				position = playhead
	if meter==null or game.options.values.reduced_motion:
		return
	var lo = 32.0
	for i in BARS:
		var hi = lo*1.098
		var stereo = meter.get_magnitude_for_frequency_range(lo,hi)
		var v = clampf((linear_to_db(maxf(.0001,stereo.length()))+64)/60,0,1)
		amplitude[i] = maxf(amplitude[i]-dt*1.34,v)
		lo = hi

func region(i):
	var width = 262 if fx else 654
	var height = mini(45,floori(450.0/ceili(Score.EFFECTS.size()/float(columns())))) if fx else 54
	return Rect2(74+i%columns()*width,332+floori(float(i)/columns())*height,width-12,height-6)

func columns():
	return 5 if fx else 2

func input(c,event):
	var game = c.pilot
	if event is InputEventKey and event.pressed and not event.echo:
		var index = effect if fx else track
		match event.keycode:
			KEY_ESCAPE,KEY_J:
				c.back()
			KEY_TAB,KEY_SLASH:
				fx = not fx
				activate(game)
			KEY_R:
				activate(game)
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				transport(game)
			KEY_L,KEY_H:
				if not fx:
					repeat = not repeat
			KEY_UP,KEY_W:
				choose(game,index-columns())
			KEY_DOWN,KEY_S:
				choose(game,index+columns())
			KEY_RIGHT,KEY_D:
				choose(game,index+1)
			KEY_LEFT,KEY_A:
				choose(game,index-1)
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var p = event.position
		if c.BACK.has_point(p):
			c.back()
		elif SWITCH.has_point(p):
			fx = not fx
			activate(game)
		elif TRANSPORT.has_point(p):
			transport(game)
		elif REPEAT.has_point(p) and not fx:
			repeat = not repeat
		else:
			for i in Score.EFFECTS.size() if fx else Score.TRACKS.size():
				if region(i).has_point(p):
					choose(game,i)
					return

func stamp(seconds):
	return "%d:%02d"%[floori(seconds/60),int(seconds)%60]

func draw(c):
	var game = c.pilot
	var pad = game.controls.pad
	var quiet = game.muted or (not fx and (not game.music_on or game.options.values.music_level==0)) or (fx and game.options.values.effects_level==0)
	var title = "Muted    /    Check audio settings" if quiet else "%d effects    /    Select a sample"%Score.EFFECTS.size() if fx else "%d original tracks    /    FM synthesizer"%Score.TRACKS.size()
	c.subpage("Jukebox",title)
	var place = Score.PLACES[track].to_upper()
	var name = Score.EFFECTS[Score.EFFECTS.keys()[effect]] if fx else Score.NAMES[track]
	c.cut_panel(Rect2(74,164,1292,152),Color("081829f5"))
	c.caption(101,201,"EFFECT    /    %02d"%(effect+1) if fx else "%s    /    %d BPM"%[place,Score.BPM[track]],20,c.ORANGE)
	c.label(99,250,name,37,c.ICE,true)
	if fx:
		var clip = game.sounds[Score.EFFECTS.keys()[effect]].stream
		c.label(101,289,"%d ms    /    32 kHz"%roundi(clip.get_length()*1000),17,c.SILVER)
	else:
		var duration = Score.TRACKS[track].get_length()
		c.meter(101,280,239,position/duration,c.AQUA,5)
		c.label(359,288,stamp(position)+"  /  "+stamp(duration),16,c.SILVER)
	if game.options.values.reduced_motion:
		c.right(1334,249,"TYRAIN     /     3.0",36,c.STEEL,true)
	else:
		for i in BARS:
			var x = 547+i*12
			var height = 3.0+amplitude[i]*98
			c.box(x,190,8,100,Color("132b40"))
			c.box(x,290-height,8,height,c.AQUA.lerp(c.ORANGE,amplitude[i]*amplitude[i]))
			c.box(x,285-height,8,2,c.ICE)
	var pointer = c.get_local_mouse_position()
	for i in Score.EFFECTS.size() if fx else Score.TRACKS.size():
		var r = region(i)
		var active = i==(effect if fx else track)
		var hover = r.has_point(pointer)
		var x = r.position.x
		var y = r.get_center().y+8
		c.frame(r,Color("17344e") if active or hover else c.PANEL,c.AQUA if active else c.STEEL if hover else c.LINE)
		c.caption(x+17,y,"%02d"%(i+1),18,c.AQUA if active else c.DIM)
		c.label(x+52,y,Score.EFFECTS[Score.EFFECTS.keys()[i]] if fx else Score.NAMES[i],17 if fx else 21,c.AQUA if active else c.ICE,true)
		if not fx:
			c.right(x+550,y,Score.PLACES[i],17,c.SILVER)
			c.right(x+621,y,stamp(Score.TRACKS[i].get_length()),16,c.SILVER)
	c.caption(257,818,"D-PAD    Select" if pad else "ARROWS    Select       R    Restart",18,c.SILVER)
	if not fx:
		c.button(REPEAT,("Repeat one" if repeat else "Play all")+("    [Y]" if pad else "    [L]"))
	c.button(TRANSPORT,("Replay" if fx else "Resume" if paused else "Pause")+("    [A]" if pad else "    [Space]"))
	c.button(SWITCH,("Tracks" if fx else "Sound effects")+("    [RB]" if pad else "    [Tab]"),true)
