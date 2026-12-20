extends RefCounted

const Score = preload("res://world/score.gd")
const ENTRY = Rect2(1031,808,341,54)
const SWITCH = Rect2(1099,784,267,54)
const TRANSPORT = Rect2(863,784,220,54)
const REPEAT = Rect2(643,784,204,54)
const LIBRARY = Rect2(249,784,213,54)
const RESTART = Rect2(476,784,153,54)
const FOLDER = Rect2(106,671,307,57)
const RESCAN = Rect2(428,671,203,57)
const ORIGINAL = Rect2(646,671,302,57)
const CLEAR = Rect2(963,671,370,57)
const KEEP = Rect2(1027,507,306,62)
const BARS = 66
var track = 0
var effect = 0
var fx = false
var repeat = false
var paused = false
var personal = false
var editor = preload("res://ui/song_editor.gd").new()
var note = ""
var failed = false
var position = 0.0
var meter = null
var amplitude = PackedFloat32Array()
var listener = null

func enter(game):
	fx = false
	personal = false
	editor.opened = false
	feedback("")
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
	editor.opened = false
	game.stop_audio()
	game.music.preview = -1
	game.set_music()

func activate(game):
	position = 0.0
	if paused and game.music.current>=0:
		game.music.release(game.music.current)
	paused = false
	if fx:
		personal = false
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
	feedback("")
	editor.opened = false
	if fx:
		effect = posmod(id,Score.EFFECTS.size())
	else:
		track = posmod(id,Score.TRACKS.size())
	activate(game)

func feedback(message,bad=false):
	note = message
	failed = bad

func receive(game,paths):
	if fx:
		return
	editor.opened = false
	personal = true
	if paths.size()!=1:
		feedback("Drop one audio file at a time.",true)
		return
	var bank = game.music.local
	var stream = bank.audition(track,paths[0])
	if not stream:
		feedback(bank.reason,true)
		return
	game.music.reload_track(track,stream)
	activate(game)
	feedback("Playing your draft. It will also play in "+Score.PLACES[track]+".")

func adjust(game,action):
	var bank = game.music.local
	match action:
		KEY_O:
			if bank.open_folder():
				feedback("Add your file there, then return and rescan.")
			else:
				feedback("Cannot open the folder. You can still drop a file here.",true)
			return
		KEY_U:
			bank.scan()
			feedback("Found %d of %d tracks on disk."%[bank.files.size(),Score.TRACKS.size()])
		KEY_K:
			var stream = bank.keep(track)
			if not stream:
				feedback(bank.reason,true)
				return
			game.music.reload_track(track,stream)
			activate(game)
			if bank.mix.message:
				feedback("Song kept. "+bank.mix.message,true)
			else:
				feedback("Saved "+bank.source(track).get_file()+" in your Music folder. Your original file is untouched.")
			return
		KEY_I:
			if bank.source(track)=="":
				return
			if bank.ignored.has(track):
				bank.ignored.erase(track)
				bank.errors.erase(track)
				feedback("Local music enabled for this track.")
			else:
				bank.ignored[track] = true
				feedback("Using the original for this session.")
		KEY_DELETE:
			if not bank.dropped.has(track):
				return
			bank.dropped.erase(track)
			bank.errors.erase(track)
			bank.ignored.erase(track)
			bank.durations.erase(track)
			feedback("Draft removed from this session. Your files are unchanged.")
		_:
			return
	game.music.reload_track(track)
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
			# The shortest selectable loop is one second. Allow for several
			# frames of latency between the audio and drawing threads.
			if not personal and not repeat and playhead+.5<position:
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
	if editor.input(self,c,event):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var index = effect if fx else track
		match event.keycode:
			KEY_ESCAPE,KEY_J:
				if personal and event.keycode==KEY_ESCAPE:
					personal = false
				else:
					c.back()
			KEY_C:
				if not fx:
					personal = not personal
			KEY_O,KEY_U,KEY_I,KEY_DELETE,KEY_K:
				if personal:
					adjust(game,event.keycode)
			KEY_TAB,KEY_SLASH:
				fx = not fx
				activate(game)
			KEY_R:
				activate(game)
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				transport(game)
			KEY_L,KEY_H:
				if personal:
					editor.toggle(self,game)
				elif not fx:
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
			if personal:
				personal = false
			else:
				c.back()
		elif SWITCH.has_point(p):
			fx = not fx
			activate(game)
		elif TRANSPORT.has_point(p):
			transport(game)
		elif REPEAT.has_point(p) and not fx:
			if personal:
				editor.toggle(self,game)
			else:
				repeat = not repeat
		elif not fx and LIBRARY.has_point(p):
			personal = not personal
		elif not fx and RESTART.has_point(p):
			activate(game)
		elif personal:
			for item in [[FOLDER,KEY_O],[RESCAN,KEY_U],[ORIGINAL,KEY_I],[CLEAR,KEY_DELETE],[KEEP,KEY_K]]:
				if item[0].has_point(p):
					adjust(game,item[1])
					return
		else:
			for i in Score.EFFECTS.size() if fx else Score.TRACKS.size():
				if region(i).has_point(p):
					choose(game,i)
					return

func stamp(seconds):
	return "%d:%02d"%[floori(seconds/60),int(seconds)%60]

func library(c,bank):
	var stem = bank.stems[track]
	var file = bank.source(track).get_file()
	var warning = bank.errors.has(track) and not bank.ignored.has(track)
	var status = "Built-in score" if not bank.enabled(track) else "Session draft" if bank.dropped.has(track) else "Local file"
	c.frame(Rect2(74,332,1292,431),c.PANEL,c.LINE)
	c.caption(107,377,"YOUR MUSIC    /    "+Score.PLACES[track].to_upper(),18,c.AQUA)
	c.right(1332,377,"Left / Right    Change track",17,c.SILVER)
	c.label(105,424,"Drop a song here to try it in the game",30,c.ICE,true)
	c.label(107,461,"Ogg Vorbis, MP3 or WAV    •    2 seconds to 15 minutes    •    Up to 64 MiB",19,c.SILVER)
	c.line(106,487,1332,487,c.LINE)
	if bank.dropped.has(track):
		c.label(107,526,"Keep a copy of this draft in your Music folder for future flights.",20,c.ICE)
		c.button(KEEP,"Keep a copy    [K]",true)
	else:
		c.label(107,526,"Or place your track in the Music folder with one of these names, then rescan.",20,c.ICE)
	c.label(107,565,stem+".ogg       "+stem+".mp3       "+stem+".wav",22,c.AQUA,true)
	c.label(107,613,"Now playing    /    "+status+("    •    "+file.left(48) if bank.enabled(track) else ""),18,c.ICE,true)
	var help = "Drafts last until you quit. Keep a copy to use your song next time."
	c.label(107,643,bank.errors[track] if warning else note if note else help,17,c.ORANGE if warning or failed else c.SILVER)
	c.button(FOLDER,"Open Music folder    [O]")
	c.button(RESCAN,"Rescan    [U]")
	if file!="":
		c.button(ORIGINAL,"Use local    [I]" if bank.ignored.has(track) else "Use original    [I]")
	if bank.dropped.has(track):
		c.button(CLEAR,"Forget draft    [Del]")

func draw(c):
	var game = c.pilot
	var pad = game.controls.pad
	var bank = game.music.local
	var quiet = game.muted or (not fx and (not game.music_on or game.options.values.music_level==0)) or (fx and game.options.values.effects_level==0)
	var title = "Muted    /    Check audio settings" if quiet else "%d effects    /    Select a sample"%Score.EFFECTS.size() if fx else "%d original tracks    /    FM synthesizer"%Score.TRACKS.size()
	if not quiet and not fx:
		title = "Choose a track, then drop an audio file to try it in flight" if not personal else "Listen here or try it on your next flight"
	c.subpage("Jukebox",title)
	var place = Score.PLACES[track].to_upper()
	var name = Score.EFFECTS[Score.EFFECTS.keys()[effect]] if fx else Score.NAMES[track]
	c.cut_panel(Rect2(74,164,1292,152),Color("081829f5"))
	var desc = "LOCAL" if bank.enabled(track) else "%d BPM"%Score.BPM[track]
	c.caption(101,201,"EFFECT    /    %02d"%(effect+1) if fx else place+"    /    "+desc,20,c.ORANGE)
	c.label(99,250,name,37,c.ICE,true)
	if fx:
		var clip = game.sounds[Score.EFFECTS.keys()[effect]].stream
		c.label(101,289,"%d ms    /    32 kHz"%roundi(clip.get_length()*1000),17,c.SILVER)
	else:
		var duration = game.music.players[track].stream.get_length()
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
	if editor.opened:
		editor.draw(self,c,bank)
	elif personal:
		library(c,bank)
	else:
		draw_slots(c,game,bank)
	if fx:
		c.caption(257,818,"D-PAD    Select" if pad else "ARROWS    Select       R    Restart",18,c.SILVER)
	else:
		c.button(LIBRARY,"Track list    [C]" if personal else "Your music    [C]",personal)
		c.button(RESTART,"Restart    [R]")
		if editor.opened or personal and bank.enabled(track):
			c.button(REPEAT,("Done" if editor.opened else "Loop & volume")+("   [Y]" if pad else "   [L]"),editor.opened)
		elif personal:
			c.middle(REPEAT.get_center().x,818,"Looping preview",17,c.SILVER,true)
		else:
			c.button(REPEAT,("Repeat one" if repeat else "Play all")+("    [Y]" if pad else "    [L]"))
	c.button(TRANSPORT,("Replay" if fx else "Resume" if paused else "Pause")+("    [A]" if pad else "    [Space]"))
	c.button(SWITCH,("Tracks" if fx else "Sound effects")+("    [RB]" if pad else "    [Tab]"),true)

func draw_slots(c,game,bank):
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
			if bank.enabled(i):
				c.caption(x+226,y,"DRAFT" if bank.dropped.has(i) else "LOCAL",15,c.GREEN)
			elif bank.errors.has(i) and not bank.ignored.has(i):
				c.caption(x+226,y,"CHECK FILE",15,c.ORANGE)
			c.right(x+550,y,Score.PLACES[i],17,c.SILVER)
			var duration = game.music.duration(i)
			c.right(x+621,y,stamp(duration) if duration>0 else "—",16,c.SILVER)
