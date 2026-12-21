extends RefCounted

# Story beats travel with the ship. Time on the chart, in port menus and
# in combat flights never consumes the player's reading time.
const Campaign = preload("res://world/campaign.gd")
const Record = preload("res://world/rogue.gd")
const Sector = preload("res://world/rogue_map.gd")
const Tide = preload("res://world/tide.gd")
const Ash = preload("res://world/ash.gd")
const PORTRAITS = "res://assets/pilots.png"
const CREW = "res://assets/testimony.png"
const JADE = 0
const VEGA = 1
const ROOK = 3
const VOSS = 6
const CIVILIAN = 7
const KRAIL = 8
const IVES = 9
const PELL = 10
const SOL = 11
const ELIAN = 12
const LIN = 13
const LEADERS = {2:KRAIL,3:IVES,4:PELL,5:VOSS}
const WITNESSES = {2:SOL,3:ELIAN,5:LIN}
const TESTIMONY = {
	2:"I marked the vent aft of his furnace. Shoot it when he braces.",
	3:"Catch the green capsule. It’ll charge your shields.",
	5:"Voss signed my death order too. Turn her guns on her."
}
const INTRUSION = {
	2:"Seal the furnace. I’ll melt that recorder down myself.",
	3:"Return the patients to my ward. I need their tags.",
	4:"Stand down. That convoy was dead before you got there.",
	5:"I wrote your confession. You only had to sign it."
}
const LAST_STAND = {
	2:"Cut the safeties. Ramming speed.",
	3:"Flood the ward. Nobody leaves.",
	5:"Jam that frequency. They can hear us!"
}
const MANIFEST = {
	Sector.DRIFT:"That’s a Lantern seal. They stole those coils from rescue boats.",
	Sector.REACH:"Crown Mint has the core that powered our distress beacon."
}
const CALLSIGN = ["Capt. Anya Jade","Chief Tomás Vega","Choir","Rook Vale","Kit Arden","Nox Sato","Chancellor Voss",
	"Emergency channel","Warden Krail","Director Ives","Marshal Pell","Dockhand Sol","Nurse Elian","Clerk Lin"]
const LAST = ["Still on your six. Keep flying.","My beacon’s out. Tell them I got the patients through.","Cut my line. You’ve got the recorder to protect."]
const HIRE = [
	"Pick a target. I’ll take the one on your tail.",
	"If the hull alarm sounds, stay close. I can patch you up.",
	"I’ve hauled ore on the Maru. I know where to hit them."
]
const LINK = Rect2(24,580,462,98)
var speaker = ""
var who = -1
var text = ""
var left = 0.0
var length = 0.0
var lost = false
var warnings = 0
var lines = []
var keyed = false
var last_stand = false
var cargo_seen = false
var pumps = 0
var dredge = false
var nursery = false
var bonded = false
var surfaced = false
var depth = 0
var landing = false
var freight_tag = false
var tape_found = false
var heard_pair = false
var obscured = 0.0

static func boss_portrait(h,zone,rect):
	portrait(h,LEADERS.get(zone,CIVILIAN),rect)

static func portrait(h,id,rect,dim=false):
	if id<ROOK:
		Campaign.portrait(h,id,rect)
	elif id<=VOSS:
		var sheet = h.Textures.fetch(PORTRAITS)
		var size = sheet.get_size()*.5
		var at = size*Vector2((id-ROOK)%2,(id-ROOK)/2)
		h.draw_texture_rect_region(sheet,rect,Rect2(at+Vector2.ONE*3,size-Vector2.ONE*6),Color("7f8297") if dim else Color.WHITE)
	elif id>=KRAIL and id<=LIN:
		var sheet = h.Textures.fetch(CREW)
		var cell = sheet.get_size()/Vector2(3,2)
		var at = cell*Vector2((id-KRAIL)%3,(id-KRAIL)/3)
		h.draw_texture_rect_region(sheet,rect,Rect2(at+Vector2.ONE*3,cell-Vector2.ONE*6),Color("7f8297") if dim else Color.WHITE)
	else:
		# Unknown civilian transmitters have an emergency beacon, not a face.
		h.frame(rect,Color("0d2e34"),h.LINE)
		var p = rect.get_center()
		var s = rect.size.x*.5
		for r in 2:
			for side in [0,PI]:
				h.draw_arc(p,s*(.52+.23*r),side-.72,side+.72,18,Color(h.GREEN,1-.38*r),2.3,true)
		h.box(p.x-s*.30,p.y-s*.09,s*.60,s*.18,h.ICE)
		h.box(p.x-s*.09,p.y-s*.30,s*.18,s*.60,h.ICE)

static func wrap_lines(h,body,width,size=17):
	var rows = []
	var line = ""
	for word in body.split(" ",false):
		var extended = line+" "+word if line!="" else word
		if line!="" and h.font.get_string_size(extended,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>width:
			rows.append(line)
			line = word
		else:
			line = extended
	if line!="":
		rows.append(line)
	return rows

func speak(a,id,body,nameplate="",last=false):
	who = id
	speaker = nameplate if nameplate!="" else CALLSIGN[id]
	lost = last
	text = body
	length = clampf(1.8+body.length()/16.0,4.0,7.5)
	left = length
	lines = wrap_lines(a.hud,body,338)
	a.ambience.radio(id>=ROOK and id<VOSS,last)

func call_in(a,cue):
	if cue=="":
		return
	var parts = cue.split("    /    ",false,1)
	speak(a,CIVILIAN,parts[-1],parts[0] if parts.size()>1 else "Emergency channel")

func arrive(a,first,cue):
	left = 0
	obscured = 0
	warnings = 0
	keyed = false
	last_stand = false
	cargo_seen = false
	freight_tag = false
	tape_found = a.run.record.taken.has(Ash.RECORDING)
	heard_pair = false
	surfaced = false
	depth = 0
	landing = a.run.map.area==Sector.DRIFT and (a.run.record.seen(Tide.ZONE) or Tide.available(a.run.record))
	if a.run.map.area==Tide.ZONE:
		pumps = Tide.count(a.run.record)
		dredge = Tide.won(a.run.record)
		nursery = a.run.record.taken.has("6/nest")
		bonded = dredge and nursery
	if LEADERS.has(a.run.map.area) or a.run.map.area==Sector.ASH:
		a.Textures.request([CREW,PORTRAITS])
	if cue!="":
		call_in(a,cue)
		return
	if not first:
		return
	var state = a.run.record
	match a.run.map.area:
		Sector.DRIFT:
			if state.enlisted():
				var i = state.escort
				speak(a,ROOK+i,HIRE[i])
			else:
				speak(a,JADE,"There’s the Rift. Take the gate or head north to the wrecks.")
		Sector.CINDER:
			speak(a,VEGA,"Locke has the bridge key. Look in the north holds.")
		Sector.MERCY:
			speak(a,JADE,"They’re emptying the wards. Cut off Gray in the south.")
		Sector.REACH:
			speak(a,VOSS,"Marshal Pell, destroy that ship. There will be no inquiry.")
		Sector.COURT:
			if tape_found:
				speak(a,VOSS,"Pryce, seal the transmitter. They have Jade’s rescue call.")
			else:
				speak(a,VEGA,"Find Pryce. I need his bridge key to open the transmitter.")
		Sector.SALT:
			speak(a,VEGA,"Those pumps feed her shield. Cut any two and sink the dredge.")
		Sector.ASH:
			if not tape_found:
				var sol = state.taken.has(Ash.WITNESS)
				speak(a,SOL if sol else VEGA,"They’re melting down the spare recorder. Try a side gallery to avoid the jets.")

func shore(a):
	var run = a.run
	var fight = run.tide
	var cleared = Tide.count(run.record)
	if not dredge and Tide.won(run.record):
		dredge = true
		speak(a,JADE,"Her cargo’s marked ‘relief fuel’. This hatchling was inside.")
	elif not nursery and run.record.taken.has("6/nest"):
		nursery = true
		pumps = cleared
		speak(a,VEGA,"A shed pair of fins. Fit them and your dash leaves live spores.")
	elif not bonded and dredge and nursery:
		bonded = true
		if run.systems.brood>=2:
			speak(a,VEGA,"Your living parts are talking. Every eighth kill wakes a swarm.")
		else:
			speak(a,VEGA,"Fit the jets and the hatchling together. Eight kills wake a swarm.")
	elif cleared>pumps:
		pumps = cleared
		if pumps==1:
			speak(a,VEGA,"One more. A pump you leave running will feed her guns.")
		elif pumps==2:
			speak(a,JADE,"Shield’s gone. Take the last pump or hit the dredge now.")
		else:
			speak(a,JADE,"The tide’s back. Follow those lights in the southern shallows.")
	elif fight.active and fight.index==3:
		if depth<2 and fight.stage==2:
			depth = 2
			speak(a,VEGA,"She’s tearing free of her moorings. Mind that bow.")
		elif depth==0:
			depth = 1
			speak(a,JADE,"See the split in that wave? Cross there to stun her.")
	elif not surfaced and fight.active and fight.index in [0,1,2]:
		if fight.counters>0:
			surfaced = true
			speak(a,VEGA,"You broke their charge. Hit the exposed core while it’s open." if fight.exposed>.85 else "You broke their charge. Each time you do that, the core opens.")
			return
		if run.charge>0:
			return
		surfaced = true
		var key = "[X]" if a.controller else "[Q]"
		speak(a,JADE,"Get close. Pulse %s when a pump charges to crack it open."%key)

func intercept(a):
	var run = a.run
	var zone = run.map.area
	if zone==Sector.ASH:
		if not tape_found and run.record.taken.has(Ash.RECORDING):
			tape_found = true
			speak(a,JADE,"The pilot’s here with me. We’re cutting a family out of Lantern Six.","Jade    /    Tape    /    03:12:09")
		elif not heard_pair and run.forge.active and run.forge.solo<0 and not tape_found:
			heard_pair = true
			speak(a,VEGA,"That wire powers both shields. Dash through it to trip the breakers.")
		return
	if zone==Sector.CINDER and freight_tag and not run.bridge.active:
		freight_tag = false
		var sol = run.record.taken.has(Ash.WITNESS)
		speak(a,SOL if sol else VEGA,"The second recorder went down that freight lift. Look in the south hold.")
		return
	if zone==Tide.ZONE:
		shore(a)
		return
	if zone==Sector.DRIFT and not landing and run.map.descent and not run.convoy.active and not run.record.lantern.active(zone):
		landing = true
		speak(a,VEGA,"These shipments came from Saltglass. I’ve marked the descent.")
		return
	if run.convoy.active and not cargo_seen:
		cargo_seen = true
		var pilot = JADE if zone==Sector.REACH else VEGA
		if zone==Sector.DRIFT and run.record.taken.has("2/witness"):
			pilot = SOL
		speak(a,pilot,MANIFEST[zone])
		return
	if not LEADERS.has(zone):
		return
	if zone==Sector.REACH:
		if not keyed and run.enemies.any(func(e):return e.id==run.map.officer() and e.engaged):
			keyed = true
			speak(a,PELL,INTRUSION[zone])
		return
	var b = run.bridge
	if b.won or run.map.seal:
		return
	if b.active and b.stage>1 and not last_stand:
		last_stand = true
		keyed = true
		speak(a,LEADERS[zone],LAST_STAND[zone])
	elif not keyed:
		keyed = true
		if run.record.taken.has("%d/witness"%zone):
			speak(a,WITNESSES[zone],TESTIMONY[zone])
		else:
			speak(a,LEADERS[zone],INTRUSION[zone])

func advance(a,dt,pilot):
	obscured = maxf(0,obscured-dt)
	if not obscured:
		left = maxf(0,left-dt)
	var run = a.run
	if pilot>=0 and run.record.lost(pilot):
		speak(a,ROOK+pilot,LAST[pilot],"Signal lost    /    "+CALLSIGN[ROOK+pilot],true)
	elif pilot>=0 and not run.guard and run.wing_hp<=Record.ROSTER[pilot][3]*.4 and (warnings & (1<<pilot))==0:
		warnings |= 1<<pilot
		var keys = ["LS","X"] if a.controller else ["C","Q"]
		speak(a,ROOK+pilot,"I need cover! [%s] calls me back. [%s] repairs my hull in cover."%keys)
	elif left<=0 and run.hull>0:
		intercept(a)

func draw(h):
	if left<=0 or obscured>0:
		return
	var r = LINK
	if h.a.run.map.area==Sector.PORT:
		r.position = Vector2(489,555)
	var enemy = who==VOSS or who in [KRAIL,IVES,PELL]
	var ink = h.RED if lost or enemy else h.GREEN if who==CIVILIAN or who>=SOL else h.AQUA
	var quiet = h.a.options.values.reduced_motion
	if not quiet:
		r.position.x -= 20*pow(1-clampf((length-left)*4.8,0,1),3)
	r.size.y = 98+maxi(0,lines.size()-2)*21
	var x = r.position.x
	var y = r.position.y
	h.frame(r,Color("071321f5"),h.STEEL)
	h.box(x,y,3,r.size.y,ink)
	portrait(h,who,Rect2(x+12,y+9,80,80),lost)
	h.caption(x+106,y+26,speaker.to_upper(),18,ink)
	for i in lines.size():
		h.label(x+106,y+53+i*21,lines[i],17,h.ICE)
	for i in 7:
		var height = 3 if lost else 8 if quiet else 4+absf(sin(left*7.8+sin(i*3.9)*3))*12
		h.box(x+407+i*5,y+20-height*.5,2,height,Color(ink,.8))
	h.meter(x+105,r.end.y-6,r.size.x-121,left/length,Color(ink,.63),2)
