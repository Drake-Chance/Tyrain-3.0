extends RefCounted

# Keep attack counters in the usual objective space, clear of the pilot.
const Radio = preload("res://ui/radio.gd")
const FRAME = Rect2(389,95,662,76)
const HUES = {2:Color("ff9849"),3:Color("71deee"),5:Color("cf9cff")}
const DEFAULTS = {2:"Get behind Krail’s armored bow",3:"Cut off the green supply capsule",5:"Bait a strike onto the transmitter"}
const ORDERS = {
	"Guard fan":"Slip between the lanes",
	"Flak ring":"Pass through a gap or dash through the ring",
	"Broadside":"Move across the firing line",
	"Crossfire":"Move clear of the crossing beams",
	"Lances":"Move off the sight lines",
	"Barrage":"Keep moving across the volley"
}
const ROW = {"Press":"Forge press","Serum":"Serum transfer","Quarantine":"Contaminated deck",
	"Scalpel":"Surgical strike","Echo":"Echo artillery","Sweep":"Transmitter sweep"}
var last = 0
var phase = 0
var flare = 0.0
var age = 0.0
var trailing_hp = 0.0
var delay = 0.0
var previous = 0.0
var exposed_max = 0.0
var finale = 0.0
var below = 0.0
var hide_map = 0.0
var lower_wing = 0.0

func reset():
	finale = 0
	below = 0
	hide_map = 0
	lower_wing = 0
	phase = 0
	age = 0
	flare = 0
	delay = 0
	last = 0
	exposed_max = 0

func victory(a):
	# The reward has already been saved. Freeze all combat while the wreck
	# breaks up, and allow any evidence action to skip straight through.
	a.g.feedback.play(a.g,"ace")
	if a.radio.who==Radio.LEADERS[a.run.map.area]:
		a.radio.left = 0
	if not a.options.values.reduced_motion and not a.options.values.low_flash:
		finale = .84

func celebrate(a,dt):
	finale = maxf(0,finale-dt)
	a.run.age_sparks(dt)
	a.camera.step(dt,Vector2.ZERO,1,a.options.values.reduced_motion)

func aftermath(h):
	var zone = h.a.run.map.area
	var slide = 1-smoothstep(.54,.84,finale)
	var tint = HUES[zone]
	var y = 720-roundi(40*slide)
	var title = h.Sector.NAMES[zone].to_upper()+"    /    BRIDGE SECURED"
	var w = h.SECTION_FONT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+58
	h.cut_panel(Rect2(720-w*.5,y,w,50),Color("03111ef1"),14)
	h.line(720-w*.5,y,720+w*.5-14,y,tint,2)
	h.caption(749-w*.5,y+33,title,22,tint)
	h.box(0,0,1440,900,Color(h.INK,.82*(1-smoothstep(0,.19,finale))))

func advance(a,dt):
	var bridge = a.run.bridge
	if not bridge.active or not bridge.boss:
		if phase:
			reset()
		return
	var target = bridge.boss
	# Keep the whole hull, vent and local warning visible near the edge.
	# Wait before restoring the original layout to avoid rapid oscillation.
	position_panels(a.hud,target.pos+a.offset(),dt)
	var hp = clampf(target.hp/float(target.max),0,1)
	if not phase:
		trailing_hp = hp
		previous = hp
		last = bridge.counters
	if hp<previous and delay<=0 and trailing_hp-hp<.075:
		delay = .16
	delay = maxf(0,delay-dt)
	if delay<=0:
		trailing_hp = move_toward(trailing_hp,hp,dt*.62)
	previous = hp
	age += dt
	if phase!=bridge.stage:
		flare = .75
		phase = bridge.stage
	flare = maxf(0,flare-dt)
	if last!=bridge.counters:
		last = bridge.counters
		exposed_max = bridge.exposed
		a.g.feedback.play(a.g,"slip")

func position_panels(h,center,dt):
	var edge = Rect2(FRAME.position,FRAME.size+Vector2(0,30))
	below = .4 if edge.grow(105).has_point(center) else maxf(0,below-dt)
	hide_map = .4 if h.LOCAL_MAP.grow(105).has_point(center) else maxf(0,hide_map-dt)
	lower_wing = .4 if Rect2(25,108,235,99).grow(105).has_point(center) else maxf(0,lower_wing-dt)

static func anticipating(bridge):
	return bridge.boss.windup>0 or bridge.boss.rush>0 or not bridge.fields.is_empty()

static func speaking(a):
	return a.run.bridge.active and a.radio.left>0 and a.radio.who==Radio.LEADERS[a.run.map.area]

static func instruction(bridge,area):
	if bridge.exposed>0:
		return "Hit the exposed hull"
	if anticipating(bridge):
		if bridge.tip!="":
			return bridge.tip
		if ORDERS.has(bridge.order):
			return ORDERS[bridge.order]
	if bridge.mine.active():
		return bridge.mine.instruction()
	return DEFAULTS[area]

static func status(h):
	var run = h.a.run
	var b = run.bridge
	var tint = HUES[run.map.area]
	var label = "BRIDGE    /    "+run.map.NAMES[run.map.area].to_upper()
	if b.exposed>0:
		tint = h.GREEN
		label = "COUNTER    /    %.1f s"%b.exposed
	elif anticipating(b):
		var prefix = "ARMOR    /    " if b.armor else "SHIELD    /    " if b.screen else "INCOMING    /    "
		var attack = ROW.get(b.order,b.order)
		label = prefix+attack.to_upper()
		tint = h.GOLD
	elif b.mine.active():
		label = "TRAIL MINE    /    "+("LIVE" if b.mine.live() else "ARMING")
		tint = h.RED if b.mine.live() else h.GOLD
	h.caption(26,835,label,18,tint)
	h.label(26,875,instruction(b,run.map.area),22,h.ICE,true)

func draw(h):
	var a = h.a
	var b = a.run.bridge
	if not b.active or not b.boss:
		return Rect2()
	var boss = b.boss
	var quiet = a.options.values.reduced_motion
	var ink = HUES[a.run.map.area]
	var vulnerable = b.exposed>0
	var flash = 0 if a.options.values.low_flash or quiet else flare/.75
	var tone = h.GREEN if vulnerable else h.RED if b.stage==2 else ink
	var lift = 0 if quiet else roundi(12*(1-smoothstep(0,.25,age)))
	var r = FRAME
	r.position.y = 686 if below>0 else r.position.y-lift
	if speaking(a):
		r.size.y += 30
	var x = r.position.x
	var y = r.position.y
	h.cut_panel(r,Color("04111ff2"),14)
	h.line(x,y,r.end.x-14,y,Color(ink,.73),1.4)
	h.line(x,y,x,r.end.y-14,ink,3)
	var face = Rect2(x+10,y+7,62,62)
	Radio.boss_portrait(h,a.run.map.area,face)
	h.draw_rect(face,ink,false,1.5)
	var left = x+87
	var width = r.size.x-105
	h.label(left,y+29,boss.title,22,h.ICE,true)
	var stage = "PHASE  1" if b.stage==1 else "OVERDRIVE"
	if vulnerable:
		stage = "EXPOSED"
	elif b.armor:
		stage = "ARMOR"
	elif b.screen:
		stage = "SHIELD   −50%"
	var hp = clampf(boss.hp/float(boss.max),0,1)
	h.right(r.end.x-20,y+29,"%d%%"%ceili(hp*100),20,tone,true)
	var length = h.SECTION_FONT.get_string_size(stage,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
	h.caption(r.end.x-100-length,y+28,stage,17,tone)
	h.box(left,y+40,width,11,h.STEEL)
	h.box(left,y+40,width*(hp if quiet else maxf(hp,trailing_hp)),11,Color(h.ICE,.68))
	h.box(left,y+40,width*hp,11,tone.lerp(h.ICE,.19*flash))
	for i in range(1,10):
		var u = roundi(left+width*i*.1)
		h.line(u,y+40,u,y+51,h.INK,3 if i==5 else 1)
	var pivot = left+width*.5
	if b.stage==1:
		h.poly([pivot-4,y+35,pivot+4,y+35,pivot,y+41],h.ICE)
	if vulnerable:
		h.meter(left,y+59,width,b.exposed/maxf(exposed_max,.1),h.GREEN,4)
	elif boss.windup>0:
		h.meter(left,y+59,width,1.0-boss.windup/maxf(.01,boss.duration),h.GOLD,4)
	else:
		h.line(left,y+61,left+width,y+61,h.LINE,1.4)
	if speaking(a):
		h.caption(x+12,y+92,"COMMS",16,tone)
		h.label(left,y+92,a.radio.text,18,h.PEARL)
	return r
