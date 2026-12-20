extends RefCounted

const TIMELINE = Rect2(108,432,1224,34)
const EARLIER = Rect2(108,521,53,49)
const LATER = Rect2(374,521,53,49)
const MARK = Rect2(446,521,245,49)
const QUIETER = Rect2(790,521,53,49)
const LOUDER = Rect2(985,521,53,49)
const DEFAULTS = Rect2(108,673,252,55)
const TRY = Rect2(377,673,342,55)
const APPLY = Rect2(1038,673,295,55)
var opened = false

func stamp(ms):
	return "%02d:%02d.%03d"%[ms/60000,ms/1000%60,ms%1000]

func toggle(j,game):
	var score = game.music
	opened = not opened and score.local.enabled(j.track) and score.players[j.track].stream!=score.TRACKS[j.track]
	j.feedback("")

func adjust(j,game,key,increment=100,point=-1):
	var bank = game.music.local
	var id = j.track
	var player = game.music.players[id]
	var mix = bank.mix
	var state = mix.settings(bank,id)
	var ms = state.loop_ms
	var db = state.gain_db
	match key:
		KEY_LEFT: ms -= increment
		KEY_RIGHT: ms += increment
		KEY_UP: db += 1
		KEY_DOWN: db -= 1
		KEY_P: ms = point if point>=0 else roundi(j.position*1000)
		KEY_HOME:
			ms = 0
			db = 0
		KEY_T:
			j.paused = false
			player.stream_paused = false
			j.position = maxf(0,player.stream.get_length()-2.0)
			player.seek(j.position)
			j.feedback("Listen for the return to "+stamp(ms)+".")
			return
		KEY_S,KEY_K:
			if bank.dropped.has(id):
				j.adjust(game,KEY_K)
			elif mix.save(bank,id):
				j.feedback("Mix saved. Your audio file is unchanged.")
			else:
				j.feedback(mix.message,true)
			return
	mix.set_values(bank,id,player.stream,ms,db)
	j.feedback("Changes are live. Save the mix to keep them for future flights.")

func input(j,c,event):
	if not opened:
		return false
	var game = c.pilot
	var bank = game.music.local
	if not bank.enabled(j.track) or game.music.players[j.track].stream==game.music.TRACKS[j.track]:
		opened = false
		return false
	if event is InputEventKey and event.pressed:
		var key = event.keycode
		if key in [KEY_ESCAPE,KEY_L,KEY_H]:
			if not event.echo:
				toggle(j,game)
			return true
		if key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_HOME,KEY_P,KEY_S,KEY_T,KEY_K]:
			if not event.echo or key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
				adjust(j,game,key,1 if event.ctrl_pressed else 10 if event.shift_pressed else 100)
			return true
		if key in [KEY_TAB,KEY_SLASH,KEY_C,KEY_U,KEY_I,KEY_DELETE,KEY_O,KEY_A,KEY_D,KEY_W]:
			opened = false
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var p = event.position
		if c.BACK.has_point(p) or j.REPEAT.has_point(p):
			toggle(j,game)
			return true
		if j.SWITCH.has_point(p) or j.LIBRARY.has_point(p):
			opened = false
			return false
		if TIMELINE.grow(7).has_point(p):
			var fraction = clampf((p.x-TIMELINE.position.x)/TIMELINE.size.x,0,1)
			adjust(j,game,KEY_P,0,roundi(fraction*bank.mix.settings(bank,j.track).length_ms))
			return true
		for action in [[EARLIER,KEY_LEFT],[LATER,KEY_RIGHT],[QUIETER,KEY_DOWN],[LOUDER,KEY_UP],[MARK,KEY_P],[DEFAULTS,KEY_HOME],[TRY,KEY_T],[APPLY,KEY_S]]:
			if action[0].has_point(p):
				adjust(j,game,action[1])
				return true
		return not (j.TRANSPORT.has_point(p) or j.RESTART.has_point(p))
	return false

func draw(j,c,bank):
	var state = bank.mix.settings(bank,j.track)
	var ms = state.loop_ms
	var db = state.gain_db
	var cut = TIMELINE.position.x+TIMELINE.size.x*ms/state.length_ms
	var cursor = TIMELINE.position.x+TIMELINE.size.x*clampf(j.position*1000/state.length_ms,0,1)
	c.frame(Rect2(74,332,1292,431),c.PANEL,c.LINE)
	c.caption(107,377,"LOOP & VOLUME     /     "+bank.source(j.track).get_file().left(46),19,c.AQUA)
	c.right(1330,377,"Play the intro once, then repeat from the marker.",18,c.ICE,true)
	c.label(107,417,"Click to set loop start",16,c.SILVER)
	c.right(1330,417,"End    "+stamp(state.length_ms),16,c.SILVER)
	c.frame(TIMELINE,Color("173248"),c.STEEL)
	c.box(cut,432,1332-cut,34,Color("1f705d"))
	for i in range(1,100):
		var x = 108+i*.01*1224
		c.line(x,466,x,453 if i%10==0 else 460,Color(c.ICE,.46))
	c.line(cut,428,cut,472,c.ORANGE,3)
	c.poly([cut-7,426,cut+7,426,cut,435],c.ORANGE)
	c.line(cursor,433,cursor,465,c.ICE,2)
	c.caption(107,505,"LOOP START     /     LEFT AND RIGHT",17,c.ORANGE)
	c.caption(789,505,"VOLUME     /     UP AND DOWN",17,c.AQUA)
	c.button(EARLIER,"−")
	c.button(LATER,"+")
	c.middle(268,555,stamp(ms),24,c.ICE,true)
	c.button(MARK,"Mark playhead    [P]")
	c.button(QUIETER,"−")
	c.button(LOUDER,"+")
	c.middle(914,554,"%+d dB"%db,24,c.ICE,true)
	c.meter(1068,544,263,float(db+18)/24,c.AQUA,6)
	c.line(1265,537,1265,557,c.ICE,1)
	c.label(107,607,"Arrow keys adjust 100 ms. Hold Shift for 10 ms or Ctrl for 1 ms. Leave at least one second to repeat.",17,c.SILVER)
	c.label(107,642,j.note if j.note else "Test the last two seconds to hear how the music loops.",17,c.ORANGE if j.failed else c.ICE)
	c.button(DEFAULTS,"Reset    [Home]")
	c.button(TRY,"Test transition    [T]")
	c.button(APPLY,"Keep song + mix    [K]" if bank.dropped.has(j.track) else "Save mix    [S]",true)
