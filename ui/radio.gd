extends RefCounted

# Story beats travel with the ship. Time on the chart, in port menus and
# in combat flights never consumes the player's reading time.
const Campaign = preload("res://world/campaign.gd")
const Record = preload("res://world/rogue.gd")
const Sector = preload("res://world/rogue_map.gd")
const PORTRAITS = "res://assets/pilots.png"
const JADE = 0
const VEGA = 1
const ROOK = 3
const VOSS = 6
const CIVILIAN = 7
const CALLSIGN = ["Capt. Anya Jade","Chief Tomás Vega","Choir","Rook Vale","Kit Arden","Nox Sato","Chancellor Voss"]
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

static func portrait(h,id,rect,dim=false):
	if id<ROOK:
		Campaign.portrait(h,id,rect)
	elif id<=VOSS:
		var sheet = h.Textures.fetch(PORTRAITS)
		var size = sheet.get_size()*.5
		var at = size*Vector2((id-ROOK)%2,(id-ROOK)/2)
		h.draw_texture_rect_region(sheet,rect,Rect2(at+Vector2.ONE*3,size-Vector2.ONE*6),Color("7f8297") if dim else Color.WHITE)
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
	warnings = 0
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
			speak(a,VEGA,"Find Pryce. I need his bridge key to open the transmitter.")

func advance(a,dt,pilot):
	left = maxf(0,left-dt)
	if pilot<0:
		return
	var run = a.run
	if run.record.lost(pilot):
		speak(a,ROOK+pilot,LAST[pilot],"Signal lost    /    "+CALLSIGN[ROOK+pilot],true)
	elif not run.guard and run.wing_hp<Record.ROSTER[pilot][3]*.4 and (warnings & (1<<pilot))==0:
		warnings |= 1<<pilot
		var keys = ["LS","X"] if a.controller else ["C","Q"]
		speak(a,ROOK+pilot,"I need cover! [%s] calls me back. [%s] repairs my hull in cover."%keys)

func draw(h):
	if left<=0:
		return
	var r = LINK
	if h.a.run.map.area==Sector.PORT:
		r.position = Vector2(489,555)
	var ink = h.RED if lost or who==VOSS else h.GREEN if who==CIVILIAN else h.AQUA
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
