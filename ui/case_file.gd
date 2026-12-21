extends RefCounted

const Radio = preload("res://ui/radio.gd")
const Record = preload("res://world/rogue.gd")
const Deck = preload("res://world/rogue_map.gd")
const REEL = Rect2(158,214,1125,282)
const SALVAGE = Rect2(157,694,426,98)

static func gradient(h,r,start,end):
	var p = r.position
	var q = r.end
	var vertices = PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)])
	h.draw_polygon(vertices,PackedColorArray([start,end,end,start]))

static func field(h,chapter,ink):
	var texture = h.Textures.fetch(Radio.Campaign.CHAPTERS)
	var scale = texture.get_size()
	var height = scale.x*REEL.size.y/REEL.size.x
	var center = scale.y*(chapter+.5)/3
	h.draw_texture_rect_region(texture,REEL,Rect2(0,center-height*.5,scale.x,height))
	gradient(h,REEL,Color("021122fc"),Color("03112204"))
	h.draw_rect(REEL,h.STEEL,false,1)
	for x in [REEL.position.x,REEL.end.x-21]:
		h.box(x,REEL.position.y,21,3,ink)
		h.box(x,REEL.end.y-3,21,3,ink)

static func monitor(h,x,y,tint,label):
	var quiet = h.a.options.values.reduced_motion or h.a.options.values.low_flash
	var phase = 0.0 if quiet else h.a.clock
	var width = h.SECTION_FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+55
	h.box(x,y,width,34,Color("030d19e5"))
	h.draw_circle(Vector2(x+18,y+17),4.2,Color(tint,.78+.21*cos(phase*3)),true,-1,true)
	h.caption(x+34,y+23,label,18,tint)

static func voice(h,id,where,tint):
	var src = Rect2(158,522,143,143)
	Radio.portrait(h,id,src)
	h.draw_rect(src,tint,false,1)
	h.box(157,522,4,143,tint)
	h.caption(328,548,where,19,tint)
	var t = 0.0 if h.a.options.values.reduced_motion else h.a.clock
	for i in 27:
		var height = (4+13*absf(sin(2.3*i+sin(t*4))))*(.5+.5*sin(.67*i))
		h.box(1149+5*i,541-height*.5,3,maxf(2,height),Color(tint,.78))

static func buttons(h,primary,other=""):
	if other!="":
		h.button(h.OTHER,other+("    [LB]" if h.a.controller else "    [T]"))
	h.button(h.GO,primary+("    [A]" if h.a.controller else "    [Enter]"),true)

static func opening(h):
	field(h,0,h.GOLD)
	monitor(h,185,241,h.GOLD,"LANTERN SIX    /    FINAL SIGNAL")
	h.label(185,353,"“We’re a civilian convoy.",34,h.ICE,true)
	h.label(185,398,"Why are they firing?”",34,h.ICE,true)
	h.label(186,458,"Ministry patrol channel    /    03:12:09",18,h.PEARL)
	voice(h,Radio.JADE,"CAPT. ANYA JADE     /     BREAKWATER",h.AQUA)
	h.label(328,586,"I saw you pull those people out. Voss put your name on the firing order.",21,h.ICE,true)
	h.label(328,623,"I’ll hide you here. Find both freighter logs in Picket Drift, then broadcast them at High Court.",19,h.PEARL)
	h.label(328,658,"Spend your advance on gear or a wingmate. Open Waypoints to launch.",19,h.SILVER)
	h.caption(159,738,"YOUR WARRANT",17,h.ORANGE)
	h.label(159,768,"Desertion and the Lantern attack",19,h.ICE,true)
	buttons(h,"Accept   /   +160 scrap","Title")

# The commander always rolls a legendary part. Other kills can land in the
# same physics tick, so the newest cargo item may be a different reward.
static func salvage(h):
	var a = h.a
	var gear = a.gear
	var part = a.run.bridge.salvage
	if not part:
		return
	var tint = Color(gear.COLORS[part.tier])
	var queued = gear.locate(part)<0
	var over = SALVAGE.has_point(h.get_local_mouse_position())
	h.frame(SALVAGE,Color("192c40") if over else Color("101e31"),tint if over else h.STEEL)
	h.box(157,694,4,98,tint)
	h.icon(part,Vector2(207,743),79)
	var action = ("CARGO" if queued else "INSPECT")+("    [Y]" if a.controller else "    [I]")
	h.caption(256,720,"LEGENDARY    /    LV %d"%part.level,17,tint)
	h.caption(468,720,action,17,h.AQUA)
	h.label(256,750,gear.title(part),22,h.ICE,true)
	var benefit = h.Fit.feature({"new":part})
	if queued:
		benefit = "Queued    /    Free a slot to collect"
	var size = 17
	while size>13 and h.font.get_string_size(benefit,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>317:
		size -= 1
	h.label(256,777,benefit,size,h.SILVER)

static func roll_call(state):
	var names = []
	for zone in [Deck.CINDER,Deck.MERCY,Deck.COURT]:
		if state.taken.has("%d/witness"%zone):
			names.append(Record.WITNESSES[zone][0])
	match names.size():
		1: return names[0]+" has agreed to testify. That’s one voice Voss can’t silence."
		2: return names[0]+" and "+names[1]+" have agreed to testify."
		3: return "Sol, Elian and Lin are on the steps of High Court. They want you beside them."
	return "They’re reading out every name the Ministry tried to erase."

static func evidence(h):
	var index = h.a.run.briefing
	var state = h.a.run.record
	var file = Record.FILES[index]
	var released = index==2
	var tint = h.GREEN if released else h.GOLD
	var quotes = [
		["“Burn the recorder. Put the","rescue pilot on the order.”"],
		["“Keep the ward locked.","They’re dead on paper.”"],
		["“We heard the recording.","They’ve lifted your warrant.”"]
	]
	field(h,[1,0,2][index],tint)
	monitor(h,185,241,tint,("PUBLIC FREQUENCY" if released else "LOG RECOVERED")+"    /    "+file[1].to_upper())
	h.label(185,354,quotes[index][0],33,h.ICE,true)
	h.label(185,397,quotes[index][1],33,h.ICE,true)
	h.label(186,458,"Breakwater port authority" if released else "Executive channel    /    Chancellor Voss",18,h.PEARL)
	var crew = state.lantern.count()
	var tape = state.taken.has(Deck.Ash.RECORDING)
	var towing = h.a.run.hull<=0
	var next = "Recovery crew en route. We’ll tow you and your salvage to Breakwater."
	if released:
		voice(h,Radio.JADE,"CAPT. ANYA JADE     /     OPEN CHANNEL",tint)
		h.label(328,586,roll_call(state),21,h.ICE,true)
		var hearing = "The Lantern inquiry starts at dawn. We’ve saved you a seat."
		if crew>0:
			hearing = "The crew you rescued will testify at the inquiry." if crew==1 else "All %d crews you rescued will testify at the inquiry."%crew
		if tape:
			hearing = "The inquiry has my call from Lantern Six. You were with me when Voss fired."
		h.label(328,623,hearing,19,h.PEARL)
		if not towing:
			next = "Keep exploring or check your Case file at Breakwater for a new warrant."
	else:
		var zone = h.a.run.map.area
		var witness = state.taken.has("%d/witness"%zone)
		var speaker = Radio.WITNESSES[zone] if witness else Radio.VEGA
		voice(h,speaker,Radio.CALLSIGN[speaker].to_upper()+"     /     "+file[0].to_upper(),h.GREEN if witness else h.AQUA)
		var proof = file[2]
		if witness:
			proof = "That’s my shipping tag. They swapped the recorder after the attack." if index==0 else "That’s my patient list. They moved everyone to a Ministry transport."
		if index==0 and tape:
			proof = "Both tapes say 03:12:09. You can hear Jade calling for a cutting torch."
		h.label(328,586,proof,21,h.ICE,true)
		var lead = "Both logs secured. Take the north gate out of Picket Drift to reach Crown Reach."
		if not state.unlocked(Deck.REACH):
			lead = "The other log is on "+Record.FILES[1-index][1]+". Take the west exit back to Picket Drift."
		h.label(328,623,lead,19,h.PEARL)
		if not towing:
			next = "Stay to search the remaining holds or return to port for repairs."
			if index==0 and not tape:
				next = "Optional    /    Take the lift in the south hold to find the spare recorder." if Deck.Ash.available(state) else "Optional    /    Check the officer’s safe or free Sol to trace the spare recorder."
	h.label(328,658,next,19,h.SILVER)
	salvage(h)
	buttons(h,"Return to port" if towing else "Keep exploring","Waypoints" if towing else "Port repairs")

static func witness(h):
	var area = h.a.run.map.area
	var person = Record.WITNESSES[area]
	var count = h.a.run.record.witnesses()
	var full = count==3
	var tint = h.GREEN
	var p = Vector2(1078,359)
	h.frame(REEL,Color("0b2130"),h.STEEL)
	for i in 7:
		h.ring(p.x,p.y,30+i*16,Color(tint,.11))
	var face = Rect2(p-Vector2(106,106),Vector2(212,212))
	Radio.portrait(h,Radio.WITNESSES[area],face)
	h.draw_rect(face,tint,false,1)
	h.box(face.position.x,face.position.y,4,face.size.y,tint)
	monitor(h,184,244,tint,"DETENTION POD    /    "+Deck.NAMES[area].to_upper())
	h.label(185,340,person[0],33,h.ICE,true)
	h.label(185,392,"“"+person[1],21,h.PEARL)
	var reply = person[2]
	if area==Deck.CINDER:
		reply = "You saved the spare. I can match those serial numbers.”" if Deck.Ash.won(h.a.run.record) else "My shipping tag lists a freight lift in the south hold.”"
	else:
		reply += "”"
	h.label(185,427,reply,21,h.PEARL)
	for i in 3:
		var x = 158+i*381
		var zone = [Deck.CINDER,Deck.MERCY,Deck.COURT][i]
		var secured = h.a.run.record.taken.has("%d/witness"%zone)
		h.box(x,537,360,4,tint if secured else h.STEEL)
		h.caption(x,578,Deck.NAMES[zone].to_upper(),18,tint if secured else h.DIM)
		h.label(x,614,Record.WITNESSES[zone][0] if secured else "Still in custody",22,h.ICE if secured else h.SILVER,true)
	h.label(159,664,"All three witnesses are safe. You earned a living part." if full else "Free the three detained witnesses to earn a living part.",19,h.GOLD,true)
	h.label(159,754,"Rescue paid    /    +85 scrap",20,tint,true)
	buttons(h,"Continue")
