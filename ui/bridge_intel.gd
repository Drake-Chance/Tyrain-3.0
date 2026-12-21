extends RefCounted

# One side panel of the paused chart. Use the live commander and loadout,
# without rolling (or revealing) a particular random equipment model.
const Art = preload("res://ui/bridge_art.gd")
const Sector = preload("res://world/rogue_map.gd")
const Record = preload("res://world/rogue.gd")
const Radio = preload("res://ui/radio.gd")
const CASES = {Sector.CINDER:0,Sector.MERCY:1,Sector.COURT:2}
const OBJECTIVES = {
	Sector.CINDER:"Recover the original convoy orders from Krail's flight recorder.",
	Sector.MERCY:"Check the medical log for survivors the Ministry declared dead.",
	Sector.COURT:"Seize the transmitter and broadcast both flight logs to clear your name."
}
const COUNTERS = {
	Sector.CINDER:["Dodge the molten strips. Flank Krail and fire at the vent when he braces.",
		"Dash across the ram or slip to one side. Attack the vent from behind."],
	Sector.MERCY:["Catch green serum for up to 24 shield. It also cancels the next three cuts.",
		"Leave the contaminated circles. Catch green serum between scalpel cuts."],
	Sector.COURT:["Draw the marks onto Voss. Dash away before each strike lands.",
		"The sweep reverses. Stay in the eye. Lure each mark onto Voss and dash clear."]
}

static func status(run,boss):
	if run.map.seal:
		return "Key held by "+Sector.OFFICERS[run.map.area]
	if run.bridge.active or boss.hp<boss.max:
		return "Phase %d    /    %d%% hull"%[run.bridge.stage,ceili(boss.hp*100.0/boss.max)]
	return "Bridge unlocked"

static func objective(run):
	if run.bridge.active:
		if run.bridge.exposed>0:
			return "Fire while the commander is exposed."
		if run.bridge.tip!="":
			return run.bridge.tip+"."
		if run.bridge.mine.active():
			return run.bridge.mine.instruction()+"."
	if run.map.area==Sector.COURT:
		return "Defeat Voss and broadcast the evidence."
	return "Defeat the commander to recover the flight log."

static func reward(gear,zone):
	var slot = gear.priority_slot
	var item = "Legendary "+(gear.SLOTS[slot].to_lower() if slot>=0 else "part")
	var scrap = 250 if gear.legendary(7) else 125
	return item+"  /  +%d scrap"%scrap+("  /  +3 spores" if zone==Sector.COURT else "")

static func key_target(h,officer):
	# The course to a locked bridge stops at the holder of the key.
	var point = h.CHART.get_center()+officer.pos*h.CHART.size/h.a.run.map.bounds.size
	for i in 4:
		var angle = (i+.5)*PI*.5
		h.draw_arc(point,16,angle-.42,angle+.42,10,h.ICE,2,true)

static func card(h,boss):
	var run = h.a.run
	var zone = run.map.area
	var tint = Art.GLOW[zone]
	var portrait = Rect2(902,220,90,90)
	Radio.boss_portrait(h,zone,portrait)
	h.draw_rect(portrait,tint,false,1.5)
	h.caption(1010,240,"BRIDGE    /    "+Sector.NAMES[zone].to_upper(),18,tint)
	h.label(1009,275,boss.title,25,h.ICE,true)
	h.label(1009,304,status(run,boss),17,h.ORANGE if run.map.seal else tint if boss.engaged else h.GREEN)
	var phase = run.bridge.stage
	var p = Vector2(960,392)
	h.frame(Rect2(902,327,378,131),Color("101e30"),h.LINE)
	h.draw_circle(p,48,Color(tint,.07),true,-1,true)
	for i in 4:
		var angle = i*PI*.5
		h.draw_arc(p,48,angle-.54,angle+.54,20,Color(tint,.7),1.5,true)
	Art.model(h,p,40,zone,0.0,phase)
	h.caption(1022,353,"COUNTERMEASURES",17,tint)
	var tactics = Radio.wrap_lines(h,COUNTERS[zone][phase-1],245,17)
	for i in tactics.size():
		h.label(1021,378+i*22,tactics[i],17,h.ICE)
	h.caption(902,488,"CASE EVIDENCE",17,h.AQUA)
	h.label(901,518,Record.FILES[CASES[zone]][0],23,h.ICE,true)
	var lines = Radio.wrap_lines(h,OBJECTIVES[zone],378,17)
	for i in lines.size():
		h.label(902,544+i*22,lines[i],17,h.SILVER)
	h.line(902,582,1280,582,h.LINE)
	h.label(902,608,reward(h.a.gear,zone),16,h.GOLD,true)
