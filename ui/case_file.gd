extends RefCounted

const Radio = preload("res://ui/radio.gd")
const Record = preload("res://world/rogue.gd")
const Deck = preload("res://world/rogue_map.gd")
const REEL = Rect2(158,214,1125,282)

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
	if released:
		voice(h,Radio.JADE,"CAPT. ANYA JADE     /     OPEN CHANNEL",tint)
		h.label(328,586,"They’re reading out every name the Ministry tried to erase.",21,h.ICE,true)
		var hearing = "The Lantern inquiry starts at dawn. We’ve saved you a seat."
		if crew>0:
			hearing = "The crew you rescued will testify at the inquiry." if crew==1 else "All %d crews you rescued will testify at the inquiry."%crew
		h.label(328,623,hearing,19,h.PEARL)
		h.label(328,658,"Keep exploring or check your Case file at Breakwater for a new warrant.",19,h.SILVER)
	else:
		voice(h,Radio.VOSS,"CHANCELLOR VOSS     /     "+file[0].to_upper(),h.ORANGE)
		h.label(328,586,file[2],21,h.ICE,true)
		var lead = "Both logs secured. Take the north gate out of Picket Drift to reach Crown Reach."
		if not state.unlocked(Deck.REACH):
			lead = "The other log is on "+Record.FILES[1-index][1]+". Take the west exit back to Picket Drift."
		h.label(328,623,lead,19,h.PEARL)
		h.label(328,658,"Stay to search the remaining holds or return to port for repairs.",19,h.SILVER)
	h.caption(159,738,"BRIDGE SALVAGE",17,tint)
	h.label(159,768,"Legendary part"+("   /   3 spores" if released else ""),19,h.ICE,true)
	buttons(h,"Keep exploring","Port repairs")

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
	Radio.portrait(h,Radio.CIVILIAN,Rect2(p-Vector2(59,59),Vector2(118,118)))
	monitor(h,184,244,tint,"DETENTION POD    /    "+Deck.NAMES[area].to_upper())
	h.label(185,340,person[0],33,h.ICE,true)
	h.label(185,392,"“"+person[1],21,h.PEARL)
	h.label(185,427,person[2]+"”",21,h.PEARL)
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
